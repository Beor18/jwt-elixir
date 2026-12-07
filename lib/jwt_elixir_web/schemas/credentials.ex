defmodule JwtElixirWeb.Schemas.Credentials do
  @moduledoc false
  require OpenApiSpex

  alias OpenApiSpex.Schema

  OpenApiSpex.schema(%{
    title: "Credentials",
    description: "Email and password, used to register and to log in.",
    type: :object,
    properties: %{
      email: %Schema{type: :string, format: :email, maxLength: 160, example: "ada@example.com"},
      password: %Schema{
        type: :string,
        format: :password,
        minLength: 15,
        maxLength: 128,
        description: "At least 15 characters (NIST SP 800-63B-4). Long passphrases welcome.",
        example: "correct horse battery staple"
      }
    },
    required: [:email, :password],
    example: %{"email" => "ada@example.com", "password" => "correct horse battery staple"}
  })
end
