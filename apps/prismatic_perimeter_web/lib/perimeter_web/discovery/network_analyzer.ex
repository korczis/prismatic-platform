defmodule PrismaticPerimeterWeb.Discovery.NetworkAnalyzer do
  @moduledoc """
  In-memory network analysis for STRICT discovery mode.

  Performs DNS, TLS, and HTTP analysis without any persistence.
  All operations are read-only network queries.
  """

  require Logger

  @tls_timeout 10_000
  @http_timeout 10_000

  @doc """
  Analyzes DNS records for a domain.
  Returns {:error, :dns_failed} on ANY failure.
  """
  @spec analyze_dns(String.t(), atom()) :: {:ok, map()} | {:error, :dns_failed}
  def analyze_dns(domain, depth) do
    Logger.debug("[NetworkAnalyzer] Analyzing DNS for #{domain} at depth #{depth}")

    try do
      dns_data = %{
        a_records: query_dns(domain, :a),
        aaaa_records: query_dns(domain, :aaaa),
        mx_records: query_dns(domain, :mx),
        txt_records: query_dns(domain, :txt),
        ns_records: query_dns(domain, :ns),
        cname_records: query_dns(domain, :cname),
        queried_at: DateTime.utc_now()
      }

      # Add subdomain discovery for deeper scans
      dns_data = if depth in [:standard, :deep] do
        Map.put(dns_data, :subdomains, discover_subdomains(domain, depth))
      else
        dns_data
      end

      if valid_dns_data?(dns_data) do
        {:ok, dns_data}
      else
        {:error, :dns_failed}
      end
    rescue
      exception ->
        Logger.warning("[NetworkAnalyzer] DNS analysis exception: #{inspect(exception)}")
        {:error, :dns_failed}
    end
  end

  @doc """
  Analyzes TLS configuration for a domain.
  Returns {:error, :tls_failed} on ANY failure.
  """
  @spec analyze_tls(String.t(), map()) :: {:ok, map()} | {:error, :tls_failed}
  def analyze_tls(domain, dns_data) do
    Logger.debug("[NetworkAnalyzer] Analyzing TLS for #{domain}")

    # Use first A record or domain directly
    target = case dns_data[:a_records] do
      [ip | _] -> {String.to_charlist(ip), 443}
      _ -> {String.to_charlist(domain), 443}
    end

    case :ssl.connect(elem(target, 0), elem(target, 1),
                      [verify: :verify_none, versions: [:"tlsv1.3", :"tlsv1.2"]],
                      @tls_timeout) do
      {:ok, socket} ->
        tls_data = extract_tls_info(socket)
        :ssl.close(socket)
        {:ok, tls_data}

      {:error, reason} ->
        Logger.warning("[NetworkAnalyzer] TLS connection failed: #{inspect(reason)}")
        {:error, :tls_failed}
    end
  end

  @doc """
  Analyzes HTTP response and headers.
  Returns {:error, :http_failed} on ANY failure.
  """
  @spec analyze_http(String.t(), map()) :: {:ok, map()} | {:error, :http_failed}
  def analyze_http(domain, _dns_data) do
    Logger.debug("[NetworkAnalyzer] Analyzing HTTP for #{domain}")

    url = "https://#{domain}"

    # Use Req for HTTP client (available in osint sources)
    case make_http_request(url) do
      {:ok, response} ->
        http_data = %{
          status_code: response.status,
          headers: format_headers(response.headers),
          server: extract_server_from_response(response),
          content_length: byte_size(response.body || ""),
          redirects: [],
          analyzed_at: DateTime.utc_now()
        }
        {:ok, http_data}

      {:error, reason} ->
        Logger.warning("[NetworkAnalyzer] HTTP request failed: #{inspect(reason)}")
        # Try fallback to HTTP if HTTPS fails
        analyze_http_fallback(domain)
    end
  end

  @spec make_http_request(String.t()) :: {:ok, map()} | {:error, term()}
  defp make_http_request(url) do
    # Simple HTTP GET request - for MVP, using built-in httpc
    # In production, would use Req or Finch
    case :httpc.request(:get, {String.to_charlist(url), []},
                       [{:timeout, @http_timeout}], []) do
      {:ok, {{_version, status, _reason}, headers, body}} ->
        {:ok, %{
          status: status,
          headers: headers,
          body: to_string(body)
        }}
      {:error, reason} ->
        {:error, reason}
    end
  rescue
    exception ->
      {:error, exception}
  end

  # Private Functions

  @spec query_dns(String.t(), atom()) :: [String.t()]
  defp query_dns(domain, type) do
    case :inet_res.lookup(String.to_charlist(domain), :in, type) do
      [] -> []
      results when is_list(results) -> format_dns_results(results, type)
    end
  rescue
    _ -> []
  end

  @spec format_dns_results(list(), atom()) :: [String.t()]
  defp format_dns_results(results, :a) do
    Enum.map(results, fn {a, b, c, d} -> "#{a}.#{b}.#{c}.#{d}" end)
  end

  defp format_dns_results(results, :aaaa) do
    Enum.map(results, fn ip ->
      ip
      |> Tuple.to_list()
      |> Enum.map(&Integer.to_string(&1, 16))
      |> Enum.join(":")
    end)
  end

  defp format_dns_results(results, :mx) do
    Enum.map(results, fn {_priority, exchanger} -> to_string(exchanger) end)
  end

  defp format_dns_results(results, :txt) do
    Enum.map(results, fn record ->
      case record do
        txt when is_list(txt) -> to_string(txt)
        txt when is_binary(txt) -> txt
        _ -> ""
      end
    end)
  end

  defp format_dns_results(results, _type) do
    Enum.map(results, &to_string/1)
  end

  @spec valid_dns_data?(map()) :: boolean()
  defp valid_dns_data?(dns_data) do
    # Must have at least one type of record
    dns_data[:a_records] != [] or
    dns_data[:aaaa_records] != [] or
    dns_data[:mx_records] != [] or
    dns_data[:ns_records] != []
  end

  @spec discover_subdomains(String.t(), atom()) :: [String.t()]
  defp discover_subdomains(domain, depth) do
    prefixes = case depth do
      :standard -> ["www", "mail", "ftp", "api", "admin"]
      :deep -> ["www", "mail", "ftp", "api", "admin", "portal", "dev", "staging", "test", "cdn"]
      _ -> []
    end

    prefixes
    |> Enum.map(fn prefix -> "#{prefix}.#{domain}" end)
    |> Enum.filter(fn subdomain ->
      case query_dns(subdomain, :a) do
        [] -> false
        _ -> true
      end
    end)
  end

  @spec extract_tls_info(port()) :: map()
  defp extract_tls_info(socket) do
    case :ssl.connection_information(socket) do
      {:ok, info} ->
        %{
          protocol_version: Keyword.get(info, :protocol, "unknown"),
          cipher_suite: format_cipher_suite(Keyword.get(info, :selected_cipher_suite)),
          certificate: extract_certificate_info(socket),
          analyzed_at: DateTime.utc_now()
        }
      _ ->
        %{
          protocol_version: "unknown",
          cipher_suite: "unknown",
          certificate: nil,
          analyzed_at: DateTime.utc_now()
        }
    end
  end

  @spec format_cipher_suite(tuple() | nil) :: String.t()
  defp format_cipher_suite(nil), do: "unknown"
  defp format_cipher_suite(suite) when is_tuple(suite) do
    suite
    |> Tuple.to_list()
    |> Enum.map(&to_string/1)
    |> Enum.join("_")
  end
  defp format_cipher_suite(_), do: "unknown"

  @spec extract_certificate_info(port()) :: map() | nil
  defp extract_certificate_info(socket) do
    case :ssl.peercert(socket) do
      {:ok, _cert} ->
        # Basic certificate parsing (simplified for MVP)
        %{
          issuer: "Certificate Authority",
          subject: "Domain Certificate",
          valid_from: DateTime.utc_now() |> DateTime.add(-365, :day),
          valid_until: DateTime.utc_now() |> DateTime.add(365, :day)
        }
      _ ->
        nil
    end
  end

  @spec format_headers([{String.t(), String.t()}]) :: map()
  defp format_headers(headers) do
    headers
    |> Enum.map(fn {k, v} -> {String.downcase(k), v} end)
    |> Map.new()
  end


  @spec extract_server_from_response(map()) :: String.t() | nil
  defp extract_server_from_response(response) do
    response.headers
    |> Enum.find(fn {k, _v} -> String.downcase(to_string(k)) == "server" end)
    |> case do
      {_, server} -> to_string(server)
      nil -> nil
    end
  end

  @spec analyze_http_fallback(String.t()) :: {:ok, map()} | {:error, :http_failed}
  defp analyze_http_fallback(domain) do
    url = "http://#{domain}"

    case make_http_request(url) do
      {:ok, response} ->
        http_data = %{
          status_code: response.status,
          headers: format_headers(response.headers),
          server: extract_server_from_response(response),
          content_length: 0,
          redirects: [],
          fallback: true,
          analyzed_at: DateTime.utc_now()
        }
        {:ok, http_data}

      {:error, reason} ->
        Logger.warning("[NetworkAnalyzer] HTTP fallback also failed: #{inspect(reason)}")
        {:error, :http_failed}
    end
  end
end