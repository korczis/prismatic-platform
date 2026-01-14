defmodule SparklineWeb.RemoteIP do
  @moduledoc """
  IP address extraction and parsing utilities for safe database storage.

  Handles extraction from various sources:
  - x-forwarded-for headers (proxy/CDN)
  - x-real-ip headers
  - conn.remote_ip (direct connection)

  Always returns IP tuples suitable for PostgreSQL inet columns.
  """

  import Plug.Conn, only: [get_req_header: 2]

  @doc """
  Extract client IP address from connection.

  Priority order:
  1. x-forwarded-for header (first IP if multiple)
  2. x-real-ip header
  3. conn.remote_ip

  Returns IP as tuple ({127, 0, 0, 1}) or nil if extraction fails.
  """
  @spec client_ip(Plug.Conn.t()) :: :inet.ip_address() | nil
  def client_ip(conn) do
    cond do
      ip = extract_forwarded_ip(conn) -> ip
      ip = extract_real_ip(conn) -> ip
      ip = conn.remote_ip -> ip
      true -> nil
    end
  end

  @doc """
  Parse IP string to tuple format.

  Examples:
      iex> parse_ip("127.0.0.1")
      {127, 0, 0, 1}

      iex> parse_ip("::1")
      {0, 0, 0, 0, 0, 0, 0, 1}

      iex> parse_ip("invalid")
      nil
  """
  @spec parse_ip(String.t() | nil) :: :inet.ip_address() | nil
  def parse_ip(nil), do: nil

  def parse_ip(ip_string) when is_binary(ip_string) do
    ip_string
    |> String.trim()
    |> String.to_charlist()
    |> :inet.parse_address()
    |> case do
      {:ok, ip_tuple} -> ip_tuple
      {:error, _} -> nil
    end
  end

  def parse_ip(_), do: nil

  # Private functions

  defp extract_forwarded_ip(conn) do
    case get_req_header(conn, "x-forwarded-for") do
      [forwarded | _] ->
        forwarded
        |> String.split(",")
        |> List.first()
        |> parse_ip()

      [] ->
        nil
    end
  end

  defp extract_real_ip(conn) do
    case get_req_header(conn, "x-real-ip") do
      [real_ip | _] -> parse_ip(real_ip)
      [] -> nil
    end
  end
end
