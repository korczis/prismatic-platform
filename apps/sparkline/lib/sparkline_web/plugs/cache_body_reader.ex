defmodule SparklineWeb.Plugs.CacheBodyReader do
  @moduledoc """
  Custom body reader for Plug.Parsers that caches the raw body.

  This module is used as a body_reader for Plug.Parsers to preserve
  the raw request body for webhook signature verification while still
  allowing the body to be parsed normally.
  """

  @doc """
  Reads the body and caches it in conn.private[:raw_body].

  This function is called by Plug.Parsers as a custom body reader.
  It reads the body and stores it in conn.private so it can be
  accessed later for webhook signature verification.
  """
  def read_body(conn, opts) do
    case Plug.Conn.read_body(conn, opts) do
      {:ok, body, conn} ->
        # Cache the raw body in conn.private
        conn = Plug.Conn.put_private(conn, :raw_body, body)
        {:ok, body, conn}

      {:more, body, conn} ->
        # For streaming/chunked bodies, we accumulate
        {:more, body, conn}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
