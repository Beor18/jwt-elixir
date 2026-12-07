defmodule JwtElixir.RateLimit do
  @moduledoc """
  Fixed window rate limiter backed by ETS.

  Counters live in the memory of the node, which is enough for a single
  instance. When the API runs on several nodes, switch the backend to Redis
  (`hammer_backend_redis`) so every node shares the same counters.

      iex> JwtElixir.RateLimit.hit("doc-example", :timer.minutes(1), 5)
      {:allow, 1}
  """
  use Hammer, backend: :ets
end
