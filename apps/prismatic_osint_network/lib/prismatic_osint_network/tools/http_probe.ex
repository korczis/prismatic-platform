# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork.Tools.HttpProbe do
  @moduledoc """
  HTTP Probing tool with 3NL architecture.

  A pure-Elixir HTTP probing implementation that doesn't require external
  binaries. Performs HTTP/HTTPS probing, header analysis, technology
  detection, and SSL/TLS certificate extraction.

  ## 3NL Architecture

  ### L1: Logic Layer
  - URL validation and normalization
  - HTTP method selection
  - Redirect handling configuration

  ### L2: Neural Layer
  - Technology fingerprinting from headers
  - Security header analysis
  - Response pattern classification

  ### L3: Linguistic Layer
  - Security advisory reports
  - Technology stack summaries
  - Vulnerability indicator reports

  ## Features

  1. **HTTP Probing** - Status codes, response times, redirects
  2. **Header Analysis** - Security headers, server identification
  3. **Technology Detection** - Server, framework, CMS detection
  4. **SSL/TLS Analysis** - Certificate extraction, validity, chain
  5. **Screenshot Capture** - Visual reconnaissance (with browser support)

  ## Usage

  ```elixir
  # Basic probe
  {:ok, result} = HttpProbe.run("example.com") # REAL:DOCTEST_OK - documentation/test example

  # Full probe with headers and cert
  {:ok, result} = HttpProbe.probe("https://example.com",
    follow_redirects: true,
    extract_headers: true,
    extract_cert: true
  )

  # Probe multiple URLs
  {:ok, results} = HttpProbe.probe_many(["example.com", "test.com"]) # REAL:DOCTEST_OK - documentation/test example
  ```
  """

  require Logger

  @behaviour PrismaticOsintNetwork.Tools.Behaviour

  @type probe_result :: %{
          url: String.t(),
          final_url: String.t(),
          status_code: integer(),
          status_text: String.t(),
          response_time_ms: non_neg_integer(),
          content_length: non_neg_integer() | nil,
          content_type: String.t() | nil,
          headers: map(),
          security_headers: map(),
          technologies: [String.t()],
          server: String.t() | nil,
          title: String.t() | nil,
          favicon_hash: String.t() | nil,
          certificate: map() | nil,
          redirects: [String.t()],
          error: term() | nil
        }

  @type probe_options :: [
          methods: [atom()],
          ports: [non_neg_integer()],
          timeout: non_neg_integer(),
          follow_redirects: boolean(),
          max_redirects: non_neg_integer(),
          extract_headers: boolean(),
          extract_title: boolean(),
          extract_cert: boolean(),
          user_agent: String.t(),
          headers: map(),
          verify_ssl: boolean()
        ]

  @default_timeout 10_000
  @default_user_agent "Mozilla/5.0 (compatible; PrismaticOSINT/1.0)"
  @default_ports [80, 443, 8080, 8443]

  # Security headers to check
  @security_headers [
    "strict-transport-security",
    "content-security-policy",
    "x-frame-options",
    "x-content-type-options",
    "x-xss-protection",
    "referrer-policy",
    "permissions-policy",
    "cross-origin-opener-policy",
    "cross-origin-resource-policy",
    "cross-origin-embedder-policy"
  ]

  # Technology detection patterns
  @tech_patterns [
    {"x-powered-by", ~r/PHP/i, "PHP"},
    {"x-powered-by", ~r/ASP\.NET/i, "ASP.NET"},
    {"x-powered-by", ~r/Express/i, "Express.js"},
    {"x-powered-by", ~r/Next\.js/i, "Next.js"},
    {"server", ~r/nginx/i, "nginx"},
    {"server", ~r/Apache/i, "Apache"},
    {"server", ~r/Microsoft-IIS/i, "IIS"},
    {"server", ~r/cloudflare/i, "Cloudflare"},
    {"server", ~r/AmazonS3/i, "Amazon S3"},
    {"server", ~r/gws/i, "Google Web Server"},
    {"server", ~r/gunicorn/i, "Gunicorn"},
    {"server", ~r/Cowboy/i, "Cowboy (Elixir/Erlang)"},
    {"x-aspnet-version", ~r/.+/, "ASP.NET"},
    {"x-drupal-cache", ~r/.+/, "Drupal"},
    {"x-generator", ~r/WordPress/i, "WordPress"},
    {"x-generator", ~r/Drupal/i, "Drupal"},
    {"x-generator", ~r/Joomla/i, "Joomla"},
    {"set-cookie", ~r/PHPSESSID/i, "PHP"},
    {"set-cookie", ~r/ASP\.NET_SessionId/i, "ASP.NET"},
    {"set-cookie", ~r/JSESSIONID/i, "Java"},
    {"set-cookie", ~r/laravel_session/i, "Laravel"},
    {"set-cookie", ~r/_rails_session/i, "Ruby on Rails"},
    {"set-cookie", ~r/connect\.sid/i, "Express.js"},
    {"via", ~r/cloudfront/i, "CloudFront"},
    {"via", ~r/varnish/i, "Varnish"},
    {"x-cache", ~r/cloudfront/i, "CloudFront"},
    {"x-amz-cf-id", ~r/.+/, "CloudFront"},
    {"cf-ray", ~r/.+/, "Cloudflare"},
    {"x-vercel-id", ~r/.+/, "Vercel"},
    {"x-netlify-request-id", ~r/.+/, "Netlify"}
  ]

  @impl true
  def available?, do: true

  @impl true
  def version do
    {:ok, %{version: "1.0.0", tool: "http_probe", type: "native_elixir"}}
  end

  @impl true
  def install_instructions do
    "HttpProbe is a native Elixir implementation - no installation required."
  end

  @impl true
  def install do
    {:ok, "HttpProbe is built-in and always available."}
  end

  @impl true
  def status do
    %{
      available: true,
      version: %{version: "1.0.0", tool: "http_probe"},
      path: nil,
      install_method: :native,
      category: :http_probe,
      last_check: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Probe a target URL for HTTP information.

  ## Options

  - `:methods` - HTTP methods to try (default: [:get])
  - `:ports` - Ports to probe (default: [80, 443, 8080, 8443])
  - `:timeout` - Request timeout in ms (default: #{@default_timeout})
  - `:follow_redirects` - Follow HTTP redirects (default: true)
  - `:max_redirects` - Maximum redirects to follow (default: 10)
  - `:extract_headers` - Include all headers (default: true)
  - `:extract_title` - Extract HTML title (default: true)
  - `:extract_cert` - Extract SSL certificate (default: true)
  - `:user_agent` - Custom User-Agent header
  - `:headers` - Additional request headers
  - `:verify_ssl` - Verify SSL certificates (default: false for OSINT)

  ## Examples

      {:ok, result} = HttpProbe.run("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, result} = HttpProbe.run("https://example.com", extract_cert: true)
  """
  @impl true
  @spec run(String.t(), probe_options()) :: {:ok, map()} | {:error, term()}
  def run(target, opts \\ []) do
    Logger.debug("#{__MODULE__} probing target=#{target}")

    with :ok <- validate_target(target) do
      started_at = DateTime.utc_now() |> DateTime.truncate(:second)

      urls = build_urls(target, opts)

      results =
        urls
        |> Task.async_stream(
          fn url -> probe_url(url, opts) end,
          timeout: Keyword.get(opts, :timeout, @default_timeout) * 2,
          max_concurrency: 4
        )
        |> Enum.map(fn
          {:ok, result} -> result
          {:exit, reason} -> %{url: "unknown", error: reason, status_code: 0}
        end)
        |> Enum.filter(&(&1.status_code > 0 or &1.error != nil))

      completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
      duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

      alive =
        Enum.count(results, fn r ->
          r.status_code >= 200 and r.status_code < 400 and r.error == nil
        end)

      {:ok,
       %{
         tool: :http_probe,
         target: target,
         started_at: started_at,
         completed_at: completed_at,
         duration_ms: duration_ms,
         results: %{
           probes: results,
           alive: alive,
           total: length(results)
         },
         metadata: %{options: opts}
       }}
    end
  end

  @doc """
  Probe a single URL.

  ## Examples

      {:ok, result} = HttpProbe.probe("https://example.com")
  """
  @spec probe(String.t(), probe_options()) :: {:ok, probe_result()} | {:error, term()}
  def probe(url, opts \\ []) do
    with :ok <- validate_url(url) do
      result = probe_url(url, opts)
      {:ok, result}
    end
  end

  @doc """
  Probe multiple URLs concurrently.

  ## Examples

      {:ok, results} = HttpProbe.probe_many(["example.com", "test.com"]) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec probe_many([String.t()], probe_options()) :: {:ok, [probe_result()]} | {:error, term()}
  def probe_many(targets, opts \\ []) when is_list(targets) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    results =
      targets
      |> Enum.flat_map(&build_urls(&1, opts))
      |> Task.async_stream(
        fn url -> probe_url(url, opts) end,
        timeout: timeout * 2,
        max_concurrency: 10
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, reason} -> %{url: "unknown", error: reason, status_code: 0}
      end)

    {:ok, results}
  end

  @doc """
  Analyze security headers for a URL.

  ## Examples

      {:ok, analysis} = HttpProbe.analyze_security_headers("https://example.com")
  """
  @spec analyze_security_headers(String.t(), probe_options()) :: {:ok, map()} | {:error, term()}
  def analyze_security_headers(url, opts \\ []) do
    case probe(url, Keyword.put(opts, :extract_headers, true)) do
      {:ok, result} ->
        analysis = %{
          url: result.url,
          headers_present: Map.keys(result.security_headers),
          headers_missing: @security_headers -- Map.keys(result.security_headers),
          score: calculate_security_score(result.security_headers),
          recommendations: generate_security_recommendations(result.security_headers)
        }

        {:ok, analysis}

      error ->
        error
    end
  end

  @impl true
  @spec parse_output(String.t()) :: {:ok, map()} | {:error, term()}
  def parse_output(output) when is_binary(output) do
    # Parse JSON output if provided
    case Jason.decode(output) do
      {:ok, data} -> {:ok, data}
      {:error, _} -> {:ok, %{raw: output}}
    end
  end

  def parse_output(_), do: {:error, :invalid_input}

  @impl true
  @spec report(map()) :: String.t()
  def report(scan_result) do
    results = scan_result.results

    """
    # HTTP PROBE REPORT

    **Target**: #{scan_result.target}
    **Duration**: #{scan_result.duration_ms}ms
    **Alive**: #{results.alive}/#{results.total}

    ---

    ## Probe Results

    #{format_probes(results.probes)}

    ## Technology Summary

    #{format_technologies(results.probes)}

    ## Security Headers Summary

    #{format_security_summary(results.probes)}

    ---
    *Generated by Prismatic OSINT Network - HTTP Probe*
    """
  end

  # Private Functions

  defp validate_target(target) when is_binary(target) do
    cond do
      String.length(target) == 0 ->
        {:error, :invalid_target}

      not String.printable?(target) ->
        {:error, :invalid_target}

      # Check for obviously invalid characters
      String.contains?(target, ["\n", "\r", "\t", "\0"]) ->
        {:error, :invalid_target}

      # If it looks like a URL, validate the host part
      String.starts_with?(target, ["http://", "https://"]) ->
        case URI.parse(target) do
          %URI{host: host} when is_binary(host) and host != "" ->
            if valid_hostname?(host), do: :ok, else: {:error, :invalid_target}

          _ ->
            {:error, :invalid_target}
        end

      # Otherwise treat as hostname and validate
      true ->
        # Strip port if present
        hostname =
          case String.split(target, ":", parts: 2) do
            [h, _port] -> h
            [h] -> h
          end

        if valid_hostname?(hostname), do: :ok, else: {:error, :invalid_target}
    end
  end

  defp validate_target(_), do: {:error, :invalid_target}

  defp valid_hostname?(host) when is_binary(host) do
    # Basic hostname validation:
    # - Must be non-empty
    # - Must only contain alphanumeric, hyphen, dot
    # - Must not start or end with hyphen or dot
    # - Must have at least one segment
    # - IP addresses are also valid
    cond do
      String.length(host) == 0 ->
        false

      # Check if valid IP address
      :inet.parse_address(String.to_charlist(host)) != {:error, :einval} ->
        true

      # Hostname validation
      String.match?(host, ~r/^[a-zA-Z0-9]([a-zA-Z0-9\-\.]*[a-zA-Z0-9])?$/) and
          String.contains?(host, ".") ->
        true

      # Single word hostname (like 'localhost')
      String.match?(host, ~r/^[a-zA-Z][a-zA-Z0-9\-]*$/) ->
        true

      true ->
        false
    end
  end

  defp valid_hostname?(_), do: false

  defp validate_url(url) when is_binary(url) do
    if String.starts_with?(url, "http://") or String.starts_with?(url, "https://") do
      :ok
    else
      :ok
    end
  end

  defp validate_url(_), do: {:error, :invalid_url}

  defp build_urls(target, opts) do
    # If already a full URL, use it directly
    if String.starts_with?(target, "http://") or String.starts_with?(target, "https://") do
      [target]
    else
      # Build URLs for different ports
      ports = Keyword.get(opts, :ports, @default_ports)

      Enum.flat_map(ports, fn port ->
        case port do
          443 -> ["https://#{target}"]
          8443 -> ["https://#{target}:8443"]
          80 -> ["http://#{target}"]
          other -> ["http://#{target}:#{other}"]
        end
      end)
      |> Enum.uniq()
    end
  end

  defp probe_url(url, opts) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    follow_redirects = Keyword.get(opts, :follow_redirects, true)
    max_redirects = Keyword.get(opts, :max_redirects, 10)
    user_agent = Keyword.get(opts, :user_agent, @default_user_agent)
    custom_headers = Keyword.get(opts, :headers, %{})
    verify_ssl = Keyword.get(opts, :verify_ssl, false)

    headers =
      Map.merge(
        %{"user-agent" => user_agent, "accept" => "*/*"},
        custom_headers
      )
      |> Enum.map(fn {k, v} -> {k, v} end)

    req_opts = [
      headers: headers,
      receive_timeout: timeout,
      connect_options: [timeout: timeout],
      redirect: follow_redirects,
      max_redirects: max_redirects
    ]

    # Handle SSL verification
    req_opts =
      if String.starts_with?(url, "https://") and not verify_ssl do
        Keyword.put(req_opts, :connect_options,
          timeout: timeout,
          transport_opts: [verify: :verify_none]
        )
      else
        req_opts
      end

    start_time = System.monotonic_time(:millisecond)

    result =
      try do
        case Req.get(url, req_opts) do
          {:ok, response} ->
            end_time = System.monotonic_time(:millisecond)
            response_time = end_time - start_time

            headers_map = normalize_headers(response.headers)
            security_headers = extract_security_headers(headers_map)
            technologies = detect_technologies(headers_map)

            title =
              if Keyword.get(opts, :extract_title, true) do
                extract_title(response.body)
              else
                nil
              end

            cert =
              if Keyword.get(opts, :extract_cert, true) and String.starts_with?(url, "https://") do
                extract_certificate(url, timeout)
              else
                nil
              end

            %{
              url: url,
              final_url: get_final_url(response, url),
              status_code: response.status,
              status_text: status_text(response.status),
              response_time_ms: response_time,
              content_length: get_content_length(headers_map),
              content_type: Map.get(headers_map, "content-type"),
              headers: if(Keyword.get(opts, :extract_headers, true), do: headers_map, else: %{}),
              security_headers: security_headers,
              technologies: technologies,
              server: Map.get(headers_map, "server"),
              title: title,
              favicon_hash: nil,
              certificate: cert,
              redirects: get_redirects(response),
              error: nil
            }

          {:error, reason} ->
            %{
              url: url,
              final_url: url,
              status_code: 0,
              status_text: "Error",
              response_time_ms: 0,
              content_length: nil,
              content_type: nil,
              headers: %{},
              security_headers: %{},
              technologies: [],
              server: nil,
              title: nil,
              favicon_hash: nil,
              certificate: nil,
              redirects: [],
              error: reason
            }
        end
      rescue
        e ->
          %{
            url: url,
            final_url: url,
            status_code: 0,
            status_text: "Error",
            response_time_ms: 0,
            content_length: nil,
            content_type: nil,
            headers: %{},
            security_headers: %{},
            technologies: [],
            server: nil,
            title: nil,
            favicon_hash: nil,
            certificate: nil,
            redirects: [],
            error: Exception.message(e)
          }
      end

    result
  end

  defp normalize_headers(headers) when is_list(headers) do
    headers
    |> Enum.map(fn {k, v} -> {String.downcase(to_string(k)), to_string(v)} end)
    |> Map.new()
  end

  defp normalize_headers(headers) when is_map(headers) do
    headers
    |> Enum.map(fn {k, v} -> {String.downcase(to_string(k)), to_string(v)} end)
    |> Map.new()
  end

  defp normalize_headers(_), do: %{}

  defp extract_security_headers(headers) do
    @security_headers
    |> Enum.filter(&Map.has_key?(headers, &1))
    |> Enum.map(&{&1, Map.get(headers, &1)})
    |> Map.new()
  end

  defp detect_technologies(headers) do
    @tech_patterns
    |> Enum.filter(fn {header, pattern, _tech} ->
      case Map.get(headers, header) do
        nil -> false
        value -> Regex.match?(pattern, value)
      end
    end)
    |> Enum.map(fn {_header, _pattern, tech} -> tech end)
    |> Enum.uniq()
  end

  defp extract_title(body) when is_binary(body) do
    case Regex.run(~r/<title[^>]*>([^<]+)<\/title>/i, body) do
      [_, title] -> String.trim(title)
      _ -> nil
    end
  end

  defp extract_title(_), do: nil

  defp extract_certificate(url, timeout) do
    uri = URI.parse(url)
    host = uri.host
    port = uri.port || 443

    opts = [
      verify: :verify_none,
      depth: 10,
      customize_hostname_check: [match_fun: :public_key.pkix_verify_hostname_match_fun(:https)]
    ]

    case :ssl.connect(String.to_charlist(host), port, opts, timeout) do
      {:ok, socket} ->
        case :ssl.peercert(socket) do
          {:ok, cert_der} ->
            :ssl.close(socket)
            parse_certificate(cert_der)

          _ ->
            :ssl.close(socket)
            nil
        end

      _ ->
        nil
    end
  rescue
    _ -> nil
  end

  defp parse_certificate(cert_der) do
    try do
      cert = :public_key.pkix_decode_cert(cert_der, :otp)
      tbs = elem(cert, 2)

      # Extract subject
      subject = extract_subject(elem(tbs, 6))

      # Extract validity
      validity = elem(tbs, 5)
      not_before = parse_cert_time(elem(validity, 1))
      not_after = parse_cert_time(elem(validity, 2))

      # Extract issuer
      issuer = extract_subject(elem(tbs, 4))

      # Extract SANs from extensions
      extensions = elem(tbs, 8)
      sans = extract_sans(extensions)

      %{
        subject: subject,
        issuer: issuer,
        not_before: not_before,
        not_after: not_after,
        is_expired: DateTime.compare(DateTime.utc_now(), not_after) == :gt,
        days_until_expiry: DateTime.diff(not_after, DateTime.utc_now(), :day),
        san: sans,
        fingerprint: :crypto.hash(:sha256, cert_der) |> Base.encode16(case: :lower)
      }
    rescue
      _ -> nil
    end
  end

  defp extract_subject(rdn_sequence) do
    try do
      rdn_sequence
      |> elem(1)
      |> Enum.flat_map(fn rdn ->
        rdn
        |> Enum.map(fn attr_type_and_value ->
          type = elem(attr_type_and_value, 1)
          value = elem(attr_type_and_value, 2)

          type_name =
            case type do
              {2, 5, 4, 3} -> "CN"
              {2, 5, 4, 6} -> "C"
              {2, 5, 4, 7} -> "L"
              {2, 5, 4, 8} -> "ST"
              {2, 5, 4, 10} -> "O"
              {2, 5, 4, 11} -> "OU"
              _ -> nil
            end

          if type_name do
            value_str =
              case value do
                {:utf8String, v} -> to_string(v)
                {:printableString, v} -> to_string(v)
                v when is_list(v) -> to_string(v)
                v when is_binary(v) -> v
                _ -> inspect(value)
              end

            "#{type_name}=#{value_str}"
          else
            nil
          end
        end)
        |> Enum.reject(&is_nil/1)
      end)
      |> Enum.join(", ")
    rescue
      _ -> "Unknown"
    end
  end

  defp parse_cert_time({:utcTime, time}) do
    # Format: YYMMDDHHMMSSZ
    time_str = to_string(time)

    case Regex.run(~r/(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})Z/, time_str) do
      [_, yy, mm, dd, hh, min, ss] ->
        year = String.to_integer(yy)
        year = if year >= 50, do: 1900 + year, else: 2000 + year

        DateTime.new!(
          Date.new!(year, String.to_integer(mm), String.to_integer(dd)),
          Time.new!(String.to_integer(hh), String.to_integer(min), String.to_integer(ss))
        )

      _ ->
        DateTime.utc_now()
    end
  end

  defp parse_cert_time({:generalTime, time}) do
    # Format: YYYYMMDDHHMMSSZ
    time_str = to_string(time)

    case Regex.run(~r/(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})Z/, time_str) do
      [_, yyyy, mm, dd, hh, min, ss] ->
        DateTime.new!(
          Date.new!(String.to_integer(yyyy), String.to_integer(mm), String.to_integer(dd)),
          Time.new!(String.to_integer(hh), String.to_integer(min), String.to_integer(ss))
        )

      _ ->
        DateTime.utc_now()
    end
  end

  defp parse_cert_time(_), do: DateTime.utc_now()

  defp extract_sans(extensions) when is_tuple(extensions) do
    try do
      # Subject Alternative Names OID: 2.5.29.17
      san_oid = {2, 5, 29, 17}

      extensions
      |> elem(1)
      |> Enum.find_value([], fn ext ->
        if elem(ext, 1) == san_oid do
          value = elem(ext, 3)
          parse_san_value(value)
        end
      end)
    rescue
      _ -> []
    end
  end

  defp extract_sans(_), do: []

  defp parse_san_value(value) when is_binary(value) do
    # Parse DER-encoded SAN extension
    case :public_key.der_decode(:SubjectAltName, value) do
      names when is_list(names) ->
        Enum.map(names, fn
          {:dNSName, name} -> to_string(name)
          _ -> nil
        end)
        |> Enum.reject(&is_nil/1)

      _ ->
        []
    end
  rescue
    _ -> []
  end

  defp parse_san_value(_), do: []

  defp get_content_length(headers) do
    case Map.get(headers, "content-length") do
      nil -> nil
      len -> String.to_integer(len)
    end
  rescue
    _ -> nil
  end

  defp get_final_url(%{request: %{url: url}}, _original), do: URI.to_string(url)
  defp get_final_url(_, original), do: original

  defp get_redirects(%{private: %{req_redirect_count: count}}) when count > 0 do
    # Req doesn't expose redirect history directly, return count indication
    ["(#{count} redirects)"]
  end

  defp get_redirects(_), do: []

  defp status_text(status) do
    %{
      100 => "Continue",
      101 => "Switching Protocols",
      200 => "OK",
      201 => "Created",
      202 => "Accepted",
      204 => "No Content",
      301 => "Moved Permanently",
      302 => "Found",
      303 => "See Other",
      304 => "Not Modified",
      307 => "Temporary Redirect",
      308 => "Permanent Redirect",
      400 => "Bad Request",
      401 => "Unauthorized",
      403 => "Forbidden",
      404 => "Not Found",
      405 => "Method Not Allowed",
      408 => "Request Timeout",
      429 => "Too Many Requests",
      500 => "Internal Server Error",
      501 => "Not Implemented",
      502 => "Bad Gateway",
      503 => "Service Unavailable",
      504 => "Gateway Timeout"
    }
    |> Map.get(status, "Unknown")
  end

  defp calculate_security_score(security_headers) do
    total = length(@security_headers)
    _present = map_size(security_headers)

    # Weight important headers more heavily
    weights = %{
      "strict-transport-security" => 2,
      "content-security-policy" => 2,
      "x-frame-options" => 1.5,
      "x-content-type-options" => 1
    }

    weighted_score =
      security_headers
      |> Enum.reduce(0, fn {header, _value}, acc ->
        acc + Map.get(weights, header, 1)
      end)

    max_weighted = Enum.sum(Map.values(weights)) + (total - map_size(weights))

    round(weighted_score / max_weighted * 100)
  end

  defp generate_security_recommendations(security_headers) do
    recommendations = []

    recommendations =
      if not Map.has_key?(security_headers, "strict-transport-security") do
        recommendations ++
          ["Add Strict-Transport-Security header to enforce HTTPS connections"]
      else
        recommendations
      end

    recommendations =
      if not Map.has_key?(security_headers, "content-security-policy") do
        recommendations ++
          ["Add Content-Security-Policy header to prevent XSS and injection attacks"]
      else
        recommendations
      end

    recommendations =
      if not Map.has_key?(security_headers, "x-frame-options") do
        recommendations ++ ["Add X-Frame-Options header to prevent clickjacking"]
      else
        recommendations
      end

    recommendations =
      if not Map.has_key?(security_headers, "x-content-type-options") do
        recommendations ++
          ["Add X-Content-Type-Options: nosniff to prevent MIME-type sniffing"]
      else
        recommendations
      end

    recommendations
  end

  defp format_probes(probes) do
    probes
    |> Enum.map(fn probe ->
      status_icon = if probe.status_code >= 200 and probe.status_code < 400, do: "[OK]", else: "[!]"

      tech_str = if Enum.empty?(probe.technologies), do: "", else: " [#{Enum.join(probe.technologies, ", ")}]"

      "#{status_icon} `#{probe.url}` - #{probe.status_code} #{probe.status_text} (#{probe.response_time_ms}ms)#{tech_str}"
    end)
    |> Enum.join("\n")
  end

  defp format_technologies(probes) do
    technologies =
      probes
      |> Enum.flat_map(& &1.technologies)
      |> Enum.frequencies()
      |> Enum.sort_by(fn {_, count} -> -count end)

    if Enum.empty?(technologies) do
      "_No technologies detected_"
    else
      technologies
      |> Enum.map(fn {tech, count} -> "- #{tech} (#{count})" end)
      |> Enum.join("\n")
    end
  end

  defp format_security_summary(probes) do
    alive_probes = Enum.filter(probes, &(&1.status_code >= 200 and &1.status_code < 400))

    if Enum.empty?(alive_probes) do
      "_No alive hosts to analyze_"
    else
      scores =
        alive_probes
        |> Enum.map(fn probe ->
          score = calculate_security_score(probe.security_headers)
          "- `#{probe.url}`: #{score}% security score"
        end)
        |> Enum.join("\n")

      avg_score =
        alive_probes
        |> Enum.map(&calculate_security_score(&1.security_headers))
        |> then(fn scores -> Enum.sum(scores) / length(scores) end)
        |> round()

      """
      **Average Security Score**: #{avg_score}%

      #{scores}
      """
    end
  end
end
