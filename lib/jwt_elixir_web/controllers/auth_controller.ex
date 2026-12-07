defmodule JwtElixirWeb.AuthController do
  @moduledoc """
  Register, log in, refresh tokens and log out.
  """
  use JwtElixirWeb, :controller

  alias JwtElixir.Accounts

  tags(["Authentication"])

  operation(:register,
    summary: "Create an account",
    description: "Creates a user and signs them in. Rate limited per IP.",
    request_body: {"Email and password", "application/json", Schemas.Credentials, required: true},
    responses: %{
      201 => {"Account created and signed in", "application/json", Schemas.TokenResponse},
      422 => {"Invalid email or password", "application/problem+json", Schemas.ValidationProblem},
      429 => {"Too many requests", "application/problem+json", Schemas.Problem}
    }
  )

  def register(conn, params) do
    with {:ok, user, tokens} <- Accounts.register(params) do
      conn
      |> put_status(:created)
      |> render(:tokens, user: user, tokens: tokens)
    end
  end

  operation(:login,
    summary: "Log in",
    description: "Exchanges email and password for a token pair. Rate limited per IP.",
    request_body: {"Email and password", "application/json", Schemas.Credentials, required: true},
    responses: %{
      200 => {"Signed in", "application/json", Schemas.TokenResponse},
      401 => {"Invalid email or password", "application/problem+json", Schemas.Problem},
      429 => {"Too many requests", "application/problem+json", Schemas.Problem}
    }
  )

  def login(conn, params) do
    with {:ok, user, tokens} <- Accounts.login(params["email"], params["password"]) do
      render(conn, :tokens, user: user, tokens: tokens)
    end
  end

  operation(:refresh,
    summary: "Refresh the token pair",
    description: """
    Exchanges a refresh token for a new access token **and a new refresh
    token**. The old refresh token stops working. Presenting it again is
    treated as theft and ends the session for everyone holding it.
    """,
    request_body: {"Refresh token", "application/json", Schemas.RefreshRequest, required: true},
    responses: %{
      200 => {"New token pair", "application/json", Schemas.TokenResponse},
      401 =>
        {"Invalid, expired or reused refresh token", "application/problem+json", Schemas.Problem},
      429 => {"Too many requests", "application/problem+json", Schemas.Problem}
    }
  )

  def refresh(conn, params) do
    with {:ok, user, tokens} <- Accounts.refresh(params["refresh_token"]) do
      render(conn, :tokens, user: user, tokens: tokens)
    end
  end

  operation(:logout,
    summary: "Log out",
    description: """
    Ends the current session, or every session of the user with
    `{"everywhere": true}`. Access tokens of ended sessions are rejected
    immediately, not when they expire.
    """,
    security: [%{"bearerAuth" => []}],
    request_body: {"Options", "application/json", Schemas.LogoutRequest, required: false},
    responses: %{
      204 => "Logged out",
      401 => {"Missing or invalid access token", "application/problem+json", Schemas.Problem}
    }
  )

  def logout(conn, params) do
    :ok = Accounts.logout(conn.assigns.current_scope, everywhere: params["everywhere"] == true)
    send_resp(conn, :no_content, "")
  end
end
