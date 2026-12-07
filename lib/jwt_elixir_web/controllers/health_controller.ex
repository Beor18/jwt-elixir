defmodule JwtElixirWeb.HealthController do
  @moduledoc """
  Health check for load balancers, Docker and Kubernetes probes.
  """
  use JwtElixirWeb, :controller

  alias Ecto.Adapters.SQL

  tags(["Operations"])

  operation(:show,
    summary: "Health check",
    description: "Returns 200 when the API can reach its database, 503 otherwise.",
    responses: %{
      200 => {"Healthy", "application/json", Schemas.Health},
      503 => {"Database unreachable", "application/json", Schemas.Health}
    }
  )

  def show(conn, _params) do
    version = :jwt_elixir |> Application.spec(:vsn) |> to_string()

    if database_up?() do
      json(conn, %{status: "ok", checks: %{database: "ok"}, version: version})
    else
      conn
      |> put_status(:service_unavailable)
      |> json(%{status: "error", checks: %{database: "unreachable"}, version: version})
    end
  end

  defp database_up? do
    match?({:ok, _result}, SQL.query(JwtElixir.Repo, "SELECT 1", [], timeout: 1_000))
  rescue
    DBConnection.ConnectionError -> false
  end
end
