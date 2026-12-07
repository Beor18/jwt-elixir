defmodule JwtElixir.Accounts do
  @moduledoc """
  The Accounts context: users, credentials and sessions.

  The functions most callers need are `register/1`, `login/2`, `refresh/1`
  and `logout/2`. Each successful call returns the user and a fresh `t:tokens/0`
  pair: a short-lived JWT access token and an opaque, single-use refresh token.
  """

  import Ecto.Query, warn: false

  alias JwtElixir.Accounts.RefreshToken
  alias JwtElixir.Accounts.Scope
  alias JwtElixir.Accounts.Session
  alias JwtElixir.Accounts.User
  alias JwtElixir.Repo

  require Logger

  @typedoc "Tokens handed to a client after register, login or refresh."
  @type tokens :: %{
          access_token: String.t(),
          access_token_expires_in: pos_integer(),
          refresh_token: RefreshToken.t(),
          refresh_token_expires_in: pos_integer()
        }

  # Revoked sessions are kept for a day before pruning, for auditing.
  @revoked_retention_seconds 24 * 60 * 60

  ## Users

  @doc """
  Gets a user by id. Returns `nil` when it does not exist or `id` is not a UUID.
  """
  @spec get_user(term()) :: User.t() | nil
  def get_user(id) do
    case Ecto.UUID.cast(id) do
      {:ok, uuid} -> Repo.get(User, uuid)
      :error -> nil
    end
  end

  @doc """
  Creates a user. Does not sign them in; see `register/1` for that.
  """
  @spec create_user(map()) :: {:ok, User.t()} | {:error, Ecto.Changeset.t()}
  def create_user(attrs) do
    %User{}
    |> User.registration_changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Returns the user with the given credentials.

  The error is the same whether the email is unknown or the password is wrong,
  and both paths take the same time, so the endpoint cannot be used to find out
  which emails are registered.
  """
  @spec authenticate(term(), term()) :: {:ok, User.t()} | {:error, :invalid_credentials}
  def authenticate(email, password) when is_binary(email) and is_binary(password) do
    user = Repo.get_by(User, email: email |> String.trim() |> String.downcase())

    if User.valid_password?(user, password) do
      {:ok, user}
    else
      {:error, :invalid_credentials}
    end
  end

  def authenticate(_email, _password) do
    User.valid_password?(nil, "")
    {:error, :invalid_credentials}
  end

  ## Sign in flows

  @doc """
  Creates a user and signs them in, in a single transaction.
  """
  @spec register(map()) :: {:ok, User.t(), tokens()} | {:error, Ecto.Changeset.t()}
  def register(attrs) do
    Repo.transact(fn ->
      with {:ok, user} <- create_user(attrs),
           {:ok, tokens} <- start_session(user) do
        {:ok, {user, tokens}}
      end
    end)
    |> unwrap_user_and_tokens()
  end

  @doc """
  Checks the credentials and opens a new session.
  """
  @spec login(term(), term()) :: {:ok, User.t(), tokens()} | {:error, :invalid_credentials}
  def login(email, password) do
    with {:ok, user} <- authenticate(email, password),
         {:ok, tokens} <- start_session(user) do
      {:ok, user, tokens}
    end
  end

  @doc """
  Exchanges a refresh token for a new token pair (rotation).

  The presented refresh token stops working immediately. If a token that was
  already rotated is presented again, someone holds a copy of it: the whole
  session is revoked, so both the attacker and the legitimate client must log
  in again. A `[:jwt_elixir, :auth, :refresh_token_reuse]` telemetry event is
  emitted when that happens.
  """
  @spec refresh(term()) :: {:ok, User.t(), tokens()} | {:error, :invalid_refresh_token}
  def refresh(refresh_token) do
    with {:ok, session_id, token_hash} <- RefreshToken.decode(refresh_token),
         {:ok, {:rotated, session, new_refresh_token}} <- rotate(session_id, token_hash),
         {:ok, tokens} <- issue_tokens(session.user, session, new_refresh_token) do
      {:ok, session.user, tokens}
    else
      _invalid_or_reused -> {:error, :invalid_refresh_token}
    end
  end

  @doc """
  Ends the session of the current access token.

  Pass `everywhere: true` to end every session of the user (all devices).
  Access tokens of the revoked sessions are rejected from the next request.
  """
  @spec logout(Scope.t(), keyword()) :: :ok
  def logout(%Scope{user: %User{} = user, session_id: session_id}, opts \\ []) do
    if Keyword.get(opts, :everywhere, false) do
      revoke_sessions(where(Session, user_id: ^user.id), :logout_everywhere)
    else
      revoke_sessions(where(Session, id: ^session_id, user_id: ^user.id), :logout)
    end

    :ok
  end

  ## Sessions

  @doc """
  Returns the user if `session_id` belongs to them and is still active.

  Called on every authenticated request (one indexed query) to make logout and
  reuse detection take effect immediately.
  """
  @spec get_user_by_session(term(), term()) :: User.t() | nil
  def get_user_by_session(user_id, session_id) do
    with {:ok, user_id} <- Ecto.UUID.cast(user_id),
         {:ok, session_id} <- Ecto.UUID.cast(session_id) do
      now = DateTime.utc_now(:second)

      Repo.one(
        from u in User,
          join: s in Session,
          on: s.user_id == u.id,
          where: u.id == ^user_id and s.id == ^session_id,
          where: is_nil(s.revoked_at) and s.expires_at > ^now
      )
    else
      :error -> nil
    end
  end

  @doc """
  Deletes sessions that can never be used again: expired ones and those
  revoked more than a day ago. Returns how many were deleted.

  Runs periodically from `JwtElixir.Accounts.SessionPruner`.
  """
  @spec prune_sessions(DateTime.t()) :: non_neg_integer()
  def prune_sessions(now \\ DateTime.utc_now(:second)) do
    revoked_before = DateTime.add(now, -@revoked_retention_seconds, :second)

    {count, _} =
      Session
      |> where([s], s.refresh_token_expires_at <= ^now)
      |> or_where([s], s.revoked_at <= ^revoked_before)
      |> Repo.delete_all()

    count
  end

  defp start_session(%User{} = user) do
    now = DateTime.utc_now(:second)
    session_id = Ecto.UUID.generate()
    {refresh_token, token_hash} = RefreshToken.generate(session_id)
    expires_at = DateTime.add(now, auth_config(:session_ttl), :second)

    session =
      Repo.insert!(%Session{
        id: session_id,
        user_id: user.id,
        refresh_token_hash: token_hash,
        refresh_token_expires_at: refresh_token_expiry(now, expires_at),
        expires_at: expires_at
      })

    issue_tokens(user, session, refresh_token)
  end

  defp rotate(session_id, token_hash) do
    now = DateTime.utc_now(:second)

    Repo.transact(fn ->
      session =
        Repo.one(
          from s in Session,
            where: s.id == ^session_id,
            lock: "FOR UPDATE",
            preload: [:user]
        )

      cond do
        is_nil(session) or not Session.active?(session, now) ->
          {:ok, :invalid}

        not Plug.Crypto.secure_compare(token_hash, session.refresh_token_hash) ->
          # Committed on purpose: the revocation must survive the error response.
          revoke_after_reuse(session)
          {:ok, :reused}

        not DateTime.after?(session.refresh_token_expires_at, now) ->
          {:ok, :invalid}

        true ->
          {refresh_token, new_hash} = RefreshToken.generate(session.id)

          session =
            session
            |> Ecto.Changeset.change(
              refresh_token_hash: new_hash,
              refresh_token_expires_at: refresh_token_expiry(now, session.expires_at),
              last_refreshed_at: now
            )
            |> Repo.update!()

          {:ok, {:rotated, session, refresh_token}}
      end
    end)
  end

  defp revoke_after_reuse(%Session{} = session) do
    revoke_sessions(where(Session, id: ^session.id), :refresh_token_reuse)

    Logger.warning("Refresh token reuse detected, session revoked",
      session_id: session.id,
      user_id: session.user_id
    )

    :telemetry.execute(
      [:jwt_elixir, :auth, :refresh_token_reuse],
      %{count: 1},
      %{session_id: session.id, user_id: session.user_id}
    )
  end

  defp revoke_sessions(query, reason) do
    now = DateTime.utc_now(:second)

    query
    |> where([s], is_nil(s.revoked_at))
    |> Repo.update_all(set: [revoked_at: now, revoked_reason: reason, updated_at: now])
  end

  defp issue_tokens(%User{} = user, %Session{} = session, refresh_token) do
    with {:ok, access_token, %{"exp" => exp, "iat" => iat}} <-
           JwtElixir.Guardian.issue_access_token(user, session) do
      {:ok,
       %{
         access_token: access_token,
         access_token_expires_in: exp - iat,
         refresh_token: refresh_token,
         refresh_token_expires_in:
           DateTime.diff(session.refresh_token_expires_at, DateTime.utc_now(:second))
       }}
    end
  end

  # A refresh token never outlives its session.
  defp refresh_token_expiry(now, session_expires_at) do
    idle_expiry = DateTime.add(now, auth_config(:refresh_token_ttl), :second)
    Enum.min([idle_expiry, session_expires_at], DateTime)
  end

  defp unwrap_user_and_tokens({:ok, {user, tokens}}), do: {:ok, user, tokens}
  defp unwrap_user_and_tokens({:error, _reason} = error), do: error

  defp auth_config(key), do: Application.fetch_env!(:jwt_elixir, :auth)[key]
end
