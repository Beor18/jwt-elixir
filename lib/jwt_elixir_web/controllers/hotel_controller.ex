defmodule JwtElixirWeb.HotelController do
  @moduledoc """
  CRUD for hotels. Anyone signed in can read; only the owner can change.
  """
  use JwtElixirWeb, :controller

  alias JwtElixir.Hotels
  alias JwtElixir.Pagination
  alias OpenApiSpex.Schema

  tags(["Hotels"])
  security([%{"bearerAuth" => []}])

  @unauthorized {"Missing or invalid access token", "application/problem+json", Schemas.Problem}
  @not_found {"Hotel not found", "application/problem+json", Schemas.Problem}
  @forbidden {"Only the owner can change this hotel", "application/problem+json", Schemas.Problem}
  @invalid {"Validation failed", "application/problem+json", Schemas.ValidationProblem}
  @id_param [
    id: [in: :path, description: "Hotel id", schema: %Schema{type: :string, format: :uuid}]
  ]

  operation(:index,
    summary: "List hotels",
    description: "Newest first, paginated.",
    parameters: [
      page: [
        in: :query,
        schema: %Schema{type: :integer, minimum: 1, maximum: Pagination.max_page(), default: 1}
      ],
      page_size: [
        in: :query,
        schema: %Schema{
          type: :integer,
          minimum: 1,
          maximum: Pagination.max_page_size(),
          default: Pagination.default_page_size()
        }
      ]
    ],
    responses: %{
      200 => {"A page of hotels", "application/json", Schemas.HotelListResponse},
      401 => @unauthorized,
      422 =>
        {"Invalid pagination parameters", "application/problem+json", Schemas.ValidationProblem}
    }
  )

  def index(conn, params) do
    with {:ok, pagination} <- Pagination.new(params) do
      page = Hotels.list_hotels(conn.assigns.current_scope, pagination)
      render(conn, :index, page: page)
    end
  end

  operation(:create,
    summary: "Create a hotel",
    description: "The signed-in user becomes the owner.",
    request_body: {"Hotel", "application/json", Schemas.HotelParams, required: true},
    responses: %{
      201 => {"Hotel created", "application/json", Schemas.HotelResponse},
      401 => @unauthorized,
      422 => @invalid
    }
  )

  def create(conn, params) do
    with {:ok, hotel} <- Hotels.create_hotel(conn.assigns.current_scope, params) do
      conn
      |> put_status(:created)
      |> put_resp_header("location", ~p"/api/v1/hotels/#{hotel}")
      |> render(:show, hotel: hotel)
    end
  end

  operation(:show,
    summary: "Get a hotel",
    parameters: @id_param,
    responses: %{
      200 => {"The hotel", "application/json", Schemas.HotelResponse},
      401 => @unauthorized,
      404 => @not_found
    }
  )

  def show(conn, %{"id" => id}) do
    with {:ok, hotel} <- fetch_hotel(conn, id) do
      render(conn, :show, hotel: hotel)
    end
  end

  operation(:update,
    summary: "Update a hotel",
    description: "Partial update: send only the fields to change. Owner only.",
    parameters: @id_param,
    request_body: {"Fields to change", "application/json", Schemas.HotelParams, required: true},
    responses: %{
      200 => {"Hotel updated", "application/json", Schemas.HotelResponse},
      401 => @unauthorized,
      403 => @forbidden,
      404 => @not_found,
      422 => @invalid
    }
  )

  def update(conn, %{"id" => id} = params) do
    scope = conn.assigns.current_scope

    with {:ok, hotel} <- fetch_hotel(conn, id),
         {:ok, hotel} <- Hotels.update_hotel(scope, hotel, params) do
      render(conn, :show, hotel: hotel)
    end
  end

  operation(:delete,
    summary: "Delete a hotel",
    description: "Owner only.",
    parameters: @id_param,
    responses: %{
      204 => "Hotel deleted",
      401 => @unauthorized,
      403 => @forbidden,
      404 => @not_found
    }
  )

  def delete(conn, %{"id" => id}) do
    scope = conn.assigns.current_scope

    with {:ok, hotel} <- fetch_hotel(conn, id),
         {:ok, _hotel} <- Hotels.delete_hotel(scope, hotel) do
      send_resp(conn, :no_content, "")
    end
  end

  defp fetch_hotel(conn, id) do
    case Hotels.get_hotel(conn.assigns.current_scope, id) do
      nil -> {:error, :not_found}
      hotel -> {:ok, hotel}
    end
  end
end
