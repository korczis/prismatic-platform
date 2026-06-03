defmodule PrismaticFlatzone.Client.HttpDefault do
  @moduledoc """
  Produkční HTTP klient pro Flat Zone GraphQL endpoint.

  Používá `Req` s Bearer JWT headerem. Token se čte z aplikační konfigurace
  (`:api_token`) — NIKDY hardcoded (SEAL pillar).

  Endpoint default: `https://api.flatzone.cz/graphql/`. Přepsatelné přes
  `Application.get_env(:prismatic_flatzone, :base_url)` + `:graphql_path`.

  Wrapnuté v `PrismaticFlatzone.Telemetry.span/3` — všechny volání
  emitují `[:prismatic_flatzone, :graphql, :start | :stop | :error]`.
  """

  @behaviour PrismaticFlatzone.Client.HttpBehaviour

  alias PrismaticFlatzone.Telemetry

  @impl true
  @spec post_graphql(String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def post_graphql(query, variables \\ %{}, opts \\ []) do
    url = build_url(opts)
    token = resolve_token(opts)
    timeout = opts[:timeout_ms] || Application.get_env(:prismatic_flatzone, :timeout_ms, 15_000)

    metadata = %{operation: extract_operation_name(query), has_token: not is_nil(token)}

    Telemetry.span([:prismatic_flatzone, :graphql], metadata, fn ->
      do_post(url, query, variables, token, timeout)
    end)
  end

  defp do_post(url, query, variables, token, timeout) do
    headers = build_headers(token)
    body = %{query: query, variables: variables}

    case Req.post(url, json: body, headers: headers, receive_timeout: timeout, retry: false) do
      {:ok, %Req.Response{status: 200, body: %{"errors" => errors}}} when is_list(errors) ->
        {:error, {:graphql_errors, errors}}

      {:ok, %Req.Response{status: 200, body: %{"data" => data}}} ->
        {:ok, data}

      {:ok, %Req.Response{status: 200, body: body}} ->
        {:error, {:unexpected_response, body}}

      {:ok, %Req.Response{status: 401}} ->
        {:error, :unauthorized}

      {:ok, %Req.Response{status: 403}} ->
        {:error, :forbidden}

      {:ok, %Req.Response{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, %Req.TransportError{reason: reason}} ->
        {:error, {:connection_error, reason}}

      {:error, %Finch.TransportError{reason: reason}} ->
        {:error, {:connection_error, reason}}

      {:error, reason} ->
        {:error, {:request_failed, reason}}
    end
  end

  defp build_url(opts) do
    base =
      opts[:base_url] ||
        Application.get_env(:prismatic_flatzone, :base_url, "https://api.flatzone.cz")

    path =
      opts[:graphql_path] || Application.get_env(:prismatic_flatzone, :graphql_path, "/graphql/")

    base <> path
  end

  defp resolve_token(opts) do
    cond do
      not is_nil(opts[:token]) ->
        opts[:token]

      Process.whereis(PrismaticFlatzone.AuthManager) ->
        case PrismaticFlatzone.AuthManager.current_token() do
          {:ok, token} -> token
          {:error, _} -> Application.get_env(:prismatic_flatzone, :api_token)
        end

      true ->
        Application.get_env(:prismatic_flatzone, :api_token)
    end
  end

  defp build_headers(nil), do: [{"content-type", "application/json"}]

  defp build_headers(token) when is_binary(token) do
    [
      {"content-type", "application/json"},
      {"authorization", "Bearer " <> token}
    ]
  end

  defp extract_operation_name(query) do
    case Regex.run(~r/(?:query|mutation)\s+(\w+)/, query) do
      [_, name] -> name
      _ -> "anonymous"
    end
  end
end
