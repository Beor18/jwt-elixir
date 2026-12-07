defmodule JwtElixir.Accounts.User do
  @moduledoc """
  A registered user.

  Passwords are hashed with Argon2id, the algorithm recommended by OWASP, and
  the plain text password only ever lives in the virtual `:password` field.
  """
  use Ecto.Schema

  import Ecto.Changeset

  @typedoc "A user as stored in the database."
  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          email: String.t() | nil,
          password: String.t() | nil,
          password_hash: String.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  # NIST SP 800-63B-4 asks for at least 15 characters when the password is the
  # only authentication factor, and for no composition rules. The upper bound
  # protects the server from hashing megabytes of input.
  @min_password_length 15
  @max_password_length 128
  @max_email_length 160

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "users" do
    field :email, :string
    field :password, :string, virtual: true, redact: true
    field :password_hash, :string, redact: true

    timestamps(type: :utc_datetime)
  end

  @doc "Minimum number of characters accepted for a password."
  @spec min_password_length() :: pos_integer()
  def min_password_length, do: @min_password_length

  @doc """
  Changeset for registering a user.

  Emails are trimmed and lowercased so `Ada@Example.com` and
  `ada@example.com` are the same account (the column is also `citext`).
  """
  @spec registration_changeset(t(), map()) :: Ecto.Changeset.t()
  def registration_changeset(user, attrs) do
    user
    |> cast(attrs, [:email, :password])
    |> validate_email()
    |> validate_password()
    |> hash_password()
  end

  defp validate_email(changeset) do
    changeset
    |> update_change(:email, &(&1 |> String.trim() |> String.downcase()))
    |> validate_required([:email])
    |> validate_format(:email, ~r/^[^@,;\s]+@[^@,;\s]+\.[^@,;\s]+$/,
      message: "must be a valid email address"
    )
    |> validate_length(:email, max: @max_email_length)
    |> unsafe_validate_unique(:email, JwtElixir.Repo)
    |> unique_constraint(:email)
  end

  defp validate_password(changeset) do
    changeset
    |> validate_required([:password])
    |> validate_length(:password, min: @min_password_length, max: @max_password_length)
  end

  defp hash_password(%Ecto.Changeset{valid?: true, changes: %{password: password}} = changeset) do
    changeset
    |> put_change(:password_hash, Argon2.hash_pwd_salt(password))
    |> delete_change(:password)
  end

  defp hash_password(changeset), do: changeset

  @doc """
  Checks `password` against the stored hash in constant time.

  When there is no user, a fake hash is still computed so the response time
  does not reveal whether the email is registered.
  """
  @spec valid_password?(t() | nil, String.t()) :: boolean()
  def valid_password?(%__MODULE__{password_hash: hash}, password)
      when is_binary(hash) and is_binary(password) do
    Argon2.verify_pass(password, hash)
  end

  def valid_password?(_user, _password) do
    Argon2.no_user_verify()
    false
  end
end
