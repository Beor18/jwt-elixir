defmodule JwtElixir.Accounts.Session do
  @moduledoc """
  A login session: one per device or client that signed in.

  A session owns exactly one *current* refresh token. Only its SHA-256 hash is
  stored, so a database leak does not leak usable tokens. Every refresh
  replaces the hash (rotation); presenting an older token for the same session
  is treated as theft and revokes the whole session (reuse detection).

  Access tokens carry the session id in the `sid` claim and are checked
  against this table on every request, so logging out takes effect
  immediately instead of waiting for the JWT to expire.
  """
  use Ecto.Schema

  alias JwtElixir.Accounts.User

  @typedoc "Why a session stopped being valid before it expired."
  @type revoked_reason :: :logout | :logout_everywhere | :refresh_token_reuse

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          user_id: Ecto.UUID.t() | nil,
          user: User.t() | Ecto.Association.NotLoaded.t() | nil,
          refresh_token_hash: binary() | nil,
          refresh_token_expires_at: DateTime.t() | nil,
          expires_at: DateTime.t() | nil,
          last_refreshed_at: DateTime.t() | nil,
          revoked_at: DateTime.t() | nil,
          revoked_reason: revoked_reason() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "user_sessions" do
    field :refresh_token_hash, :binary, redact: true
    field :refresh_token_expires_at, :utc_datetime
    field :expires_at, :utc_datetime
    field :last_refreshed_at, :utc_datetime
    field :revoked_at, :utc_datetime

    field :revoked_reason, Ecto.Enum, values: [:logout, :logout_everywhere, :refresh_token_reuse]

    belongs_to :user, User

    timestamps(type: :utc_datetime)
  end

  @doc "Returns `true` while the session can still be used and refreshed."
  @spec active?(t(), DateTime.t()) :: boolean()
  def active?(%__MODULE__{revoked_at: nil, expires_at: expires_at}, now) do
    DateTime.after?(expires_at, now)
  end

  def active?(%__MODULE__{}, _now), do: false
end
