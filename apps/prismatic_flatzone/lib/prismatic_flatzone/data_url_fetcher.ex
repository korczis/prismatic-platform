defmodule PrismaticFlatzone.DataUrlFetcher do
  @moduledoc """
  Stáhne raw obsah ze signed URL vrácené z `report.lastRun.results[].dataUrl`.

  Signed URL je self-authenticating (vlastní podpis v query stringu) — proto
  NEPŘIDÁVÁME `Authorization` header. Token by mohl signed URL invalidovat.

  Content-type detekce: respektujeme `Content-Type` response header. Pokud
  obsahuje `json`, parsujeme přes `Jason.decode/1`. Pokud `csv`, vrátíme raw
  text + naparsovaný `[map()]` přes základní CSV parser. Jinak vrátíme raw
  binary v `:body`.

  Důležité: `dataUrl` se NIKDY necachuje — má krátký TTL (typicky 15-60 min).
  Cachujeme pouze parsovaný obsah (přes `PrismaticFlatzone.Cache`).
  """

  alias PrismaticFlatzone.Telemetry

  @type fetch_result ::
          {:ok, %{format: :json | :csv | :binary, data: term(), bytes: non_neg_integer()}}
          | {:error, term()}

  @doc "Stáhne a parsuje obsah signed URL."
  @spec fetch(String.t(), keyword()) :: fetch_result()
  def fetch(url, opts \\ []) when is_binary(url) do
    timeout = opts[:timeout_ms] || Application.get_env(:prismatic_flatzone, :timeout_ms, 15_000)
    metadata = %{url_host: extract_host(url)}

    Telemetry.span([:prismatic_flatzone, :data_url], metadata, fn ->
      do_fetch(url, timeout)
    end)
  end

  defp do_fetch(url, timeout) do
    case Req.get(url, receive_timeout: timeout, retry: false, decode_body: false) do
      {:ok, %Req.Response{status: 200, body: body, headers: headers}} ->
        parse_body(body, content_type(headers))

      {:ok, %Req.Response{status: 403}} ->
        {:error, :signed_url_expired}

      {:ok, %Req.Response{status: status, body: body}} ->
        {:error, {:http_error, status, truncate(body)}}

      {:error, %Req.TransportError{reason: reason}} ->
        {:error, {:connection_error, reason}}

      {:error, %Finch.TransportError{reason: reason}} ->
        {:error, {:connection_error, reason}}

      {:error, reason} ->
        {:error, {:request_failed, reason}}
    end
  end

  defp parse_body(body, content_type) when is_binary(body) do
    cond do
      String.contains?(content_type, "json") ->
        case Jason.decode(body) do
          {:ok, data} -> {:ok, %{format: :json, data: data, bytes: byte_size(body)}}
          {:error, reason} -> {:error, {:invalid_json, reason}}
        end

      String.contains?(content_type, "csv") ->
        case parse_csv(body) do
          {:ok, rows} -> {:ok, %{format: :csv, data: rows, bytes: byte_size(body)}}
          {:error, reason} -> {:error, {:invalid_csv, reason}}
        end

      true ->
        {:ok, %{format: :binary, data: body, bytes: byte_size(body)}}
    end
  end

  defp parse_body(body, _content_type) do
    {:error, {:unexpected_body_type, body}}
  end

  defp parse_csv(body) do
    case String.split(body, ~r/\r?\n/, trim: true) do
      [header | rows] ->
        keys = split_csv_row(header)

        parsed =
          Enum.map(rows, fn row ->
            values = split_csv_row(row)
            keys |> Enum.zip(values) |> Map.new()
          end)

        {:ok, parsed}

      [] ->
        {:ok, []}
    end
  rescue
    e in [ArgumentError, FunctionClauseError, Protocol.UndefinedError] ->
      {:error, Exception.message(e)}
  end

  defp split_csv_row(row) do
    row
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&String.trim(&1, "\""))
  end

  defp content_type(headers) when is_map(headers) do
    headers
    |> Map.get("content-type", Map.get(headers, "Content-Type", ""))
    |> normalize_value()
    |> String.downcase()
  end

  defp content_type(headers) when is_list(headers) do
    headers
    |> Enum.find_value("", fn
      {"content-type", value} -> normalize_value(value)
      {"Content-Type", value} -> normalize_value(value)
      _ -> nil
    end)
    |> String.downcase()
  end

  defp content_type(_), do: ""

  defp normalize_value(value) when is_binary(value), do: value
  defp normalize_value([head | _]) when is_binary(head), do: head
  defp normalize_value(_), do: ""

  defp extract_host(url) do
    case URI.parse(url) do
      %URI{host: host} when is_binary(host) -> host
      _ -> "unknown"
    end
  end

  defp truncate(body) when is_binary(body), do: String.slice(body, 0, 200)
  defp truncate(other), do: inspect(other, limit: 5)
end
