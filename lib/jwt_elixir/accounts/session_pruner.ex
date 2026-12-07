defmodule JwtElixir.Accounts.SessionPruner do
  @moduledoc """
  Periodically deletes sessions that can no longer be used.

  A plain `GenServer` is enough for a single instance. With several nodes
  every node would prune, which is harmless (the delete is idempotent); a job
  queue such as Oban is the usual next step when that matters.
  """
  use GenServer

  require Logger

  @doc """
  Starts the pruner. Options: `:interval` (milliseconds, required).
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl GenServer
  def init(opts) do
    interval = Keyword.fetch!(opts, :interval)
    schedule(interval)
    {:ok, %{interval: interval}}
  end

  @impl GenServer
  def handle_info(:prune, %{interval: interval} = state) do
    count = JwtElixir.Accounts.prune_sessions()
    if count > 0, do: Logger.info("Pruned #{count} expired or revoked sessions")
    schedule(interval)
    {:noreply, state}
  end

  defp schedule(interval), do: Process.send_after(self(), :prune, interval)
end
