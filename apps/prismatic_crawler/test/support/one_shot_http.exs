defmodule PrismaticCrawler.OneShotHttp do
  @moduledoc """
  A one-shot HTTP/1.1 server on 127.0.0.1 for offline Finch tests (#2095).

  `serve_once/2` accepts one connection, sends `{:request, head}` to the calling
  test process and answers 200 with the given headers and body.
  `advertised_encoding/1` reads the Accept-Encoding value from that head.
  """

  import ExUnit.Assertions

  @doc "Starts the server and returns its port."
  @spec serve_once([{String.t(), String.t()}], binary()) :: :inet.port_number()
  def serve_once(headers, body) do
    test = self()

    spawn_link(fn ->
      {:ok, listen} = :gen_tcp.listen(0, [:binary, active: false, ip: {127, 0, 0, 1}])
      {:ok, port} = :inet.port(listen)
      send(test, {:port, port})
      {:ok, socket} = :gen_tcp.accept(listen, 10_000)
      send(test, {:request, read_head(socket, "")})

      head =
        Enum.map_join(
          [{"content-type", "text/html; charset=utf-8"} | headers] ++
            [{"content-length", Integer.to_string(byte_size(body))}, {"connection", "close"}],
          fn {name, value} -> "#{name}: #{value}\r\n" end
        )

      # The client may have given up already; the test asserts on what it returned.
      _ = :gen_tcp.send(socket, ["HTTP/1.1 200 OK\r\n", head, "\r\n", body])
      :gen_tcp.close(socket)
      :gen_tcp.close(listen)
    end)

    assert_receive {:port, port}, 1_000
    port
  end

  @doc "The Accept-Encoding value of a raw request head, or nil."
  @spec advertised_encoding(String.t()) :: String.t() | nil
  def advertised_encoding(request) do
    request
    |> String.split("\r\n")
    |> Enum.find_value(fn line ->
      case String.split(line, ":", parts: 2) do
        [name, value] -> if String.downcase(name) == "accept-encoding", do: String.trim(value)
        _ -> nil
      end
    end)
  end

  defp read_head(socket, acc) do
    if String.contains?(acc, "\r\n\r\n") do
      acc
    else
      case :gen_tcp.recv(socket, 0, 5_000) do
        {:ok, data} -> read_head(socket, acc <> data)
        {:error, _reason} = error -> error
      end
    end
  end
end
