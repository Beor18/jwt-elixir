defmodule JwtElixirWeb.AuthControllerTest do
  use JwtElixirWeb.ConnCase, async: true

  describe "POST /api/v1/auth/register" do
    test "creates the account and signs it in", %{conn: conn} do
      conn =
        post(conn, ~p"/api/v1/auth/register", %{
          "email" => "Ada@Example.com",
          "password" => valid_password()
        })

      assert %{"data" => data} = api_response(conn, 201)
      assert %{"token_type" => "Bearer", "expires_in" => 900, "user" => user} = data
      assert user["email"] == "ada@example.com"
      refute Map.has_key?(user, "password_hash")

      # The access token works right away.
      me = conn |> recycle() |> put_bearer(data["access_token"]) |> get(~p"/api/v1/me")
      assert %{"data" => %{"email" => "ada@example.com"}} = api_response(me, 200)
    end

    test "answers validation errors as problem details", %{conn: conn} do
      user = user_fixture()

      conn =
        post(conn, ~p"/api/v1/auth/register", %{"email" => user.email, "password" => "short"})

      assert %{"errors" => errors, "instance" => "/api/v1/auth/register"} =
               problem_response(conn, 422)

      assert errors == %{
               "email" => ["has already been taken"],
               "password" => ["should be at least 15 character(s)"]
             }
    end

    test "never logs the password", %{conn: conn} do
      log =
        ExUnit.CaptureLog.capture_log([level: :debug], fn ->
          Logger.put_process_level(self(), :debug)
          post(conn, ~p"/api/v1/auth/register", valid_user_attributes())
        end)

      refute log =~ valid_password()
    end
  end

  describe "POST /api/v1/auth/login" do
    setup do
      %{user: user_fixture()}
    end

    test "returns a token pair", %{conn: conn, user: user} do
      conn =
        post(conn, ~p"/api/v1/auth/login", %{
          "email" => user.email,
          "password" => valid_password()
        })

      assert %{"data" => %{"access_token" => _, "refresh_token" => "rt_" <> _}} =
               api_response(conn, 200)
    end

    test "gives the same answer for a wrong password and an unknown email", %{
      conn: conn,
      user: user
    } do
      wrong_password =
        post(conn, ~p"/api/v1/auth/login", %{
          "email" => user.email,
          "password" => "nope nope nope!"
        })

      unknown_email =
        post(conn, ~p"/api/v1/auth/login", %{
          "email" => unique_email(),
          "password" => valid_password()
        })

      missing_fields = post(conn, ~p"/api/v1/auth/login", %{})

      for response <- [wrong_password, unknown_email, missing_fields] do
        assert %{"detail" => "Invalid email or password."} = problem_response(response, 401)
      end
    end
  end

  describe "POST /api/v1/auth/refresh" do
    setup :register_and_log_in_user

    test "rotates the pair", %{conn: conn, tokens: tokens} do
      conn = post(conn, ~p"/api/v1/auth/refresh", %{"refresh_token" => tokens.refresh_token})

      assert %{"data" => data} = api_response(conn, 200)
      assert data["refresh_token"] != tokens.refresh_token
      assert data["access_token"] != tokens.access_token
    end

    test "detects reuse and ends the session", %{conn: conn, tokens: tokens} do
      first = post(conn, ~p"/api/v1/auth/refresh", %{"refresh_token" => tokens.refresh_token})
      %{"data" => %{"access_token" => new_access_token}} = api_response(first, 200)

      reused = post(conn, ~p"/api/v1/auth/refresh", %{"refresh_token" => tokens.refresh_token})
      assert %{"detail" => detail} = problem_response(reused, 401)
      assert detail =~ "Log in again"

      # The access token issued by the legitimate refresh is now rejected too.
      me = build_conn() |> put_bearer(new_access_token) |> get(~p"/api/v1/me")

      assert %{"detail" => "The session of this access token has ended. Log in again."} =
               problem_response(me, 401)
    end

    test "rejects missing and invalid tokens", %{conn: conn} do
      for body <- [%{}, %{"refresh_token" => "rt_nope"}, %{"refresh_token" => ["array"]}] do
        assert problem_response(post(conn, ~p"/api/v1/auth/refresh", body), 401)
      end
    end
  end

  describe "POST /api/v1/auth/logout" do
    setup :register_and_log_in_user

    test "ends the session immediately", %{conn: conn, tokens: tokens} do
      assert api_response(post(conn, ~p"/api/v1/auth/logout"), 204) == nil

      assert problem_response(get(conn, ~p"/api/v1/me"), 401)

      refresh = post(conn, ~p"/api/v1/auth/refresh", %{"refresh_token" => tokens.refresh_token})
      assert problem_response(refresh, 401)
    end

    test "ends every session with everywhere: true", %{conn: conn, user: user} do
      other_device = tokens_fixture(user)

      assert api_response(post(conn, ~p"/api/v1/auth/logout", %{"everywhere" => true}), 204) ==
               nil

      other = build_conn() |> put_bearer(other_device.access_token) |> get(~p"/api/v1/me")
      assert problem_response(other, 401)
    end

    test "keeps other sessions by default", %{conn: conn, user: user} do
      other_device = tokens_fixture(user)
      api_response(post(conn, ~p"/api/v1/auth/logout"), 204)

      other = build_conn() |> put_bearer(other_device.access_token) |> get(~p"/api/v1/me")
      assert api_response(other, 200)
    end

    test "requires an access token" do
      conn = post(build_conn(), ~p"/api/v1/auth/logout")
      assert problem_response(conn, 401)
    end
  end
end
