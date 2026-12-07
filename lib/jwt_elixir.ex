defmodule JwtElixir do
  @moduledoc """
  JwtElixir keeps the domain and business logic of the API.

  It is split in two contexts:

    * `JwtElixir.Accounts` - users, password hashing, sessions and
      the rotating refresh tokens that keep them alive.
    * `JwtElixir.Hotels` - the sample resource protected by the API.

  The web layer lives in `JwtElixirWeb`.
  """
end
