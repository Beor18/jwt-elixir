defmodule JwtElixirWeb.Plugs.RateLimit do
  @moduledoc """
  Limits requests per client IP with `JwtElixir.RateLimit`.

      plug JwtElixirWeb.Plugs.RateLimit, bucket: :auth

  Limits are read from `config :jwt_elixir, :rate_limits` on every request,
  and can be overridden with the `:limit` and `:scale_ms` options. Rejected
  requests get `429 Too Many Requests` with a `retry-after` header.

  Behind a reverse proxy, `conn.remote_ip` is the proxy's address: rewrite
  it from `x-forwarded-for` (for example with the `remote_ip` package) before
  this plug runs, or every client will share one bucket.
  """
  @behaviour Plug

  import Plug.Conn

  alias JwtElixirWeb.ProblemDetails

  @impl Plug
  def init(opts), do: Keyword.validate!(opts, [:bucket, :limit, :scale_ms])

  @impl Plug
  def call(conn, opts) do
    bucket = Keyword.fetch!(opts, :bucket)
    config = :jwt_elixir |> Application.get_env(:rate_limits, []) |> Keyword.get(bucket, [])
    limit = opts[:limit] || Keyword.fetch!(config, :limit)
    scale_ms = opts[:scale_ms] || Keyword.fetch!(config, :scale_ms)

    case JwtElixir.RateLimit.hit("#{bucket}:#{client_ip(conn)}", scale_ms, limit) do
      {:allow, _count} ->
        conn

      {:deny, retry_after_ms} ->
        retry_after = max(div(retry_after_ms + 999, 1000), 1)

        conn
        |> put_resp_header("retry-after", Integer.to_string(retry_after))
        |> ProblemDetails.send_problem(:too_many_requests,
          detail: "Too many requests. Try again in #{retry_after} seconds."
        )
    end
  end

  defp client_ip(conn), do: conn.remote_ip |> :inet.ntoa() |> to_string()
end
