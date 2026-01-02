defmodule PrismaticOsintSources.Adapters.Global.Spamhaus do
  @moduledoc """
  Spamhaus OSINT adapter for IP/domain reputation checking.

  Spamhaus is an international nonprofit organization that tracks spam
  and related cyber threats. This adapter queries Spamhaus blocklists
  via DNS-based queries (DNSBL).

  ## Features

  - **IP Blocklist Check**: Check if IP is listed on Spamhaus blocklists
  - **Domain Blocklist Check**: Check if domain is listed on DBL
  - **Return Code Interpretation**: Detailed interpretation of listing reasons

  ## Blocklists

  - **SBL**: Spamhaus Block List (known spam sources)
  - **XBL**: Exploits Block List (hijacked/exploited systems)
  - **PBL**: Policy Block List (dynamic/residential IPs)
  - **CSS**: Spamhaus CSS (snowshoe spam operations)
  - **DBL**: Domain Block List (spam/malware domains)

  ## Usage

      {:ok, state} = Spamhaus.init([])
      {:ok, findings} = Spamhaus.run("192.0.2.1", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          timeout: non_neg_integer()
        }

  @default_timeout 10_000

  # Spamhaus DNSBL zones
  @ip_zone "zen.spamhaus.org"
  @domain_zone "dbl.spamhaus.org"

  # Return code meanings for ZEN (combined IP blocklist)
  @zen_return_codes %{
    "127.0.0.2" => %{
      list: "SBL",
      description: "Spamhaus SBL Data",
      risk: :critical
    },
    "127.0.0.3" => %{
      list: "SBL",
      description: "Spamhaus SBL CSS Data",
      risk: :critical
    },
    "127.0.0.4" => %{
      list: "XBL",
      description: "CBL Data (Exploited systems)",
      risk: :high
    },
    "127.0.0.9" => %{
      list: "SBL",
      description: "Spamhaus DROP/EDROP Data",
      risk: :critical
    },
    "127.0.0.10" => %{
      list: "PBL",
      description: "ISP Maintained PBL",
      risk: :medium
    },
    "127.0.0.11" => %{
      list: "PBL",
      description: "Spamhaus Maintained PBL",
      risk: :medium
    }
  }

  # Return code meanings for DBL (domain blocklist)
  @dbl_return_codes %{
    "127.0.1.2" => %{
      list: "DBL",
      description: "Low-reputation domain (spam/malware)",
      risk: :high
    },
    "127.0.1.4" => %{
      list: "DBL",
      description: "Phishing domain",
      risk: :critical
    },
    "127.0.1.5" => %{
      list: "DBL",
      description: "Malware domain",
      risk: :critical
    },
    "127.0.1.6" => %{
      list: "DBL",
      description: "Botnet C&C domain",
      risk: :critical
    },
    "127.0.1.102" => %{
      list: "DBL",
      description: "Abused legit spam domain",
      risk: :high
    },
    "127.0.1.103" => %{
      list: "DBL",
      description: "Abused spammed redirector domain",
      risk: :medium
    },
    "127.0.1.104" => %{
      list: "DBL",
      description: "Abused legit phishing domain",
      risk: :high
    },
    "127.0.1.105" => %{
      list: "DBL",
      description: "Abused legit malware domain",
      risk: :high
    },
    "127.0.1.106" => %{
      list: "DBL",
      description: "Abused legit botnet C&C domain",
      risk: :critical
    }
  }

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :spamhaus

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.Spamhaus.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Spamhaus.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Spamhaus.init([])
    result
  """
  def init(opts) do
    {:ok,
     %{
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.Spamhaus.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Spamhaus.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Spamhaus.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("spamhaus"),
           {:ok, query_type, query} <- parse_subject(subject),
           {:ok, results} <- check_blocklist(query_type, query, state) do
        findings = build_findings(query_type, query, results)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Check if an IP is listed on Spamhaus blocklists.
  """
  @spec check_ip(String.t(), state()) :: {:ok, list()} | {:error, term()}
  @doc """
  Checks ip given ip and given state.

    iex> PrismaticOsintSources.Adapters.Global.Spamhaus.check_ip(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Spamhaus.check_ip(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Spamhaus.check_ip(arg_3, %{})
    result
  """
  def check_ip(ip, state) do
    check_blocklist(:ip, ip, state)
  end

  @doc """
  Check if a domain is listed on Spamhaus DBL.
  """
  @spec check_domain(String.t(), state()) :: {:ok, list()} | {:error, term()}
  @doc """
  Checks domain given domain and given state.

    iex> PrismaticOsintSources.Adapters.Global.Spamhaus.check_domain(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Spamhaus.check_domain(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Spamhaus.check_domain(arg_3, %{})
    result
  """
  def check_domain(domain, state) do
    check_blocklist(:domain, domain, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec check_blocklist(atom(), String.t(), state()) :: {:ok, list()} | {:error, term()}
  defp check_blocklist(:ip, ip, state) do
    reversed_ip = reverse_ip(ip)
    query = "#{reversed_ip}.#{@ip_zone}"

    case dns_lookup(query, state.timeout) do
      {:ok, addresses} ->
        results =
          addresses
          |> Enum.map(&format_ip_address/1)
          |> Enum.map(fn addr ->
            info =
              Map.get(@zen_return_codes, addr, %{list: "Unknown", description: addr, risk: :high})

            Map.put(info, :return_code, addr)
          end)

        {:ok, results}

      {:error, :nxdomain} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp check_blocklist(:domain, domain, state) do
    # Remove any leading dots or trailing dots
    clean_domain = String.trim(domain, ".")
    query = "#{clean_domain}.#{@domain_zone}"

    case dns_lookup(query, state.timeout) do
      {:ok, addresses} ->
        results =
          addresses
          |> Enum.map(&format_ip_address/1)
          |> Enum.map(fn addr ->
            info =
              Map.get(@dbl_return_codes, addr, %{list: "DBL", description: addr, risk: :high})

            Map.put(info, :return_code, addr)
          end)

        {:ok, results}

      {:error, :nxdomain} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec dns_lookup(String.t(), integer()) :: {:ok, list()} | {:error, term()}
  defp dns_lookup(query, timeout) do
    case :inet_res.lookup(String.to_charlist(query), :in, :a, timeout: timeout) do
      [] -> {:error, :nxdomain}
      addresses when is_list(addresses) -> {:ok, addresses}
    end
  rescue
    error -> {:error, {:dns_error, error}}
  catch
    :exit, reason -> {:error, {:dns_exit, reason}}
  end

  @spec reverse_ip(String.t()) :: String.t()
  defp reverse_ip(ip) do
    ip
    |> String.split(".")
    |> Enum.reverse()
    |> Enum.join(".")
  end

  @spec format_ip_address(tuple()) :: String.t()
  defp format_ip_address({a, b, c, d}) do
    "#{a}.#{b}.#{c}.#{d}"
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, atom(), String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      valid_ipv4?(subject) -> {:ok, :ip, subject}
      valid_domain?(subject) -> {:ok, :domain, subject}
      true -> {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{ip: ip}), do: {:ok, :ip, ip}
  defp parse_subject(%{ipv4: ip}), do: {:ok, :ip, ip}
  defp parse_subject(%{domain: domain}), do: {:ok, :domain, domain}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), list()) :: [Finding.t()]
  defp build_findings(_query_type, _query, []) do
    []
  end

  defp build_findings(:ip, ip, results) do
    Enum.map(results, fn result ->
      list = Map.get(result, :list, "Unknown")
      description = Map.get(result, :description, "Unknown")
      risk = Map.get(result, :risk, :high)
      return_code = Map.get(result, :return_code, "Unknown")

      Finding.new(
        title: "Spamhaus: IP Listed on #{list}",
        snippet: build_ip_snippet(ip, result),
        category: :reputation,
        risk_level: risk,
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://www.spamhaus.org/query/ip/#{ip}",
        metadata: %{
          provider: "spamhaus",
          ip: ip,
          blocklist: list,
          return_code: return_code,
          description: description,
          lookup_zone: @ip_zone
        }
      )
    end)
  end

  defp build_findings(:domain, domain, results) do
    Enum.map(results, fn result ->
      list = Map.get(result, :list, "Unknown")
      description = Map.get(result, :description, "Unknown")
      risk = Map.get(result, :risk, :high)
      return_code = Map.get(result, :return_code, "Unknown")

      Finding.new(
        title: "Spamhaus: Domain Listed on #{list}",
        snippet: build_domain_snippet(domain, result),
        category: :reputation,
        risk_level: risk,
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://www.spamhaus.org/query/domain/#{domain}",
        metadata: %{
          provider: "spamhaus",
          domain: domain,
          blocklist: list,
          return_code: return_code,
          description: description,
          lookup_zone: @domain_zone
        }
      )
    end)
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_ip_snippet(String.t(), map()) :: String.t()
  defp build_ip_snippet(ip, result) do
    list = Map.get(result, :list, "Unknown")
    description = Map.get(result, :description, "Unknown")
    return_code = Map.get(result, :return_code, "Unknown")

    """
    IP #{ip} is LISTED on Spamhaus #{list}
    Reason: #{description}
    Return Code: #{return_code}
    """
    |> String.trim()
  end

  @spec build_domain_snippet(String.t(), map()) :: String.t()
  defp build_domain_snippet(domain, result) do
    list = Map.get(result, :list, "Unknown")
    description = Map.get(result, :description, "Unknown")
    return_code = Map.get(result, :return_code, "Unknown")

    """
    Domain #{domain} is LISTED on Spamhaus #{list}
    Reason: #{description}
    Return Code: #{return_code}
    """
    |> String.trim()
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @spec valid_ipv4?(String.t()) :: boolean()
  defp valid_ipv4?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, {_, _, _, _}} -> true
      _ -> false
    end
  end

  @spec valid_domain?(String.t()) :: boolean()
  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}/)
  end

  # ============================================================================
  # Telemetry
  # ============================================================================

  @spec emit_telemetry(term(), integer()) :: :ok
  defp emit_telemetry(result, start_time) do
    duration = System.monotonic_time() - start_time

    {status, metadata} =
      case result do
        {:ok, findings} -> {:success, %{findings_count: length(findings)}}
        {:error, reason} -> {:error, %{error_reason: inspect(reason)}}
      end

    :telemetry.execute(
      [:prismatic, :osint, :provider, :run],
      %{duration: duration},
      %{provider: :spamhaus, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
