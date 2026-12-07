defmodule JwtElixir.Hotels.Hotel do
  @moduledoc """
  A hotel listing, the sample resource protected by the API.

  Prices are stored as `numeric(10, 2)` and handled as `Decimal`, never as
  floats, so `0.1 + 0.2` problems cannot creep into money.
  """
  use Ecto.Schema

  import Ecto.Changeset

  alias JwtElixir.Accounts.User

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          name: String.t() | nil,
          price: Decimal.t() | nil,
          owner_id: Ecto.UUID.t() | nil,
          owner: User.t() | Ecto.Association.NotLoaded.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @max_price Decimal.new("99999999.99")

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "hotels" do
    field :name, :string
    field :price, :decimal

    belongs_to :owner, User

    timestamps(type: :utc_datetime)
  end

  @doc "Changeset for creating or updating a hotel. The owner is never cast."
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(hotel, attrs) do
    hotel
    |> cast(attrs, [:name, :price])
    |> update_change(:name, &trim/1)
    |> validate_required([:name, :price])
    |> validate_length(:name, min: 2, max: 120)
    |> validate_number(:price, greater_than_or_equal_to: 0, less_than_or_equal_to: @max_price)
    |> update_change(:price, &Decimal.round(&1, 2))
    |> check_constraint(:price, name: :price_must_not_be_negative)
    |> foreign_key_constraint(:owner_id)
  end

  defp trim(name) when is_binary(name), do: String.trim(name)
  defp trim(name), do: name
end
