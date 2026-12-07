defmodule JwtElixirWeb do
  @moduledoc """
  The entrypoint for defining the web interface: router and controllers.

  This can be used in your application as:

      use JwtElixirWeb, :controller
      use JwtElixirWeb, :router

  The definitions below will be executed for every controller and router,
  so keep them short and clean, focused on imports, uses and aliases.
  """

  def static_paths, do: ~w(robots.txt)

  def router do
    quote do
      use Phoenix.Router, helpers: false

      # Import common connection and controller functions to use in pipelines
      import Plug.Conn
      import Phoenix.Controller
    end
  end

  def controller do
    quote do
      use Phoenix.Controller, formats: [:json]
      use OpenApiSpex.ControllerSpecs

      import Plug.Conn

      alias JwtElixirWeb.Schemas

      action_fallback JwtElixirWeb.FallbackController

      unquote(verified_routes())
    end
  end

  def verified_routes do
    quote do
      use Phoenix.VerifiedRoutes,
        endpoint: JwtElixirWeb.Endpoint,
        router: JwtElixirWeb.Router,
        statics: JwtElixirWeb.static_paths()
    end
  end

  @doc """
  When used, dispatch to the appropriate controller/router/etc.
  """
  defmacro __using__(which) when is_atom(which) do
    apply(__MODULE__, which, [])
  end
end
