defmodule JwtElixir.Repo do
  use Ecto.Repo,
    otp_app: :jwt_elixir,
    adapter: Ecto.Adapters.Postgres
end
