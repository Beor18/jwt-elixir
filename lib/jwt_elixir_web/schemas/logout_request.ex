defmodule JwtElixirWeb.Schemas.LogoutRequest do
  @moduledoc false
  require OpenApiSpex

  alias OpenApiSpex.Schema

  OpenApiSpex.schema(%{
    title: "LogoutRequest",
    type: :object,
    properties: %{
      everywhere: %Schema{
        type: :boolean,
        default: false,
        description: "End every session of the user (all devices), not only this one."
      }
    },
    example: %{"everywhere" => false}
  })
end
