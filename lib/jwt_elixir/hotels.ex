defmodule JwtElixir.Hotels do
  @moduledoc """
  The Hotels context.

  Authorization rules:

    * any signed-in user can list and read hotels;
    * the user who created a hotel is its owner, and only the owner can
      update or delete it.
  """

  import Ecto.Query, warn: false

  alias JwtElixir.Accounts.Scope
  alias JwtElixir.Hotels.Hotel
  alias JwtElixir.Pagination
  alias JwtElixir.Repo

  @doc """
  Returns one page of hotels, newest first.
  """
  @spec list_hotels(Scope.t(), Pagination.t()) :: Pagination.page(Hotel.t())
  def list_hotels(%Scope{}, %Pagination{} = pagination) do
    Hotel
    |> order_by(desc: :inserted_at, desc: :id)
    |> Pagination.paginate(pagination)
  end

  @doc """
  Gets a hotel by id. Returns `nil` when it does not exist or `id` is not a UUID.
  """
  @spec get_hotel(Scope.t(), term()) :: Hotel.t() | nil
  def get_hotel(%Scope{}, id) do
    case Ecto.UUID.cast(id) do
      {:ok, uuid} -> Repo.get(Hotel, uuid)
      :error -> nil
    end
  end

  @doc """
  Creates a hotel owned by the user in `scope`.
  """
  @spec create_hotel(Scope.t(), map()) :: {:ok, Hotel.t()} | {:error, Ecto.Changeset.t()}
  def create_hotel(%Scope{user: user}, attrs) do
    %Hotel{owner_id: user.id}
    |> Hotel.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a hotel. Only its owner may do it.
  """
  @spec update_hotel(Scope.t(), Hotel.t(), map()) ::
          {:ok, Hotel.t()} | {:error, Ecto.Changeset.t()} | {:error, :forbidden}
  def update_hotel(%Scope{} = scope, %Hotel{} = hotel, attrs) do
    with :ok <- authorize(scope, hotel) do
      hotel
      |> Hotel.changeset(attrs)
      |> Repo.update()
    end
  end

  @doc """
  Deletes a hotel. Only its owner may do it.
  """
  @spec delete_hotel(Scope.t(), Hotel.t()) ::
          {:ok, Hotel.t()} | {:error, Ecto.Changeset.t()} | {:error, :forbidden}
  def delete_hotel(%Scope{} = scope, %Hotel{} = hotel) do
    with :ok <- authorize(scope, hotel) do
      Repo.delete(hotel)
    end
  end

  @doc """
  Returns `:ok` when the user in `scope` owns `hotel`.
  """
  @spec authorize(Scope.t(), Hotel.t()) :: :ok | {:error, :forbidden}
  def authorize(%Scope{user: %{id: user_id}}, %Hotel{owner_id: user_id}), do: :ok
  def authorize(%Scope{}, %Hotel{}), do: {:error, :forbidden}
end
