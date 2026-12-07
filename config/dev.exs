import Config

# Database. Defaults match the `db` service in docker-compose.yml.
config :jwt_elixir, JwtElixir.Repo,
  username: System.get_env("DB_USER", "postgres"),
  password: System.get_env("DB_PASSWORD", "postgres"),
  hostname: System.get_env("DB_HOST", "localhost"),
  port: String.to_integer(System.get_env("DB_PORT", "5432")),
  database: "jwt_elixir_dev",
  stacktrace: true,
  show_sensitive_data_on_connection_error: true,
  pool_size: 10

# For development, we disable any cache and enable debugging and code reloading.
config :jwt_elixir, JwtElixirWeb.Endpoint,
  # Bind to 0.0.0.0 so the server is reachable from a container host.
  # Change to `ip: {127, 0, 0, 1}` to allow access only from this machine.
  http: [ip: {0, 0, 0, 0}],
  check_origin: false,
  code_reloader: true,
  debug_errors: true,
  # Development only. Production reads SECRET_KEY_BASE from the environment.
  secret_key_base: "R0RfRX3cPEgpijg9fdO4YfEXBEkxPFymHfoJ1v6wId6ggMbVUXc0AO9L5DTVT2RQ",
  watchers: []

# Development only. Production reads JWT_SECRET from the environment.
config :jwt_elixir, JwtElixir.Guardian,
  secret_key:
    "dev-only-jwt-secret-+it4fg8ZBuN/2cTixniZSOI6XFiXkiXmTKck/mmRSMAKzAIm7k3eo2HnPfdL2vbo"

# Typical front-end dev servers (Vite, Next.js / Create React App).
config :jwt_elixir, :cors_origins, ["http://localhost:5173", "http://localhost:3000"]

# Enable dev-only routes.
config :jwt_elixir, dev_routes: true

# Do not include metadata nor timestamps in development logs
config :logger, :default_formatter, format: "[$level] $message\n"

# Set a higher stacktrace during development. Avoid configuring such
# in production as building large stacktraces may be expensive.
config :phoenix, :stacktrace_depth, 20

# Initialize plugs at runtime for faster development compilation
config :phoenix, :plug_init_mode, :runtime
