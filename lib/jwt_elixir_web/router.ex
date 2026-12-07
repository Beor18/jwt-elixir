defmodule JwtElixirWeb.Router do
  use JwtElixirWeb, :router

  # JSON API. Responses are never meant to be rendered as documents, so the
  # content security policy forbids everything (OWASP REST Security).
  pipeline :api do
    plug :accepts, ["json"]

    plug :put_secure_browser_headers, %{
      "content-security-policy" => "default-src 'none'; frame-ancestors 'none'"
    }

    plug OpenApiSpex.Plug.PutApiSpec, module: JwtElixirWeb.ApiSpec
  end

  pipeline :auth_rate_limited do
    plug JwtElixirWeb.Plugs.RateLimit, bucket: :auth
  end

  pipeline :authenticated do
    plug JwtElixirWeb.AuthPipeline
  end

  # Swagger UI, pinned to one version. Scripts and styles are allowed only
  # from that CDN path and through a per-request nonce, never as arbitrary
  # inline code. The one inline style attribute Swagger UI sets is allowed
  # by its hash; update @swagger_ui_style_hash when upgrading Swagger UI.
  @swagger_ui "https://cdnjs.cloudflare.com/ajax/libs/swagger-ui/5.17.14"
  @swagger_ui_style_hash "'sha256-RL3ie0nH+Lzz2YNqQN83mnU0J1ot4QL7b99vMdIX99w='"

  pipeline :docs do
    plug :accepts, ["html"]
    # Strict default, replaced by the nonce based policy right below.
    plug :put_secure_browser_headers, %{"content-security-policy" => "default-src 'none'"}
    plug :put_docs_content_security_policy
  end

  scope "/", JwtElixirWeb do
    get "/", DocsController, :index
  end

  scope "/api" do
    pipe_through :api

    get "/openapi", OpenApiSpex.Plug.RenderSpec, []
    get "/health", JwtElixirWeb.HealthController, :show
  end

  scope "/api" do
    pipe_through :docs

    get "/docs", OpenApiSpex.Plug.SwaggerUI,
      path: "/api/openapi",
      swagger_ui_js_bundle_url: "#{@swagger_ui}/swagger-ui-bundle.js",
      swagger_ui_js_standalone_preset_url: "#{@swagger_ui}/swagger-ui-standalone-preset.js",
      swagger_ui_css_url: "#{@swagger_ui}/swagger-ui.css",
      title: "JWT Elixir API",
      persist_authorization: true,
      display_request_duration: true,
      csp_nonce_assign_key: %{script: :csp_nonce, style: :csp_nonce}
  end

  scope "/api/v1", JwtElixirWeb do
    pipe_through [:api, :auth_rate_limited]

    post "/auth/register", AuthController, :register
    post "/auth/login", AuthController, :login
    post "/auth/refresh", AuthController, :refresh
  end

  scope "/api/v1", JwtElixirWeb do
    pipe_through [:api, :authenticated]

    post "/auth/logout", AuthController, :logout
    get "/me", UserController, :me

    resources "/hotels", HotelController, only: [:index, :show, :create, :delete]
    patch "/hotels/:id", HotelController, :update
  end

  defp put_docs_content_security_policy(conn, _opts) do
    nonce = 18 |> :crypto.strong_rand_bytes() |> Base.encode64()

    csp =
      Enum.join(
        [
          "default-src 'none'",
          "script-src 'nonce-#{nonce}' #{@swagger_ui}/",
          "style-src 'nonce-#{nonce}' 'unsafe-hashes' #{@swagger_ui_style_hash} #{@swagger_ui}/",
          "img-src 'self' data:",
          "connect-src 'self'",
          "base-uri 'none'",
          "form-action 'self'",
          "frame-ancestors 'none'"
        ],
        "; "
      )

    conn
    |> assign(:csp_nonce, nonce)
    |> put_resp_header("content-security-policy", csp)
  end
end
