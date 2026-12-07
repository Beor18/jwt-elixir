defmodule JwtElixirWeb.AuthJSON do
  @moduledoc false

  alias JwtElixirWeb.UserJSON

  @doc "Renders a token pair together with the signed-in user."
  def tokens(%{user: user, tokens: tokens}) do
    %{
      data: %{
        token_type: "Bearer",
        access_token: tokens.access_token,
        expires_in: tokens.access_token_expires_in,
        refresh_token: tokens.refresh_token,
        refresh_token_expires_in: tokens.refresh_token_expires_in,
        user: UserJSON.data(user)
      }
    }
  end
end
