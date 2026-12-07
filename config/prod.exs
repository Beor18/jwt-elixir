import Config

# Force HTTPS in production. This also sets the Strict-Transport-Security
# header (HSTS). The health check is excluded so load balancers can probe the
# container over plain HTTP. `:force_ssl` must be set at compile time.
config :jwt_elixir, JwtElixirWeb.Endpoint,
  force_ssl: [
    rewrite_on: [:x_forwarded_proto],
    exclude: [
      paths: ["/api/health"],
      hosts: ["localhost", "127.0.0.1"]
    ]
  ]

# Do not print debug messages in production
config :logger, level: :info

# Runtime production configuration, including reading of environment
# variables, is done in config/runtime.exs.
