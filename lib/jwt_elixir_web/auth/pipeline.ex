defmodule JwtElixirWeb.AuthPipeline do
  @moduledoc """
  Authenticates a request from its `Authorization: Bearer <jwt>` header.

  1. verifies the signature, issuer, expiry and that `typ` is `"access"`;
  2. loads the user, checking in the same query that the session in the
     `sid` claim is still active (so logout is immediate);
  3. assigns `:current_scope` (`JwtElixir.Accounts.Scope`) for controllers.

  Failures are answered by `JwtElixirWeb.AuthErrorHandler`.
  """
  use Guardian.Plug.Pipeline,
    otp_app: :jwt_elixir,
    module: JwtElixir.Guardian,
    error_handler: JwtElixirWeb.AuthErrorHandler

  alias JwtElixir.Accounts.Scope

  plug Guardian.Plug.VerifyHeader,
    scheme: "Bearer",
    claims: %{"typ" => JwtElixir.Guardian.token_type()}

  plug Guardian.Plug.EnsureAuthenticated
  plug Guardian.Plug.LoadResource
  plug :put_current_scope

  @doc false
  def put_current_scope(conn, _opts) do
    user = Guardian.Plug.current_resource(conn)
    %{"sid" => session_id} = Guardian.Plug.current_claims(conn)
    Logger.metadata(user_id: user.id)

    assign(conn, :current_scope, Scope.for_user(user, session_id))
  end
end
