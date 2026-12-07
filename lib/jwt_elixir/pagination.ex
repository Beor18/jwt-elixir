defmodule JwtElixir.Pagination do
  @moduledoc """
  Validated page based pagination.

      iex> {:ok, pagination} = JwtElixir.Pagination.new(%{"page" => "2"})
      iex> {pagination.page, pagination.page_size}
      {2, 20}

      iex> {:error, changeset} = JwtElixir.Pagination.new(%{"page_size" => "500"})
      iex> changeset.valid?
      false
  """
  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query, only: [limit: 2, offset: 2, exclude: 2]

  alias JwtElixir.Repo

  @default_page_size 20
  @max_page_size 100
  # Keeps the SQL offset far below the bigint limit: a page past this point is
  # a client error (422), not a database crash (500).
  @max_page 1_000_000

  @type t :: %__MODULE__{page: pos_integer(), page_size: pos_integer()}

  @typedoc "A page of results and the numbers needed to render navigation."
  @type page(entry) :: %{
          entries: [entry],
          page: pos_integer(),
          page_size: pos_integer(),
          total_entries: non_neg_integer(),
          total_pages: non_neg_integer()
        }

  @primary_key false
  embedded_schema do
    field :page, :integer, default: 1
    field :page_size, :integer, default: @default_page_size
  end

  @doc "Default number of entries per page."
  @spec default_page_size() :: pos_integer()
  def default_page_size, do: @default_page_size

  @doc "Largest page size a client may ask for."
  @spec max_page_size() :: pos_integer()
  def max_page_size, do: @max_page_size

  @doc "Highest page number a client may ask for."
  @spec max_page() :: pos_integer()
  def max_page, do: @max_page

  @doc "Builds pagination from query params, validating both values."
  @spec new(map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def new(params) do
    %__MODULE__{}
    |> cast(params, [:page, :page_size])
    |> validate_required([:page, :page_size])
    |> validate_number(:page, greater_than_or_equal_to: 1, less_than_or_equal_to: @max_page)
    |> validate_number(:page_size,
      greater_than_or_equal_to: 1,
      less_than_or_equal_to: @max_page_size
    )
    |> apply_action(:validate)
  end

  @doc "Runs `query` for the requested page, plus one count query."
  @spec paginate(Ecto.Queryable.t(), t()) :: page(term())
  def paginate(query, %__MODULE__{page: page, page_size: page_size}) do
    total_entries =
      query
      |> exclude(:order_by)
      |> Repo.aggregate(:count)

    entries =
      query
      |> limit(^page_size)
      |> offset(^((page - 1) * page_size))
      |> Repo.all()

    %{
      entries: entries,
      page: page,
      page_size: page_size,
      total_entries: total_entries,
      total_pages: ceil(total_entries / page_size)
    }
  end
end
