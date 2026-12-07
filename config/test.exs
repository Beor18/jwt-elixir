import Config

# The MIX_TEST_PARTITION environment variable can be used to provide built-in
# test partitioning in CI. Run `mix help test` for more information.
config :jwt_elixir, JwtElixir.Repo,
  username: System.get_env("DB_USER", "postgres"),
  password: System.get_env("DB_PASSWORD", "postgres"),
  hostname: System.get_env("DB_HOST", "localhost"),
  port: String.to_integer(System.get_env("DB_PORT", "5432")),
  database: "jwt_elixir_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# We don't run a server during test.
config :jwt_elixir, JwtElixirWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "P1S9mZK0lrcN+vuGkkKdKJkvcMJ+mQg9xXli4JpfYTgIzv2jiy4CfZKRpM4Dsjgo",
  server: false

config :jwt_elixir, JwtElixir.Guardian,
  secret_key:
    "test-only-jwt-secret-P1S9mZK0lrcN+vuGkkKdKJkvcMJ+mQg9xXli4JpfYTgIzv2jiy4CfZKRpM4Dsjgo"

# The pruner runs outside the SQL sandbox, so tests call it explicitly.
config :jwt_elixir, :auth, session_prune_interval: false

# Every test shares 127.0.0.1, so the limiter is relaxed here and exercised
# with explicit options in JwtElixirWeb.Plugs.RateLimitTest.
config :jwt_elixir, :rate_limits, auth: [limit: 100_000, scale_ms: :timer.minutes(1)]

config :jwt_elixir, :cors_origins, ["https://app.example.com"]

# Argon2 is deliberately slow. Use the cheapest parameters in tests.
config :argon2_elixir, t_cost: 1, m_cost: 8

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime
