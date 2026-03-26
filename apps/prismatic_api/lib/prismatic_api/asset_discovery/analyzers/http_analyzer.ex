defmodule PrismaticApi.AssetDiscovery.Analyzers.HttpAnalyzer do
  @moduledoc """
  Real HTTP header analysis using the Req library.

  Performs synchronous HTTP/HTTPS requests to inspect response headers.
  """

  require Logger

  @doc """
  Performs HTTP header analysis for a domain.

  Returns a map containing HTTP response information:
  - status_code: HTTP response status code
  - headers: Relevant security and server headers
  - redirects: Redirect chain if any
  """
  @spec analyze(String.t()) :: {:ok, map()} | {:error, term()}
  def analyze(domain) when is_binary(domain) do
    url = build_url(domain)

    with {:ok, response} <- perform_request(url),
         {:ok, analysis} <- analyze_response(response) do
      {:ok, analysis}
    else
      {:error, reason} = error ->
        Logger.error("HTTP analysis failed for #{domain}: #{inspect(reason)}")
        error
    end
  end

  defp build_url(domain) do
    # Ensure we have a proper URL with scheme
    cond do
      String.starts_with?(domain, "http://") or String.starts_with?(domain, "https://") ->
        domain

      true ->
        "https://#{domain}"
    end
  end

  defp perform_request(url) do
    options = [
      max_redirects: 5,
      pool_timeout: 5000,
      receive_timeout: 5000,
      retry: false
    ]

    case Req.get(url, options) do
      {:ok, %Req.Response{} = response} ->
        {:ok, response}

      {:error, %Req.TransportError{reason: reason}} ->
        # Try with HTTP if HTTPS fails
        if String.starts_with?(url, "https://") do
          http_url = String.replace_prefix(url, "https://", "http://")
          perform_request(http_url)
        else
          {:error, {:transport_error, reason}}
        end

      {:error, reason} ->
        {:error, {:request_failed, reason}}
    end
  rescue
    e in [RuntimeError, ErlangError, ArgumentError] ->
      {:error, {:http_exception, e}}
  end

  defp analyze_response(%Req.Response{status: status, headers: headers} = response) do
    # Convert headers to list format if it's a map
    headers_list =
      case headers do
        list when is_list(list) -> list
        map when is_map(map) -> Map.to_list(map)
        _ -> []
      end

    # Extract relevant headers
    relevant_headers = extract_relevant_headers(headers_list)

    # Check for redirects
    redirects = extract_redirect_chain(response)

    # Get server technology hints
    server_info = extract_server_info(headers_list)

    {:ok,
     %{
       status_code: status,
       headers: relevant_headers,
       server: server_info,
       redirects: redirects,
       discovered_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  defp extract_relevant_headers(headers) when is_list(headers) do
    # Headers we're interested in for security analysis
    relevant_keys = [
      "server",
      "x-powered-by",
      "x-frame-options",
      "x-content-type-options",
      "x-xss-protection",
      "content-security-policy",
      "strict-transport-security",
      "referrer-policy",
      "permissions-policy",
      "cache-control",
      "set-cookie"
    ]

    headers
    |> Enum.filter(fn {key, _} ->
      String.downcase(key) in relevant_keys
    end)
    |> Enum.map(fn {key, value} ->
      # Handle list values (multiple headers with same name)
      normalized_value =
        case value do
          [single] -> single
          list when is_list(list) -> Enum.join(list, ", ")
          val -> val
        end

      {String.downcase(key), normalized_value}
    end)
    |> Enum.into(%{})
  end

  defp extract_relevant_headers(_headers), do: %{}

  defp extract_redirect_chain(response) do
    # Req stores the redirect chain in private field
    case Map.get(response, :private) do
      %{req_redirect: chain} when is_list(chain) ->
        Enum.map(chain, fn resp ->
          %{
            status: resp.status,
            location: get_header(resp.headers, "location")
          }
        end)

      _ ->
        []
    end
  end

  defp extract_server_info(headers) when is_list(headers) do
    server = get_header(headers, "server")
    powered_by = get_header(headers, "x-powered-by")

    info = %{}

    info =
      if server do
        Map.put(info, :server, server)
      else
        info
      end

    info =
      if powered_by do
        Map.put(info, :powered_by, powered_by)
      else
        info
      end

    if info == %{}, do: nil, else: info
  end

  defp extract_server_info(_headers), do: nil

  defp get_header(headers, name) when is_list(headers) do
    name_lower = String.downcase(name)

    case List.keyfind(headers, name_lower, 0) do
      {_, value} when is_binary(value) ->
        value

      {_, [value | _]} when is_binary(value) ->
        value

      _ ->
        nil
    end
  end

  defp get_header(_headers, _name), do: nil
end
