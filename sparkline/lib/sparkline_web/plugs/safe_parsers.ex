defmodule SparklineWeb.Plugs.SafeParsers do
  @moduledoc """
  A wrapper around Plug.Parsers that gracefully handles parse errors
  by returning JSON error responses instead of crashing.
  """

  @behaviour Plug
  import Plug.Conn

  @impl Plug
  def init(opts) do
    # Initialize Plug.Parsers with the given options
    Plug.Parsers.init(opts)
  end

  @impl Plug
  def call(conn, opts) do
    try do
      # Call the actual Plug.Parsers
      Plug.Parsers.call(conn, opts)
    catch
      :error, %Plug.Parsers.ParseError{} ->
        # Handle parse errors by returning a JSON error response
        conn
        |> put_resp_content_type("application/json")
        |> send_resp(
          400,
          Jason.encode!(%{
            error: %{
              code: "invalid_json",
              message: "Malformed JSON request body"
            }
          })
        )
        |> halt()
    end
  end
end
