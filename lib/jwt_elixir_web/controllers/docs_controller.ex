defmodule JwtElixirWeb.DocsController do
  @moduledoc false
  use Phoenix.Controller, formats: [:html, :json]

  use Phoenix.VerifiedRoutes,
    endpoint: JwtElixirWeb.Endpoint,
    router: JwtElixirWeb.Router

  @doc "Sends visitors of `/` to the interactive API documentation."
  def index(conn, _params), do: redirect(conn, to: ~p"/api/docs")
end
