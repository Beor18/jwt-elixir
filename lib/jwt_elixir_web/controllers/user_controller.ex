defmodule JwtElixirWeb.UserController do
  @moduledoc """
  The signed-in user.
  """
  use JwtElixirWeb, :controller

  tags(["Users"])

  operation(:me,
    summary: "Current user",
    security: [%{"bearerAuth" => []}],
    responses: %{
      200 => {"The user that owns the access token", "application/json", Schemas.UserResponse},
      401 => {"Missing or invalid access token", "application/problem+json", Schemas.Problem}
    }
  )

  def me(conn, _params) do
    render(conn, :show, user: conn.assigns.current_scope.user)
  end
end
