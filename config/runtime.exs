import Config

# config/runtime.exs is executed for all environments, including during
# releases. It runs after compilation and before the system starts, so it is
# the place to read secrets and settings from environment variables.
# Every variable is documented in `.env.example` and in the README.

# Start the HTTP server. Releases need PHX_SERVER=true (`bin/server` sets it).
if System.get_env("PHX_SERVER") do
  config :jwt_elixir, JwtElixirWeb.Endpoint, server: true
end

config :jwt_elixir, JwtElixirWeb.Endpoint,
  http: [port: String.to_integer(System.get_env("PORT", "4000"))]

# Comma separated list of browser origins allowed to call the API, or "*".
if cors_origins = System.get_env("CORS_ORIGINS") do
  origins =
    cors_origins
    |> String.split(",", trim: true)
    |> Enum.map(&String.trim/1)

  config :jwt_elixir, :cors_origins, origins
end

if config_env() == :prod do
  fetch_secret! = fn name, hint ->
    value =
      System.get_env(name) ||
        raise """
        environment variable #{name} is missing.
        #{hint}
        """

    if byte_size(value) < 64 do
      raise "environment variable #{name} must be at least 64 characters long. #{hint}"
    end

    value
  end

  database_url =
    System.get_env("DATABASE_URL") ||
      raise """
      environment variable DATABASE_URL is missing.
      For example: ecto://USER:PASS@HOST/DATABASE
      """

  maybe_ipv6 = if System.get_env("ECTO_IPV6") in ~w(true 1), do: [:inet6], else: []

  config :jwt_elixir, JwtElixir.Repo,
    url: database_url,
    ssl: System.get_env("DATABASE_SSL") in ~w(true 1),
    pool_size: String.to_integer(System.get_env("POOL_SIZE", "10")),
    socket_options: maybe_ipv6

  # Signs Phoenix internals. Generate one with: mix phx.gen.secret
  secret_key_base = fetch_secret!.("SECRET_KEY_BASE", "Generate one with: mix phx.gen.secret")

  # Signs access tokens (HS512). Keep it different from SECRET_KEY_BASE so
  # either one can be rotated on its own. Rotating it invalidates every access
  # token at once; clients recover through /auth/refresh, because refresh
  # tokens are opaque and do not depend on this secret.
  config :jwt_elixir, JwtElixir.Guardian,
    secret_key: fetch_secret!.("JWT_SECRET", "Generate one with: mix phx.gen.secret")

  host = System.get_env("PHX_HOST", "localhost")

  config :jwt_elixir, JwtElixirWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      # Enable IPv6 and bind on all interfaces.
      # See https://hexdocs.pm/bandit/Bandit.html#t:options/0
      ip: {0, 0, 0, 0, 0, 0, 0, 0}
    ],
    secret_key_base: secret_key_base
end
