defmodule JwtElixirWeb.UserControllerTest do
  use JwtElixirWeb.ConnCase, async: true

  alias JwtElixir.Repo

  describe "GET /api/v1/me with a valid access token" do
    setup :register_and_log_in_user

    test "returns the user", %{conn: conn, user: user} do
      conn = get(conn, ~p"/api/v1/me")

      assert %{"data" => %{"id" => id, "email" => email}} = api_response(conn, 200)
      assert id == user.id
      assert email == user.email
    end

    test "rejects the token once the user is deleted", %{conn: conn, user: user} do
      Repo.delete!(user)
      assert problem_response(get(conn, ~p"/api/v1/me"), 401)
    end
  end

  describe "GET /api/v1/me rejects" do
    setup do
      user = user_fixture()
      tokens = tokens_fixture(user)
      %{user: user, session_id: session_id(tokens)}
    end

    test "a request without credentials, as RFC 6750 says", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/me")

      assert %{"detail" => "Send an access token in the Authorization header."} =
               problem_response(conn, 401)

      assert get_resp_header(conn, "www-authenticate") == [~s(Bearer realm="jwt_elixir")]
    end

    test "other schemes and malformed headers", %{conn: conn} do
      for header <- ["Basic dXNlcjpwYXNz", "Bearer", "Bearer not.a.jwt", "token"] do
        conn = conn |> put_req_header("authorization", header) |> get(~p"/api/v1/me")
        assert problem_response(conn, 401)
      end
    end

    test "an expired token", %{conn: conn, user: user, session_id: session_id} do
      {:ok, token, _claims} =
        JwtElixir.Guardian.encode_and_sign(user, %{"sid" => session_id},
          token_type: "access",
          ttl: {-1, :second}
        )

      conn = conn |> put_bearer(token) |> get(~p"/api/v1/me")

      assert %{"detail" => "The access token is invalid or has expired."} =
               problem_response(conn, 401)

      assert get_resp_header(conn, "www-authenticate") == [
               ~s(Bearer realm="jwt_elixir", error="invalid_token")
             ]
    end

    test "a token of another type", %{conn: conn, user: user, session_id: session_id} do
      {:ok, token, _claims} =
        JwtElixir.Guardian.encode_and_sign(user, %{"sid" => session_id}, token_type: "refresh")

      assert problem_response(conn |> put_bearer(token) |> get(~p"/api/v1/me"), 401)
    end

    test "a token without a session", %{conn: conn, user: user} do
      {:ok, token, _claims} = JwtElixir.Guardian.encode_and_sign(user, %{}, token_type: "access")
      assert problem_response(conn |> put_bearer(token) |> get(~p"/api/v1/me"), 401)
    end

    test "a token signed with another secret", %{conn: conn, user: user, session_id: session_id} do
      {:ok, token, _claims} =
        JwtElixir.Guardian.encode_and_sign(user, %{"sid" => session_id},
          token_type: "access",
          secret: String.duplicate("x", 64)
        )

      assert problem_response(conn |> put_bearer(token) |> get(~p"/api/v1/me"), 401)
    end

    test "an unsigned token (alg: none)", %{conn: conn, user: user, session_id: session_id} do
      now = System.system_time(:second)

      claims = %{
        "sub" => user.id,
        "sid" => session_id,
        "typ" => "access",
        "iss" => "jwt_elixir",
        "aud" => "jwt_elixir",
        "iat" => now,
        "exp" => now + 600
      }

      token =
        Enum.map_join([%{"alg" => "none", "typ" => "JWT"}, claims], ".", fn part ->
          part |> Jason.encode!() |> Base.url_encode64(padding: false)
        end) <> "."

      assert problem_response(conn |> put_bearer(token) |> get(~p"/api/v1/me"), 401)
    end

    test "a token whose payload was tampered with", %{conn: conn, user: user} do
      tokens = tokens_fixture(user)
      [header, _payload, signature] = String.split(tokens.access_token, ".")
      payload = Base.url_encode64(Jason.encode!(%{"sub" => user_fixture().id}), padding: false)

      conn =
        conn |> put_bearer(Enum.join([header, payload, signature], ".")) |> get(~p"/api/v1/me")

      assert problem_response(conn, 401)
    end
  end
end
