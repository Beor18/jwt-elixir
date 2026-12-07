defmodule JwtElixir.AccountsFixtures do
  @moduledoc """
  Test helpers for creating users and sessions through `JwtElixir.Accounts`.
  """

  alias JwtElixir.Accounts
  alias JwtElixir.Accounts.Scope

  def unique_email, do: "user#{System.unique_integer([:positive])}@example.com"
  def valid_password, do: "correct horse battery staple"

  def valid_user_attributes(attrs \\ %{}) do
    Map.merge(%{"email" => unique_email(), "password" => valid_password()}, attrs)
  end

  def user_fixture(attrs \\ %{}) do
    {:ok, user} = attrs |> valid_user_attributes() |> Accounts.create_user()
    user
  end

  @doc "Logs `user` in, opening a new session, and returns its tokens."
  def tokens_fixture(user) do
    {:ok, _user, tokens} = Accounts.login(user.email, valid_password())
    tokens
  end

  @doc "Returns the scope of a freshly logged in session of `user`."
  def scope_fixture(user \\ user_fixture()) do
    tokens = tokens_fixture(user)
    {:ok, claims} = JwtElixir.Guardian.decode_and_verify(tokens.access_token)
    Scope.for_user(user, claims["sid"])
  end

  @doc "Session id stored in an access token."
  def session_id(%{access_token: access_token}) do
    {:ok, %{"sid" => session_id}} = JwtElixir.Guardian.decode_and_verify(access_token)
    session_id
  end
end
