defmodule JwtElixirWeb.FallbackController do
  @moduledoc """
  Translates `{:error, reason}` results from controller actions into
  RFC 9457 problem responses. See `Phoenix.Controller.action_fallback/1`.
  """
  use Phoenix.Controller, formats: [:json]

  alias JwtElixirWeb.ProblemDetails

  def call(conn, {:error, %Ecto.Changeset{} = changeset}) do
    ProblemDetails.send_problem(conn, :unprocessable_content,
      detail: "The request is invalid. See `errors` for details.",
      extensions: %{errors: ProblemDetails.changeset_errors(changeset)}
    )
  end

  def call(conn, {:error, :not_found}) do
    ProblemDetails.send_problem(conn, :not_found, detail: "The resource does not exist.")
  end

  def call(conn, {:error, :forbidden}) do
    ProblemDetails.send_problem(conn, :forbidden,
      detail: "Only the owner of this resource can change it."
    )
  end

  def call(conn, {:error, :invalid_credentials}) do
    ProblemDetails.send_problem(conn, :unauthorized, detail: "Invalid email or password.")
  end

  def call(conn, {:error, :invalid_refresh_token}) do
    ProblemDetails.send_problem(conn, :unauthorized,
      detail: "The refresh token is invalid, expired or revoked. Log in again."
    )
  end
end
