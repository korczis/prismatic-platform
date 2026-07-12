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
  @spec analyze_dns(String.t(), keyword()) :: {:ok, map()} | {:error, :dns_failed}
  def analyze_dns(domain, opts) do
    depth = Keyword.get(opts, :depth, :standard)
    request_id = Keyword.get(opts, :request_id)

    Logger.debug("[NetworkAnalyzer] Analyzing DNS for #{domain} at depth #{depth}",
      request_id: request_id
    )

    # PHASE 1: Real DNS queries using :inet_res
    try do
      dns_data = %{
        a_records: perform_dns_query(domain, :a),
        aaaa_records: perform_dns_query(domain, :aaaa),
        mx_records: perform_dns_query(domain, :mx),
        txt_records: perform_dns_query(domain, :txt),
        ns_records: perform_dns_query(domain, :ns),
        cname_records: perform_dns_query(domain, :cname),
        queried_at: DateTime.utc_now()
      }

      # Add subdomain discovery for deeper scans
      dns_data =
        if depth in [:standard, :deep] do
          subdomains = discover_real_subdomains(domain, depth)
          Map.put(dns_data, :subdomains, subdomains)
        else
          dns_data
        end

      if valid_dns_data?(dns_data) do
        Logger.info("[NetworkAnalyzer] ✅ DNS analysis complete for #{domain}: #{inspect(dns_data.a_records)}")
        {:ok, dns_data}
      else
        Logger.warning("[NetworkAnalyzer] ❌ DNS analysis failed for #{domain} - no records found")
        {:error, :dns_failed}
      end

      # ZERO:BARE_RESCUE_OK - documented "ANY failure" boundary; inner calls
      # already rescue their own known exceptions, this guards the unforeseen.
    rescue
      exception ->
        Logger.error("[NetworkAnalyzer] ❌ DNS exception for #{domain}: #{inspect(exception)}")
        {:error, :dns_failed}
    end
  end

  @spec perform_dns_query(String.t(), atom()) :: [String.t()]
  defp perform_dns_query(domain, type) do
    case :inet_res.lookup(String.to_charlist(domain), :in, type) do
      [] ->
        []

      results when is_list(results) ->
        formatted = format_dns_results(results, type)
        Logger.debug("[NetworkAnalyzer] DNS #{type} query for #{domain}: #{inspect(formatted)}")
        formatted
    end
  rescue
    exception in [ArgumentError, FunctionClauseError, UnicodeConversionError, MatchError] ->
      Logger.debug("[NetworkAnalyzer] DNS #{type} query failed for #{domain}: #{inspect(exception)}")
      []
  end

  @doc """
  Analyzes TLS configuration for a domain.
  Returns {:error, :tls_failed} on ANY failure.
  """
  @spec analyze_tls(String.t(), map(), keyword()) :: {:ok, map()} | {:error, :tls_failed}
  def analyze_tls(domain, _dns_data, opts \\ []) do
    request_id = Keyword.get(opts, :request_id)

    Logger.debug("[NetworkAnalyzer] Analyzing TLS for #{domain}",
      request_id: request_id
    )

    # PHASE 3: Real TLS handshake
    case perform_tls_handshake(domain) do
      {:ok, tls_data} ->
        Logger.info("[NetworkAnalyzer] ✅ TLS analysis complete for #{domain}")
        {:ok, tls_data}

      {:error, reason} ->
        Logger.warning("[NetworkAnalyzer] ❌ TLS analysis failed for #{domain}: #{inspect(reason)}")
        {:error, :tls_failed}
    end
  end

  @doc """
  Analyzes HTTP response and headers.
  Returns {:error, :http_failed} on ANY failure.
  """
  @spec analyze_http(String.t(), map(), keyword()) :: {:ok, map()} | {:error, :http_failed}
  def analyze_http(domain, _dns_data, opts \\ []) do
    request_id = Keyword.get(opts, :request_id)

    Logger.debug("[NetworkAnalyzer] Analyzing HTTP for #{domain}",
      request_id: request_id
    )

    # PHASE 1: Real HTTP request using :httpc
    url = "https://#{domain}"

    # First try HTTPS
    case perform_http_request(url) do
      {:ok, response} ->
        http_data = %{
          status_code: response.status,
          headers: format_http_headers(response.headers),
          server: extract_server_header(response.headers),
          content_length: extract_content_length(response.headers),
          redirects: [],
          analyzed_at: DateTime.utc_now()
        }

        Logger.info("[NetworkAnalyzer] ✅ HTTP analysis complete for #{domain}: status #{response.status}")
        {:ok, http_data}

      {:error, _reason} ->
        # Fallback to HTTP if HTTPS fails
        case perform_http_request("http://#{domain}") do
          {:ok, response} ->
            http_data = %{
              status_code: response.status,
              headers: format_http_headers(response.headers),
              server: extract_server_header(response.headers),
              content_length: extract_content_length(response.headers),
              redirects: [],
              analyzed_at: DateTime.utc_now()
            }

            Logger.info(
              "[NetworkAnalyzer] ✅ HTTP analysis complete for #{domain} (HTTP fallback): status #{response.status}"
            )

            {:ok, http_data}

          {:error, reason} ->
            Logger.warning("[NetworkAnalyzer] ❌ HTTP analysis failed for #{domain}: #{inspect(reason)}")
            {:error, :http_failed}
        end
    end
  end

  @spec perform_http_request(String.t()) :: {:ok, map()} | {:error, term()}
  defp perform_http_request(url) do
    # Ensure :inets is started
    :inets.start()

    case :httpc.request(:get, {String.to_charlist(url), []}, [{:timeout, @http_timeout}, {:autoredirect, false}], [
           {:body_format, :binary}
         ]) do
      {:ok, {{_version, status, _reason}, headers, _body}} ->
        {:ok,
         %{
           status: status,
           headers: headers
         }}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    exception in [ArgumentError, FunctionClauseError, UnicodeConversionError] ->
      {:error, exception}
  end

  @spec perform_tls_handshake(String.t()) :: {:ok, map()} | {:error, term()}
  defp perform_tls_handshake(domain) do
    # Start :ssl application if not started
    :ssl.start()

    host = String.to_charlist(domain)
    port = 443

    # TLS connection options
    opts = [
      # For MVP - in production should verify certs
      {:verify, :verify_none},
      {:active, false},
      {:packet, 0},
      {:timeout, @tls_timeout}
    ]

    case :ssl.connect(host, port, opts) do
      {:ok, socket} ->
        tls_data = extract_tls_info(socket)
        :ssl.close(socket)
        {:ok, tls_data}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    exception in [ArgumentError, FunctionClauseError, UnicodeConversionError] ->
      {:error, exception}
  end

  @spec format_http_headers([{charlist(), charlist()}]) :: map()
  defp format_http_headers(headers) do
    headers
    |> Map.new(fn {key, value} ->
      {to_string(key) |> String.downcase(), to_string(value)}
    end)
  end

  @spec extract_server_header([{charlist(), charlist()}]) :: String.t() | nil
  defp extract_server_header(headers) do
    case List.keyfind(headers, ~c"server", 0) do
      {_, server} -> to_string(server)
      nil -> nil
    end
  end

  @spec extract_content_length([{charlist(), charlist()}]) :: integer() | nil
  defp extract_content_length(headers) do
    case List.keyfind(headers, ~c"content-length", 0) do
      {_, length} ->
        length |> to_string() |> String.to_integer()

      nil ->
        nil
    end
  end

  # Private Functions

  @spec format_dns_results(list(), atom()) :: [String.t()]
  defp format_dns_results(results, :a) do
    Enum.map(results, fn {a, b, c, d} -> "#{a}.#{b}.#{c}.#{d}" end)
  end

  defp format_dns_results(results, :aaaa) do
    Enum.map(results, fn ip ->
      ip
      |> Tuple.to_list()
      |> Enum.map_join(":", &Integer.to_string(&1, 16))
    end)
  end

  defp format_dns_results(results, :mx) do
    Enum.map(results, fn
      {_priority, exchanger} -> List.to_string(exchanger)
      exchanger -> List.to_string(exchanger)
    end)
  end

  defp format_dns_results(results, :ns) do
    Enum.map(results, fn ns -> List.to_string(ns) end)
  end

  defp format_dns_results(results, :txt) do
    Enum.map(results, fn record ->
      case record do
        [txt] when is_list(txt) -> List.to_string(txt)
        txt when is_list(txt) -> List.to_string(txt)
        txt when is_binary(txt) -> txt
        _ -> ""
      end
    end)
  end

  defp format_dns_results(results, :cname) do
    Enum.map(results, fn cname -> List.to_string(cname) end)
  end

  defp format_dns_results(results, _type) do
    Enum.map(results, &inspect/1)
  end

  @spec valid_dns_data?(map()) :: boolean()
  defp valid_dns_data?(dns_data) do
    # Must have at least one type of record
    Map.get(dns_data, :a_records) != [] or
      Map.get(dns_data, :aaaa_records) != [] or
      Map.get(dns_data, :mx_records) != [] or
      Map.get(dns_data, :ns_records) != []
  end

  @spec discover_real_subdomains(String.t(), atom()) :: [String.t()]
  defp discover_real_subdomains(domain, depth) do
    prefixes =
      case depth do
        :standard -> ["www", "mail", "api"]
        :deep -> ["www", "mail", "ftp", "api", "admin", "portal", "dev", "staging", "test", "cdn"]
      end

    prefixes
    |> Enum.map(fn prefix -> "#{prefix}.#{domain}" end)
    |> Enum.filter(fn subdomain ->
      # Check if subdomain resolves
      case perform_dns_query(subdomain, :a) do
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
          protocol_version: format_tls_version(Keyword.get(info, :protocol)),
          cipher_suite: format_cipher_suite(Keyword.get(info, :selected_cipher_suite)),
          certificate: extract_certificate_info(socket),
          analyzed_at: DateTime.utc_now(),
          # P0-2 FIX: SECURITY - Explicit unverified semantics for verify_none
          verified: false,
          verify_mode: "none",
          hostname_verified: false,
          trust_status: "unverified",
          security_warning: "Certificate verification disabled - connection not authenticated"
        }

      {:error, reason} ->
        Logger.debug("[NetworkAnalyzer] Failed to get TLS connection info: #{inspect(reason)}")

        %{
          protocol_version: "unknown",
          cipher_suite: "unknown",
          certificate: nil,
          analyzed_at: DateTime.utc_now(),
          # P0-2 FIX: SECURITY - Explicit unverified semantics for verify_none
          verified: false,
          verify_mode: "none",
          hostname_verified: false,
          trust_status: "unverified",
          security_warning: "Certificate verification disabled - connection not authenticated"
        }
    end
  end

  # Pure function for testing TLS unverified semantics (P0-2 regression testing)
  @spec build_unverified_tls_result(map(), map() | nil) :: map()
  def build_unverified_tls_result(ssl_info, certificate \\ nil) do
    %{
      protocol_version: format_tls_version(Keyword.get(ssl_info, :protocol)),
      cipher_suite: format_cipher_suite(Keyword.get(ssl_info, :selected_cipher_suite)),
      certificate: certificate,
      analyzed_at: DateTime.utc_now(),
      # P0-2 FIX: SECURITY - Explicit unverified semantics for verify_none
      verified: false,
      verify_mode: "none",
      hostname_verified: false,
      trust_status: "unverified",
      security_warning: "Certificate verification disabled - connection not authenticated"
    }
  end

  @spec format_tls_version(atom() | nil) :: String.t()
  defp format_tls_version(nil), do: "unknown"
  defp format_tls_version(:tlsv1), do: "TLSv1.0"
  defp format_tls_version(:"tlsv1.1"), do: "TLSv1.1"
  defp format_tls_version(:"tlsv1.2"), do: "TLSv1.2"
  defp format_tls_version(:"tlsv1.3"), do: "TLSv1.3"
  defp format_tls_version(:sslv3), do: "SSLv3"
  defp format_tls_version(version) when is_atom(version), do: to_string(version)
  defp format_tls_version(_), do: "unknown"

  @spec format_cipher_suite(tuple() | nil) :: String.t()
  defp format_cipher_suite(nil), do: "unknown"

  defp format_cipher_suite(suite) when is_tuple(suite) do
    suite
    |> Tuple.to_list()
    |> Enum.map_join("_", &to_string/1)
  end

  defp format_cipher_suite(_), do: "unknown"

  @spec extract_certificate_info(port()) :: map() | nil
  defp extract_certificate_info(socket) do
    case :ssl.peercert(socket) do
      {:ok, cert_der} ->
        # Parse DER certificate to extract basic information
        case :public_key.pkix_decode_cert(cert_der, :otp) do
          {:OTPCertificate, _tbs_cert, _sign_algo, _signature} = cert ->
            parse_certificate_fields(cert)

          _ ->
            # Fallback for parsing errors - still provide structure
            %{
              issuer: "Unknown Certificate Authority",
              subject: "Certificate",
              valid_from: nil,
              valid_until: nil
            }
        end

      {:error, reason} ->
        Logger.debug("[NetworkAnalyzer] Failed to get peer certificate: #{inspect(reason)}")
        nil
    end
  rescue
    exception in [ArgumentError, ErlangError] ->
      Logger.debug("[NetworkAnalyzer] Certificate parsing exception: #{inspect(exception)}")
      nil
  end

  @spec parse_certificate_fields(tuple()) :: map()
  defp parse_certificate_fields({:OTPCertificate, tbs_cert, _sign_algo, _signature}) do
    {:OTPTBSCertificate, _version, _serial, _sign_algo2, issuer, validity, subject, _pub_key_info, _issuer_uid,
     _subject_uid, _extensions} = tbs_cert

    {:Validity, {:utcTime, not_before}, {:utcTime, not_after}} = validity

    %{
      issuer: extract_name_string(issuer),
      subject: extract_name_string(subject),
      valid_from: parse_utc_time(not_before),
      valid_until: parse_utc_time(not_after)
    }
  rescue
    exception in [MatchError] ->
      Logger.debug("[NetworkAnalyzer] Certificate field parsing failed: #{inspect(exception)}")

      %{
        issuer: "Certificate Authority",
        subject: "Certificate",
        valid_from: nil,
        valid_until: nil
      }
  end

  @spec extract_name_string(tuple()) :: String.t()
  defp extract_name_string({:rdnSequence, rdn_list}) do
    # Extract CN (Common Name) from the RDN sequence
    rdn_list
    |> List.flatten()
    |> Enum.find_value("Unknown", fn
      {:AttributeTypeAndValue, {2, 5, 4, 3}, {:utf8String, cn}} -> cn
      {:AttributeTypeAndValue, {2, 5, 4, 3}, {:printableString, cn}} -> List.to_string(cn)
      _ -> nil
    end)

    # ZERO:BARE_RESCUE_OK - Enum.find_value/3 above has a catch-all `_ -> nil`,
    # kept as a defensive net against malformed ASN.1 RDN structures.
  rescue
    _ -> "Unknown"
  end

  @spec parse_utc_time(charlist()) :: DateTime.t() | nil
  defp parse_utc_time(utc_time) when is_list(utc_time) do
    # UTCTime format: YYMMDDHHMMSSZ or YYYYMMDDHHMMSSZ
    time_string = List.to_string(utc_time)

    case String.length(time_string) do
      # YYMMDDHHMMSSZ
      13 ->
        "#{String.slice(time_string, 0, 2)}#{String.slice(time_string, 2, 10)}"
        |> parse_datetime_string()

      # YYYYMMDDHHMMSSZ
      15 ->
        parse_datetime_string(time_string)

      _ ->
        nil
    end
  rescue
    _ in [ArgumentError, UnicodeConversionError] -> nil
  end

  defp parse_utc_time(_), do: nil

  @spec parse_datetime_string(String.t()) :: DateTime.t() | nil
  defp parse_datetime_string(dt_string) do
    # Parse YYYYMMDDHHMMSSZ format
    case Regex.run(~r/(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})Z/, dt_string) do
      [_, year, month, day, hour, minute, second] ->
        case DateTime.new(
               Date.new!(String.to_integer(year), String.to_integer(month), String.to_integer(day)),
               Time.new!(String.to_integer(hour), String.to_integer(minute), String.to_integer(second)),
               "Etc/UTC"
             ) do
          {:ok, dt} -> dt
          _ -> nil
        end

      _ ->
        nil
    end
  rescue
    _ in [ArgumentError] -> nil
  end
end
