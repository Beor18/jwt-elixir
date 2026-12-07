defmodule JwtElixirWeb.AuthErrorHandler do
  @moduledoc """
  Answers authentication failures with `401 Unauthorized`, a Problem Details
  body and the `WWW-Authenticate` header defined by RFC 6750.
  """
  @behaviour Guardian.Plug.ErrorHandler

  import Plug.Conn

  alias JwtElixirWeb.ProblemDetails

  @impl Guardian.Plug.ErrorHandler
  def auth_error(conn, {type, _reason}, _opts) do
    {header, detail} = describe(type)

    conn
    |> put_resp_header("www-authenticate", header)
    |> ProblemDetails.send_problem(:unauthorized, detail: detail)
  end

  # RFC 6750 section 3.1: no error code when the request had no credentials.
  defp describe(:unauthenticated) do
    {~s(Bearer realm="jwt_elixir"), "Send an access token in the Authorization header."}
  end

  defp describe(:no_resource_found) do
    {~s(Bearer realm="jwt_elixir", error="invalid_token"),
     "The session of this access token has ended. Log in again."}
  end

  defp describe(_invalid_token) do
    {~s(Bearer realm="jwt_elixir", error="invalid_token"),
     "The access token is invalid or has expired."}
  end
end
