# This file is responsible for configuring your application and its
# dependencies with the aid of the Config module.
#
# It is loaded before any dependency and is restricted to this project.
# Secrets and anything read from the environment belong in
# `config/runtime.exs`, never here.
import Config

config :jwt_elixir,
  ecto_repos: [JwtElixir.Repo],
  generators: [timestamp_type: :utc_datetime, binary_id: true]

config :jwt_elixir, JwtElixir.Repo, migration_primary_key: [type: :binary_id]

# HTTP endpoint (Bandit is the default web server since Phoenix 1.7.11).
config :jwt_elixir, JwtElixirWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [json: JwtElixirWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: JwtElixir.PubSub

# JSON Web Tokens. Only short-lived *access* tokens are JWTs: refresh tokens
# are opaque, single-use secrets stored hashed in the database. See
# `docs/authentication.md` for the full design.
config :jwt_elixir, JwtElixir.Guardian,
  issuer: "jwt_elixir",
  allowed_algos: ["HS512"],
  verify_issuer: true

config :jwt_elixir, :auth,
  # Lifetime of an access token (JWT), in seconds.
  access_token_ttl: 15 * 60,
  # Idle lifetime of a refresh token, in seconds. Every refresh rotates it.
  refresh_token_ttl: 7 * 24 * 60 * 60,
  # Absolute lifetime of a session, in seconds. After this the user must
  # log in again, no matter how often the session was refreshed.
  session_ttl: 30 * 24 * 60 * 60,
  # How often expired and revoked sessions are purged from the database.
  # Set to `false` to disable the pruner.
  session_prune_interval: :timer.hours(1)

# Requests allowed per client IP and time window on the public auth endpoints
# (register, login and refresh).
config :jwt_elixir, :rate_limits, auth: [limit: 10, scale_ms: :timer.minutes(1)]

# Origins allowed to call the API from a browser. Overridden at runtime by
# the CORS_ORIGINS environment variable (see config/runtime.exs).
config :jwt_elixir, :cors_origins, []

# Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id, :user_id, :session_id]

# Never write credentials or tokens to the logs.
config :phoenix, :filter_parameters, ["password", "token", "secret"]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
