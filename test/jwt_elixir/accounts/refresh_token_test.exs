defmodule JwtElixir.Accounts.RefreshTokenTest do
  use ExUnit.Case, async: true

  alias JwtElixir.Accounts.RefreshToken

  doctest RefreshToken

  test "round-trips the session id and the hash of the secret" do
    session_id = Ecto.UUID.generate()
    {token, hash} = RefreshToken.generate(session_id)

    assert "rt_" <> _ = token
    assert byte_size(hash) == 32
    assert {:ok, ^session_id, ^hash} = RefreshToken.decode(token)
  end

  test "every token is different" do
    session_id = Ecto.UUID.generate()
    {first, _} = RefreshToken.generate(session_id)
    {second, _} = RefreshToken.generate(session_id)

    assert first != second
  end

  test "rejects tampered tokens" do
    {token, _hash} = RefreshToken.generate(Ecto.UUID.generate())

    assert RefreshToken.decode(token <> "A") == :error
    assert RefreshToken.decode(String.slice(token, 0..-2//1)) == :error
    assert RefreshToken.decode(String.replace_prefix(token, "rt_", "xx_")) == :error
    assert RefreshToken.decode(nil) == :error
  end
end
