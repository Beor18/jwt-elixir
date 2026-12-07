defmodule JwtElixirWeb.Plugs.RateLimitTest do
  use JwtElixirWeb.ConnCase, async: true

  alias JwtElixirWeb.Plugs.RateLimit

  setup do
    # A unique address per test keeps buckets independent.
    n = System.unique_integer([:positive])
    %{ip: {10, rem(div(n, 65_536), 256), rem(div(n, 256), 256), rem(n, 256)}}
  end

  test "allows requests up to the limit, then answers 429", %{conn: conn, ip: ip} do
    opts = RateLimit.init(bucket: :test, limit: 2, scale_ms: 60_000)
    call = fn -> RateLimit.call(%{conn | remote_ip: ip}, opts) end

    refute call.().halted
    refute call.().halted

    conn = call.()
    assert conn.halted
    assert conn.status == 429
    assert [retry_after] = get_resp_header(conn, "retry-after")
    assert String.to_integer(retry_after) in 1..60

    assert %{"status" => 429, "detail" => "Too many requests." <> _} =
             Jason.decode!(conn.resp_body)
  end

  test "counts each client IP separately", %{conn: conn, ip: ip} do
    opts = RateLimit.init(bucket: :test, limit: 1, scale_ms: 60_000)
    {a, b, c, d} = ip

    refute RateLimit.call(%{conn | remote_ip: ip}, opts).halted
    assert RateLimit.call(%{conn | remote_ip: ip}, opts).halted
    refute RateLimit.call(%{conn | remote_ip: {a, b, c, rem(d + 1, 256)}}, opts).halted
  end

  test "reads limits from the configuration", %{conn: conn, ip: ip} do
    assert [limit: 100_000, scale_ms: _] =
             Application.fetch_env!(:jwt_elixir, :rate_limits)[:auth]

    refute RateLimit.call(%{conn | remote_ip: ip}, RateLimit.init(bucket: :auth)).halted
  end

  test "protects the public auth endpoints", %{conn: conn} do
    routes =
      for route <- JwtElixirWeb.Router.__routes__(),
          route.path in ~w(/api/v1/auth/register /api/v1/auth/login /api/v1/auth/refresh),
          do: route

    assert length(routes) == 3
    assert conn |> post(~p"/api/v1/auth/login", %{}) |> Map.fetch!(:status) == 401
  end
end
