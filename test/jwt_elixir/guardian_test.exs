defmodule JwtElixir.GuardianTest do
  use JwtElixir.DataCase, async: true

  import JwtElixir.AccountsFixtures

  alias JwtElixir.Accounts.Scope

  test "access tokens carry the session and use HS512" do
    tokens = tokens_fixture(user_fixture())

    [header | _] = String.split(tokens.access_token, ".")

    assert %{"alg" => "HS512", "typ" => "JWT"} =
             header |> Base.url_decode64!(padding: false) |> Jason.decode!()

    assert {:ok, %{"sid" => _, "typ" => "access", "iss" => "jwt_elixir"}} =
             JwtElixir.Guardian.decode_and_verify(tokens.access_token)
  end

  test "only users can be token subjects" do
    assert {:error, :unknown_resource} = JwtElixir.Guardian.subject_for_token(%{id: 1}, %{})
  end

  test "claims without a session are rejected" do
    assert {:error, :invalid_claims} = JwtElixir.Guardian.resource_from_claims(%{"sub" => "x"})
  end

  test "a scope needs a user" do
    assert Scope.for_user(nil) == nil
  end
end
