defmodule JwtElixirWeb.Schemas.UserResponse do
  @moduledoc false
  require OpenApiSpex

  OpenApiSpex.schema(%{
    title: "UserResponse",
    type: :object,
    properties: %{data: JwtElixirWeb.Schemas.User},
    required: [:data]
  })
end
