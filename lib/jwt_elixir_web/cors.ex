defmodule JwtElixirWeb.CORS do
  @moduledoc """
  Decides which browser origins may call the API.

  Origins come from `config :jwt_elixir, :cors_origins` (the `CORS_ORIGINS`
  environment variable at runtime) and are read on every request, so they
  can change without recompiling. Use `["*"]` to allow any origin.
  Credentials (cookies) are never allowed: the API authenticates with
  bearer tokens only.
  """

  @doc false
  @spec allowed_origin?(Plug.Conn.t(), String.t()) :: boolean()
  def allowed_origin?(_conn, origin) do
    case Application.get_env(:jwt_elixir, :cors_origins, []) do
      ["*"] -> true
      origins -> origin in origins
    end
  end
end
