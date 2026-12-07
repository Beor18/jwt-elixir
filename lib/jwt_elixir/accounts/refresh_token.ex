defmodule JwtElixir.Accounts.RefreshToken do
  @moduledoc """
  Encodes and decodes opaque refresh tokens.

  A refresh token looks like `rt_<base64url>` and packs two values:

    * the session id (16 bytes), used to find the session in one primary
      key lookup, and
    * a 256-bit random secret, of which only the SHA-256 hash is stored.

  The `rt_` prefix makes leaked tokens easy to recognise by secret scanners
  and in logs. Refresh tokens are not JWTs on purpose: they must be
  revocable, so they need server-side state anyway, and an opaque value
  reveals nothing about the user.
  """

  @prefix "rt_"
  @secret_bytes 32

  @typedoc "A refresh token as sent to and received from clients."
  @type t :: String.t()

  @doc """
  Builds a new token for `session_id`.

  Returns the token for the client and the hash to store.
  """
  @spec generate(Ecto.UUID.t()) :: {t(), binary()}
  def generate(session_id) do
    secret = :crypto.strong_rand_bytes(@secret_bytes)
    {:ok, raw_session_id} = Ecto.UUID.dump(session_id)
    token = @prefix <> Base.url_encode64(raw_session_id <> secret, padding: false)
    {token, hash(secret)}
  end

  @doc """
  Splits a token into the session id and the hash of its secret.

      iex> JwtElixir.Accounts.RefreshToken.decode("not-a-token")
      :error
  """
  @spec decode(term()) :: {:ok, Ecto.UUID.t(), binary()} | :error
  def decode(@prefix <> encoded) do
    with {:ok, <<raw_session_id::binary-size(16), secret::binary-size(@secret_bytes)>>} <-
           Base.url_decode64(encoded, padding: false),
         {:ok, session_id} <- Ecto.UUID.load(raw_session_id) do
      {:ok, session_id, hash(secret)}
    else
      _invalid -> :error
    end
  end

  def decode(_token), do: :error

  defp hash(secret), do: :crypto.hash(:sha256, secret)
end
