defmodule SparklineWeb.Plugs.CaptureRawBody do
  @moduledoc """
  Plug to capture raw request body for webhook signature verification.

  This plug reads the raw body and stores it in conn.assigns[:raw_body]
  before the body is parsed. This is necessary for webhook signature
  verification which requires the exact raw bytes.
  """

  import Plug.Conn

  def init(options), do: options

  def call(conn, _opts) do
    # Check if body was already read by Plug.Parsers
    # Plug.Parsers stores the raw body in conn.private[:raw_body] when body_reader option is set
    raw_body = conn.private[:raw_body]

    if raw_body do
      # Body was already read by Plug.Parsers, just store it
      conn |> assign(:raw_body, raw_body)
    else
      # Try to read body ourselves (this is the fallback)
      case read_body(conn) do
        {:ok, body, conn} ->
          # Store raw body for signature verification
          conn
          |> assign(:raw_body, body)
          # Put the body back for normal parsing
          |> put_private(:raw_body, body)
          |> Plug.Conn.put_private(:plug_parser_raw_body, body)

        {:more, _partial_body, _conn} ->
          # Body is too large or streaming, skip capture
          conn

        {:error, _reason} ->
          # Error reading body, let normal processing handle it
          conn
      end
    end
  end
end
