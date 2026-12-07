defmodule JwtElixirWeb.ProblemDetails do
  @moduledoc """
  Error responses following RFC 9457, *Problem Details for HTTP APIs*.

  Every error the API returns has the same shape and the
  `application/problem+json` content type:

      {
        "type": "about:blank",
        "title": "Unprocessable Content",
        "status": 422,
        "detail": "The request is invalid. See `errors` for details.",
        "instance": "/api/v1/auth/register",
        "request_id": "GHq0...",
        "errors": {"email": ["has already been taken"]}
      }

  `request_id` matches the `x-request-id` response header and the server
  logs, which makes support requests easy to trace.
  """

  import Plug.Conn

  alias Plug.Conn.Status

  @content_type "application/problem+json"

  # Members in the order RFC 9457 lists them, extensions last.
  @member_order [:type, :title, :status, :detail, :instance, :request_id]

  @doc "The media type of every error response."
  @spec content_type() :: String.t()
  def content_type, do: @content_type

  @doc """
  Sends a problem response with `status` and halts the connection.

  ## Options

    * `:detail` - a human readable explanation of this occurrence
    * `:extensions` - extra members merged into the body, such as `errors`
  """
  @spec send_problem(Plug.Conn.t(), Plug.Conn.status(), keyword()) :: Plug.Conn.t()
  # The body is JSON served as application/problem+json, never HTML.
  # sobelow_skip ["XSS.SendResp"]
  def send_problem(conn, status, opts \\ []) do
    code = Status.code(status)

    body =
      conn
      |> build(code, opts)
      |> Enum.sort_by(fn {key, _value} -> Enum.find_index(@member_order, &(&1 == key)) || 99 end)
      |> Jason.OrderedObject.new()

    conn
    |> put_resp_content_type(@content_type)
    |> send_resp(code, Jason.encode_to_iodata!(body))
    |> halt()
  end

  @doc """
  Builds the problem body without sending it.
  """
  @spec build(Plug.Conn.t() | nil, non_neg_integer(), keyword()) :: map()
  def build(conn, code, opts \\ []) do
    %{
      type: "about:blank",
      title: Status.reason_phrase(code),
      status: code,
      detail: Keyword.get(opts, :detail),
      instance: conn && conn.request_path,
      request_id: conn && request_id(conn)
    }
    |> Map.merge(Map.new(Keyword.get(opts, :extensions, %{})))
    |> Map.reject(fn {_key, value} -> is_nil(value) end)
  end

  @doc """
  Turns changeset errors into `%{field => [message]}`, interpolating values.

      iex> changeset = Ecto.Changeset.add_error(Ecto.Changeset.change({%{}, %{}}), :name, "should be at least %{count} character(s)", count: 2)
      iex> JwtElixirWeb.ProblemDetails.changeset_errors(changeset)
      %{name: ["should be at least 2 character(s)"]}
  """
  @spec changeset_errors(Ecto.Changeset.t()) :: %{atom() => [String.t()]}
  def changeset_errors(%Ecto.Changeset{} = changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _match, key ->
        opts
        |> Keyword.get(String.to_existing_atom(key), key)
        |> to_string()
      end)
    end)
  end

  defp request_id(conn) do
    case get_resp_header(conn, "x-request-id") do
      [request_id | _] -> request_id
      [] -> nil
    end
  end
end
