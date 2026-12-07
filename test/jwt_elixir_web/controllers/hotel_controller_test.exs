defmodule JwtElixirWeb.HotelControllerTest do
  use JwtElixirWeb.ConnCase, async: true

  import JwtElixir.HotelsFixtures

  alias JwtElixir.Accounts.Scope

  setup :register_and_log_in_user

  setup %{user: user, tokens: tokens} do
    %{scope: Scope.for_user(user, session_id(tokens))}
  end

  describe "GET /api/v1/hotels" do
    test "lists hotels with pagination metadata", %{conn: conn, scope: scope} do
      for _ <- 1..3, do: hotel_fixture(scope)

      conn = get(conn, ~p"/api/v1/hotels?page_size=2")

      assert %{"data" => [_, _], "meta" => meta} = api_response(conn, 200)
      assert meta == %{"page" => 1, "page_size" => 2, "total_entries" => 3, "total_pages" => 2}
    end

    test "validates pagination parameters", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/hotels?page_size=1000")

      assert %{"errors" => %{"page_size" => ["must be less than or equal to 100"]}} =
               problem_response(conn, 422)
    end

    test "answers 422, not 500, for a page number too large for the database", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/hotels?page=99999999999999999999")

      assert %{"errors" => %{"page" => ["must be less than or equal to 1000000"]}} =
               problem_response(conn, 422)
    end
  end

  describe "POST /api/v1/hotels" do
    test "creates a hotel owned by the user", %{conn: conn, user: user} do
      conn = post(conn, ~p"/api/v1/hotels", %{"name" => "Hotel Iguazú", "price" => 129.9})

      assert %{"data" => %{"id" => id} = hotel} = api_response(conn, 201)
      assert hotel["price"] == "129.90"
      assert hotel["owner_id"] == user.id
      assert get_resp_header(conn, "location") == ["/api/v1/hotels/#{id}"]
    end

    test "answers invalid data with field errors", %{conn: conn} do
      conn = post(conn, ~p"/api/v1/hotels", %{"price" => "free"})

      assert %{"errors" => %{"name" => ["can't be blank"], "price" => ["is invalid"]}} =
               problem_response(conn, 422)
    end
  end

  describe "GET /api/v1/hotels/:id" do
    test "returns the hotel", %{conn: conn, scope: scope} do
      hotel = hotel_fixture(scope)
      conn = get(conn, ~p"/api/v1/hotels/#{hotel}")

      assert %{"data" => %{"id" => id, "price" => "129.90"}} = api_response(conn, 200)
      assert id == hotel.id
    end

    test "answers 404 for unknown and malformed ids", %{conn: conn} do
      for id <- [Ecto.UUID.generate(), "42", "drop table hotels"] do
        assert problem_response(get(conn, ~p"/api/v1/hotels/#{id}"), 404)
      end
    end
  end

  describe "PATCH /api/v1/hotels/:id" do
    test "the owner can change some fields", %{conn: conn, scope: scope} do
      hotel = hotel_fixture(scope, %{"name" => "Before"})
      conn = patch(conn, ~p"/api/v1/hotels/#{hotel}", %{"price" => "80"})

      assert %{"data" => %{"name" => "Before", "price" => "80.00"}} = api_response(conn, 200)
    end

    test "other users get 403", %{conn: conn} do
      hotel = hotel_fixture(scope_fixture())
      conn = patch(conn, ~p"/api/v1/hotels/#{hotel}", %{"name" => "Mine now"})

      assert problem_response(conn, 403)
    end

    test "validates the fields", %{conn: conn, scope: scope} do
      hotel = hotel_fixture(scope)
      conn = patch(conn, ~p"/api/v1/hotels/#{hotel}", %{"name" => ""})

      assert %{"errors" => %{"name" => ["can't be blank"]}} = problem_response(conn, 422)
    end

    test "answers 404 for an unknown id", %{conn: conn} do
      conn = patch(conn, ~p"/api/v1/hotels/#{Ecto.UUID.generate()}", %{"name" => "Ghost"})
      assert problem_response(conn, 404)
    end
  end

  describe "DELETE /api/v1/hotels/:id" do
    test "the owner can delete it", %{conn: conn, scope: scope} do
      hotel = hotel_fixture(scope)

      assert api_response(delete(conn, ~p"/api/v1/hotels/#{hotel}"), 204) == nil
      assert problem_response(get(conn, ~p"/api/v1/hotels/#{hotel}"), 404)
    end

    test "other users get 403", %{conn: conn} do
      hotel = hotel_fixture(scope_fixture())
      assert problem_response(delete(conn, ~p"/api/v1/hotels/#{hotel}"), 403)
    end

    test "answers 404 for an unknown id", %{conn: conn} do
      assert problem_response(delete(conn, ~p"/api/v1/hotels/#{Ecto.UUID.generate()}"), 404)
    end
  end

  test "every route requires an access token", %{scope: scope} do
    hotel = hotel_fixture(scope)
    conn = build_conn()

    for conn <- [
          get(conn, ~p"/api/v1/hotels"),
          post(conn, ~p"/api/v1/hotels", %{}),
          get(conn, ~p"/api/v1/hotels/#{hotel}"),
          patch(conn, ~p"/api/v1/hotels/#{hotel}", %{}),
          delete(conn, ~p"/api/v1/hotels/#{hotel}")
        ] do
      assert problem_response(conn, 401)
    end
  end
end
