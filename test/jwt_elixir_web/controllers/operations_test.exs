defmodule JwtElixirWeb.OperationsTest do
  @moduledoc "Health check, documentation, CORS, security headers and errors."
  use JwtElixirWeb.ConnCase, async: true

  describe "GET /api/health" do
    test "reports the database and the version", %{conn: conn} do
      conn = get(conn, ~p"/api/health")

      assert %{"status" => "ok", "checks" => %{"database" => "ok"}, "version" => "2.0.0"} =
               api_response(conn, 200)
    end
  end

  describe "documentation" do
    test "/ redirects to Swagger UI", %{conn: conn} do
      assert redirected_to(get(conn, "/")) == "/api/docs"
    end

    test "/api/openapi serves the OpenAPI document", %{conn: conn} do
      spec = conn |> get(~p"/api/openapi") |> json_response(200)

      assert %{"openapi" => "3." <> _, "info" => %{"title" => "JWT Elixir API"}} = spec
      assert Map.has_key?(spec["paths"], "/api/v1/auth/refresh")
    end

    test "/api/docs serves Swagger UI behind a nonce based CSP" do
      conn = build_conn() |> put_req_header("accept", "text/html") |> get(~p"/api/docs")

      assert html_response(conn, 200) =~ "swagger-ui"
      [csp] = get_resp_header(conn, "content-security-policy")
      [_, nonce] = Regex.run(~r/script-src 'nonce-([^']+)'/, csp)

      assert conn.resp_body =~ ~s(<script nonce="#{nonce}">)
      assert csp =~ "frame-ancestors 'none'"
      refute csp =~ "unsafe-inline"
    end

    test "robots.txt keeps crawlers out", %{conn: conn} do
      assert conn |> get("/robots.txt") |> response(200) =~ "Disallow: /"
    end
  end

  describe "security headers" do
    test "JSON responses forbid rendering and sniffing", %{conn: conn} do
      conn = get(conn, ~p"/api/health")

      assert get_resp_header(conn, "content-security-policy") == [
               "default-src 'none'; frame-ancestors 'none'"
             ]

      assert get_resp_header(conn, "x-content-type-options") == ["nosniff"]
      assert [_request_id] = get_resp_header(conn, "x-request-id")
    end
  end

  describe "CORS" do
    test "answers preflight requests from allowed origins", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "https://app.example.com")
        |> put_req_header("access-control-request-method", "POST")
        |> put_req_header("access-control-request-headers", "authorization, content-type")
        |> options("/api/v1/auth/login")

      assert conn.status == 200
      assert get_resp_header(conn, "access-control-allow-origin") == ["https://app.example.com"]
      assert [methods] = get_resp_header(conn, "access-control-allow-methods")
      assert methods =~ "POST"
    end

    test "ignores other origins", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "https://evil.example")
        |> get(~p"/api/health")

      assert get_resp_header(conn, "access-control-allow-origin") == []
    end

    test "allows any origin when configured with *" do
      previous = Application.get_env(:jwt_elixir, :cors_origins)
      Application.put_env(:jwt_elixir, :cors_origins, ["*"])
      on_exit(fn -> Application.put_env(:jwt_elixir, :cors_origins, previous) end)

      assert JwtElixirWeb.CORS.allowed_origin?(build_conn(), "https://anything.example")
    end
  end

  describe "errors outside controllers" do
    test "unknown routes answer problem details", %{conn: conn} do
      conn = get(conn, "/api/v1/nope")

      assert %{"type" => "about:blank", "title" => "Not Found", "status" => 404} =
               json_response(conn, 404)
    end

    test "ErrorJSON renders any status" do
      assert JwtElixirWeb.ErrorJSON.render("500.json", %{}) == %{
               type: "about:blank",
               title: "Internal Server Error",
               status: 500
             }
    end
  end
end
