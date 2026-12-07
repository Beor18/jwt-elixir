defmodule JwtElixirWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :jwt_elixir

  # A stateless JSON API: no cookies, sessions or sockets.

  plug Plug.Static,
    at: "/",
    from: :jwt_elixir,
    gzip: false,
    only: JwtElixirWeb.static_paths()

  # Code reloading can be explicitly enabled under the
  # :code_reloader configuration of your endpoint.
  if code_reloading? do
    plug Phoenix.CodeReloader
    plug Phoenix.Ecto.CheckRepoStatus, otp_app: :jwt_elixir
  end

  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:phoenix, :endpoint]

  # Answers CORS preflight requests before any body is parsed.
  plug Corsica,
    origins: {JwtElixirWeb.CORS, :allowed_origin?, []},
    allow_methods: ~w(GET POST PATCH DELETE),
    allow_headers: ~w(authorization content-type),
    expose_headers: ~w(location retry-after x-request-id),
    max_age: 600

  plug Plug.Parsers,
    parsers: [:json],
    pass: ["*/*"],
    length: 1_000_000,
    json_decoder: Phoenix.json_library()

  plug Plug.Head
  plug JwtElixirWeb.Router
end
