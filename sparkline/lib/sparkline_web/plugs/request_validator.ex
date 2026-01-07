defmodule SparklineWeb.Plugs.RequestValidator do
  @moduledoc """
  Input validation and sanitization plug.
  """
  import Plug.Conn
  alias SparklineWeb.JsonUtils

  # 10MB
  @max_body_size 10_485_760
  @allowed_content_types ["application/json", "application/x-www-form-urlencoded"]

  def init(opts), do: opts

  def call(conn, opts) do
    with :ok <- validate_content_type(conn, opts),
         :ok <- validate_body_size(conn, opts),
         conn <- sanitize_params(conn) do
      conn
    else
      {:error, reason} ->
        conn
        |> put_status(400)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "bad_request",
            message: reason
          }
        })
        |> halt()
    end
  end

  defp validate_content_type(conn, _opts) do
    # Skip Content-Type validation for methods that typically don't have request bodies
    # This is REST-compliant: GET, HEAD, DELETE, OPTIONS usually don't have bodies
    if conn.method in ["GET", "HEAD", "DELETE", "OPTIONS"] do
      :ok
    else
      content_type =
        get_req_header(conn, "content-type")
        |> List.first()
        |> to_string()
        |> String.split(";")
        |> List.first()

      if content_type in @allowed_content_types do
        :ok
      else
        {:error, "Unsupported content type"}
      end
    end
  end

  defp validate_body_size(conn, opts) do
    max_size = opts[:max_body_size] || @max_body_size

    case read_body(conn, length: max_size) do
      {:ok, _body, _conn} -> :ok
      {:more, _partial_body, _conn} -> {:error, "Request body too large"}
      {:error, _reason} -> {:error, "Failed to read request body"}
    end
  end

  defp sanitize_params(conn) do
    # Only sanitize params if they've been fetched/parsed
    case conn.params do
      %Plug.Conn.Unfetched{} ->
        # Params haven't been fetched yet, nothing to sanitize
        conn

      params when is_map(params) ->
        sanitized_params = sanitize_map(params)
        %{conn | params: sanitized_params}

      _ ->
        conn
    end
  end

  defp sanitize_map(map) when is_map(map) do
    Map.new(map, fn {k, v} -> {k, sanitize_value(v)} end)
  end

  defp sanitize_value(value) when is_binary(value) do
    value
    |> String.trim()
    # Strip all HTML tags - simple approach that just removes tag markers
    |> String.replace(~r/<[^>]*>/, "")
    # Limit string length
    |> String.slice(0, 10_000)
  end

  defp sanitize_value(value) when is_list(value) do
    Enum.map(value, &sanitize_value/1)
  end

  defp sanitize_value(value) when is_map(value) do
    sanitize_map(value)
  end

  defp sanitize_value(value), do: value
end
