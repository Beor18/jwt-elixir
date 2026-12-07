defmodule JwtElixirWeb.ConnCase do
  @moduledoc """
  The test case for tests that need a connection.

  Besides `Phoenix.ConnTest`, it provides helpers to sign in and to assert
  that every response matches the OpenAPI spec (`api_response/2`), so the
  published documentation is checked by the same tests that check the code.

  Database changes are rolled back at the end of every test thanks to the SQL
  sandbox, which also lets tests run with `async: true`.
  """

  use ExUnit.CaseTemplate

  import ExUnit.Assertions
  import JwtElixir.AccountsFixtures

  using do
    quote do
      # The default endpoint for testing
      @endpoint JwtElixirWeb.Endpoint

      use JwtElixirWeb, :verified_routes

      # Import conveniences for testing with connections
      import Plug.Conn
      import Phoenix.ConnTest
      import JwtElixirWeb.ConnCase
      import JwtElixir.AccountsFixtures
    end
  end

  setup tags do
    JwtElixir.DataCase.setup_sandbox(tags)

    conn =
      Phoenix.ConnTest.build_conn()
      |> Plug.Conn.put_req_header("accept", "application/json")

    {:ok, conn: conn}
  end

  @doc """
  Setup helper that registers a user and signs the connection in.

      setup :register_and_log_in_user

  Adds `:user`, `:tokens` and an authenticated `:conn` to the test context.
  """
  def register_and_log_in_user(%{conn: conn}) do
    user = user_fixture()
    tokens = tokens_fixture(user)
    %{conn: put_bearer(conn, tokens.access_token), user: user, tokens: tokens}
  end

  @doc "Sets the `Authorization: Bearer` header."
  def put_bearer(conn, token) do
    Plug.Conn.put_req_header(conn, "authorization", "Bearer " <> token)
  end

  @doc """
  Asserts the status, checks the body against the OpenAPI operation that
  handled the request, and returns the decoded body (`nil` for 204).
  """
  def api_response(conn, status) do
    assert conn.status == status,
           "expected status #{status}, got #{conn.status}: #{inspect(conn.resp_body)}"

    # Resolved from the route, because pipelines (auth, rate limit) may halt
    # before Phoenix records the controller in `conn.private`.
    %{plug: controller, plug_opts: action} =
      Phoenix.Router.route_info(JwtElixirWeb.Router, conn.method, conn.request_path, conn.host)

    operation_id = "#{inspect(controller)}.#{action}"

    OpenApiSpex.TestAssertions.assert_operation_response(conn, operation_id)

    if status == 204, do: nil, else: Jason.decode!(conn.resp_body)
  end

  @doc """
  Like `api_response/2` for errors: also asserts the RFC 9457 content type.
  """
  def problem_response(conn, status) do
    assert [content_type | _] = Plug.Conn.get_resp_header(conn, "content-type")
    assert content_type =~ "application/problem+json"

    body = api_response(conn, status)
    assert %{"type" => "about:blank", "status" => ^status, "title" => _} = body
    body
  end
end
