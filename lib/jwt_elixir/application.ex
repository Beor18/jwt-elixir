defmodule JwtElixir.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children =
      [
        JwtElixirWeb.Telemetry,
        JwtElixir.Repo,
        {Phoenix.PubSub, name: JwtElixir.PubSub},
        {JwtElixir.RateLimit, clean_period: :timer.minutes(1)},
        session_pruner(),
        # Start to serve requests, typically the last entry
        JwtElixirWeb.Endpoint
      ]
      |> Enum.reject(&is_nil/1)

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: JwtElixir.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    JwtElixirWeb.Endpoint.config_change(changed, removed)
    :ok
  end

  defp session_pruner do
    case Application.fetch_env!(:jwt_elixir, :auth)[:session_prune_interval] do
      interval when is_integer(interval) -> {JwtElixir.Accounts.SessionPruner, interval: interval}
      _disabled -> nil
    end
  end
end
