defmodule JwtElixir.AccountsTest do
  use JwtElixir.DataCase, async: true

  import JwtElixir.AccountsFixtures

  alias Ecto.Adapters.SQL.Sandbox
  alias JwtElixir.Accounts
  alias JwtElixir.Accounts.RefreshToken
  alias JwtElixir.Accounts.Scope
  alias JwtElixir.Accounts.Session
  alias JwtElixir.Accounts.SessionPruner
  alias JwtElixir.Accounts.User

  describe "create_user/1" do
    test "hashes the password with Argon2id and never stores it in plain text" do
      {:ok, user} = Accounts.create_user(valid_user_attributes())

      assert "$argon2id$" <> _ = user.password_hash
      assert is_nil(user.password)
      refute inspect(user) =~ valid_password()
    end

    test "normalizes the email" do
      {:ok, user} =
        Accounts.create_user(valid_user_attributes(%{"email" => "  Ada@Example.COM "}))

      assert user.email == "ada@example.com"
    end

    test "rejects a duplicated email, ignoring case" do
      user = user_fixture()
      attrs = valid_user_attributes(%{"email" => String.upcase(user.email)})

      assert {:error, changeset} = Accounts.create_user(attrs)
      assert "has already been taken" in errors_on(changeset).email
    end

    test "validates email and password" do
      assert {:error, changeset} =
               Accounts.create_user(%{"email" => "not an email", "password" => "short"})

      assert %{
               email: ["must be a valid email address"],
               password: ["should be at least 15 character(s)"]
             } = errors_on(changeset)
    end

    test "limits password and email length" do
      attrs = %{
        "email" => String.duplicate("a", 160) <> "@example.com",
        "password" => String.duplicate("p", 129)
      }

      assert {:error, changeset} = Accounts.create_user(attrs)
      assert "should be at most 160 character(s)" in errors_on(changeset).email
      assert "should be at most 128 character(s)" in errors_on(changeset).password
    end

    test "requires both fields" do
      assert {:error, changeset} = Accounts.create_user(%{})
      assert %{email: ["can't be blank"], password: ["can't be blank"]} = errors_on(changeset)
    end
  end

  describe "get_user/1" do
    test "returns the user or nil" do
      user = user_fixture()

      assert %User{id: id} = Accounts.get_user(user.id)
      assert id == user.id
      assert Accounts.get_user(Ecto.UUID.generate()) == nil
      assert Accounts.get_user("not-a-uuid") == nil
    end
  end

  describe "authenticate/2" do
    setup do
      %{user: user_fixture()}
    end

    test "accepts the right password, with the email in any case", %{user: user} do
      assert {:ok, %User{id: id}} =
               Accounts.authenticate(String.upcase(user.email), valid_password())

      assert id == user.id
    end

    test "rejects a wrong password, an unknown email and bad input alike", %{user: user} do
      assert {:error, :invalid_credentials} =
               Accounts.authenticate(user.email, "wrong password!!")

      assert {:error, :invalid_credentials} =
               Accounts.authenticate(unique_email(), valid_password())

      assert {:error, :invalid_credentials} = Accounts.authenticate(nil, nil)
    end
  end

  describe "register/1" do
    test "creates the user and returns a token pair" do
      assert {:ok, %User{} = user, tokens} = Accounts.register(valid_user_attributes())

      assert {:ok, claims} = JwtElixir.Guardian.decode_and_verify(tokens.access_token)
      assert claims["sub"] == user.id
      assert claims["typ"] == "access"
      assert tokens.access_token_expires_in == 15 * 60
      assert "rt_" <> _ = tokens.refresh_token
      assert tokens.refresh_token_expires_in in (7 * 24 * 60 * 60 - 5)..(7 * 24 * 60 * 60)
    end

    test "creates nothing when validation fails" do
      assert {:error, %Ecto.Changeset{}} = Accounts.register(%{"email" => "bad"})
      assert Repo.aggregate(User, :count) == 0
      assert Repo.aggregate(Session, :count) == 0
    end
  end

  describe "login/2" do
    test "opens a new session on every login" do
      user = user_fixture()

      assert {:ok, _user, first} = Accounts.login(user.email, valid_password())
      assert {:ok, _user, second} = Accounts.login(user.email, valid_password())

      assert session_id(first) != session_id(second)
      assert Repo.aggregate(Session, :count) == 2
    end

    test "rejects invalid credentials" do
      assert {:error, :invalid_credentials} = Accounts.login(unique_email(), valid_password())
    end
  end

  describe "refresh/1" do
    setup do
      user = user_fixture()
      %{user: user, tokens: tokens_fixture(user)}
    end

    test "rotates the refresh token", %{user: user, tokens: tokens} do
      assert {:ok, %User{id: user_id}, new_tokens} = Accounts.refresh(tokens.refresh_token)

      assert user_id == user.id
      assert new_tokens.refresh_token != tokens.refresh_token
      assert session_id(new_tokens) == session_id(tokens)

      session = Repo.get!(Session, session_id(tokens))
      assert session.last_refreshed_at
    end

    test "revokes the session when a rotated token is reused", %{tokens: tokens} do
      ref =
        :telemetry_test.attach_event_handlers(self(), [[:jwt_elixir, :auth, :refresh_token_reuse]])

      {:ok, _user, new_tokens} = Accounts.refresh(tokens.refresh_token)

      assert {:error, :invalid_refresh_token} = Accounts.refresh(tokens.refresh_token)

      session_id = session_id(tokens)

      assert_received {[:jwt_elixir, :auth, :refresh_token_reuse], ^ref, %{count: 1},
                       %{session_id: ^session_id}}

      assert %Session{revoked_reason: :refresh_token_reuse} = Repo.get!(Session, session_id)
      # The attacker may have used the token first: the newest pair dies too.
      assert {:error, :invalid_refresh_token} = Accounts.refresh(new_tokens.refresh_token)
    end

    test "rejects an expired refresh token", %{tokens: tokens} do
      expire_session(tokens, refresh_token_expires_at: past())
      assert {:error, :invalid_refresh_token} = Accounts.refresh(tokens.refresh_token)
    end

    test "rejects a refresh token of an expired session", %{tokens: tokens} do
      expire_session(tokens, expires_at: past())
      assert {:error, :invalid_refresh_token} = Accounts.refresh(tokens.refresh_token)
    end

    test "never extends a session beyond its absolute lifetime", %{tokens: tokens} do
      soon = DateTime.add(DateTime.utc_now(:second), 60, :second)
      expire_session(tokens, expires_at: soon)

      assert {:ok, _user, new_tokens} = Accounts.refresh(tokens.refresh_token)
      assert new_tokens.refresh_token_expires_in <= 60
    end

    test "rejects malformed and unknown tokens" do
      {unknown, _hash} = RefreshToken.generate(Ecto.UUID.generate())

      for token <- [nil, 42, "", "rt_", "rt_not-base64!", "jwt.looking.token", unknown] do
        assert {:error, :invalid_refresh_token} = Accounts.refresh(token)
      end
    end
  end

  describe "logout/2" do
    setup do
      user = user_fixture()
      %{user: user, first: tokens_fixture(user), second: tokens_fixture(user)}
    end

    test "ends only the current session", %{user: user, first: first, second: second} do
      assert :ok = Accounts.logout(Scope.for_user(user, session_id(first)))

      assert Accounts.get_user_by_session(user.id, session_id(first)) == nil
      assert %User{} = Accounts.get_user_by_session(user.id, session_id(second))
      assert %Session{revoked_reason: :logout} = Repo.get!(Session, session_id(first))
    end

    test "ends every session with everywhere: true", %{user: user, first: first, second: second} do
      assert :ok = Accounts.logout(Scope.for_user(user, session_id(first)), everywhere: true)

      assert Accounts.get_user_by_session(user.id, session_id(first)) == nil
      assert Accounts.get_user_by_session(user.id, session_id(second)) == nil
      assert {:error, :invalid_refresh_token} = Accounts.refresh(second.refresh_token)
    end

    test "cannot end someone else's session", %{first: first} do
      intruder = user_fixture()
      :ok = Accounts.logout(Scope.for_user(intruder, session_id(first)))

      assert %Session{revoked_at: nil} = Repo.get!(Session, session_id(first))
    end
  end

  describe "get_user_by_session/2" do
    test "returns nil for invalid ids" do
      assert Accounts.get_user_by_session("nope", "nope") == nil
      assert Accounts.get_user_by_session(Ecto.UUID.generate(), Ecto.UUID.generate()) == nil
    end

    test "returns nil when the session belongs to another user" do
      tokens = tokens_fixture(user_fixture())
      other = user_fixture()

      assert Accounts.get_user_by_session(other.id, session_id(tokens)) == nil
    end
  end

  describe "prune_sessions/1" do
    test "deletes expired and long revoked sessions only" do
      user = user_fixture()
      [active, expired, just_revoked, old_revoked] = for _ <- 1..4, do: tokens_fixture(user)

      expire_session(expired, refresh_token_expires_at: past())
      expire_session(just_revoked, revoked_at: past(60))
      expire_session(old_revoked, revoked_at: past(2 * 24 * 60 * 60))

      assert Accounts.prune_sessions() == 2

      remaining = Session |> Repo.all() |> Enum.map(& &1.id) |> Enum.sort()
      assert remaining == Enum.sort([session_id(active), session_id(just_revoked)])
    end

    test "runs periodically from the pruner process" do
      tokens = tokens_fixture(user_fixture())
      expire_session(tokens, refresh_token_expires_at: past())

      pid = start_supervised!({SessionPruner, interval: :timer.hours(1)})
      Sandbox.allow(Repo, self(), pid)
      send(pid, :prune)
      # Waits until the pruner has handled the message.
      _ = :sys.get_state(pid)

      assert Repo.aggregate(Session, :count) == 0
    end
  end

  defp past(seconds \\ 1), do: DateTime.add(DateTime.utc_now(:second), -seconds, :second)

  defp expire_session(tokens, changes) do
    Session
    |> Repo.get!(session_id(tokens))
    |> Ecto.Changeset.change(changes)
    |> Repo.update!()
  end
end
