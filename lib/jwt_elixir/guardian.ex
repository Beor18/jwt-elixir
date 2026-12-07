defmodule JwtElixir.Guardian do
  @moduledoc """
  Issues and verifies access tokens (JWT, HS512) with Guardian.

  Claims of an access token:

    * `sub` - the user id
    * `sid` - the session id, checked on every request
    * `typ` - always `"access"`
    * `iss`, `aud`, `iat`, `nbf`, `exp`, `jti` - standard JWT claims
  """
  use Guardian, otp_app: :jwt_elixir

  alias JwtElixir.Accounts
  alias JwtElixir.Accounts.Session
  alias JwtElixir.Accounts.User

  @token_type "access"

  @doc "Signs a new access token for `user` bound to `session`."
  @spec issue_access_token(User.t(), Session.t()) ::
          {:ok, Guardian.Token.token(), Guardian.Token.claims()} | {:error, term()}
  def issue_access_token(%User{} = user, %Session{id: session_id}) do
    ttl = Application.fetch_env!(:jwt_elixir, :auth)[:access_token_ttl]

    encode_and_sign(user, %{"sid" => session_id},
      token_type: @token_type,
      ttl: {ttl, :second}
    )
  end

  @doc "The `typ` claim every access token carries."
  @spec token_type() :: String.t()
  def token_type, do: @token_type

  @impl Guardian
  def subject_for_token(%User{id: id}, _claims) when is_binary(id), do: {:ok, id}
  def subject_for_token(_resource, _claims), do: {:error, :unknown_resource}

  @impl Guardian
  def resource_from_claims(%{"sub" => user_id, "sid" => session_id}) do
    case Accounts.get_user_by_session(user_id, session_id) do
      %User{} = user -> {:ok, user}
      nil -> {:error, :session_not_active}
    end
  end

  def resource_from_claims(_claims), do: {:error, :invalid_claims}
end
