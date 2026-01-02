defmodule PrismaticOsintSources.Adapters.Global.IPQualityScore do
  @moduledoc """
  IPQualityScore OSINT adapter for fraud detection and IP intelligence.

  IPQualityScore provides fraud detection, VPN/proxy detection,
  email validation, and phone validation services.

  ## Features

  - **IP Reputation**: Fraud score and risk assessment
  - **VPN/Proxy Detection**: Identify anonymous connections
  - **Email Validation**: Validate and score email addresses
  - **Phone Validation**: Validate and score phone numbers
  - **Device Fingerprinting**: Track device reputation

  ## API Documentation

  - https://www.ipqualityscore.com/documentation/overview
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = IPQualityScore.init(api_key: "your-key")
      {:ok, findings} = IPQualityScore.run("8.8.8.8", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          api_key: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://ipqualityscore.com/api/json"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :ipqualityscore

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.IPQualityScore.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.IPQualityScore.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.IPQualityScore.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("IPQUALITYSCORE_API_KEY")

    if is_nil(api_key) or api_key == "" do
      {:error, :missing_api_key}
    else
      {:ok,
       %{
         api_key: api_key,
         base_url: Keyword.get(opts, :base_url, @default_base_url),
         timeout: Keyword.get(opts, :timeout, @default_timeout)
       }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.IPQualityScore.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPQualityScore.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPQualityScore.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("ipqualityscore"),
           {:ok, query_type, query} <- parse_subject(subject),
           {:ok, data} <- lookup(query_type, query, state) do
        findings = build_findings(query_type, query, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Check IP reputation and fraud score.
  """
  @spec check_ip(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Checks ip given ip and given state.

    iex> PrismaticOsintSources.Adapters.Global.IPQualityScore.check_ip(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPQualityScore.check_ip(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPQualityScore.check_ip(arg_3, arg_3, %{})
    result
  """
  def check_ip(ip, opts \\ [], state) do
    strictness = Keyword.get(opts, :strictness, 0)
    user_agent = Keyword.get(opts, :user_agent, "")
    user_language = Keyword.get(opts, :user_language, "")

    params =
      %{strictness: strictness}
      |> add_if_present(:user_agent, user_agent)
      |> add_if_present(:user_language, user_language)

    query = URI.encode_query(params)
    url = "#{state.base_url}/ip/#{state.api_key}/#{ip}?#{query}"

    get_request(url, state)
  end

  @doc """
  Validate email address.
  """
  @spec check_email(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Checks email given email and given state.

    iex> PrismaticOsintSources.Adapters.Global.IPQualityScore.check_email("user1@example.com", arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPQualityScore.check_email("user2@example.com", arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPQualityScore.check_email("user3@example.com", arg_3, %{})
    result
  """
  def check_email(email, opts \\ [], state) do
    fast = Keyword.get(opts, :fast, false)
    timeout_seconds = Keyword.get(opts, :timeout_seconds, 7)

    params = %{fast: fast, timeout: timeout_seconds}
    query = URI.encode_query(params)
    url = "#{state.base_url}/email/#{state.api_key}/#{URI.encode(email)}?#{query}"

    get_request(url, state)
  end

  @doc """
  Validate phone number.
  """
  @spec check_phone(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Checks phone given phone and given state.

    iex> PrismaticOsintSources.Adapters.Global.IPQualityScore.check_phone(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPQualityScore.check_phone(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPQualityScore.check_phone(arg_3, arg_3, %{})
    result
  """
  def check_phone(phone, opts \\ [], state) do
    country = Keyword.get(opts, :country, [])

    params = if country != [], do: %{country: Enum.join(country, ",")}, else: %{}
    query = URI.encode_query(params)

    clean_phone = String.replace(phone, ~r/[^\d+]/, "")
    url = "#{state.base_url}/phone/#{state.api_key}/#{clean_phone}?#{query}"

    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:ip, ip, state), do: check_ip(ip, [], state)
  defp lookup(:email, email, state), do: check_email(email, [], state)
  defp lookup(:phone, phone, state), do: check_phone(phone, [], state)

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        data = Jason.decode!(List.to_string(body))

        if Map.get(data, "success") == true do
          {:ok, data}
        else
          {:error, {:api_error, Map.get(data, "message", "Unknown error")}}
        end

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("IPQualityScore API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("IPQualityScore HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  @spec add_if_present(map(), atom(), String.t()) :: map()
  defp add_if_present(params, _key, ""), do: params
  defp add_if_present(params, key, value), do: Map.put(params, key, value)

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, atom(), String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      valid_ip?(subject) -> {:ok, :ip, subject}
      valid_email?(subject) -> {:ok, :email, subject}
      valid_phone?(subject) -> {:ok, :phone, subject}
      true -> {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{ip: ip}), do: {:ok, :ip, ip}
  defp parse_subject(%{email: email}), do: {:ok, :email, email}
  defp parse_subject(%{phone: phone}), do: {:ok, :phone, phone}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(:ip, ip, data) do
    build_ip_findings(ip, data)
  end

  defp build_findings(:email, email, data) do
    build_email_findings(email, data)
  end

  defp build_findings(:phone, phone, data) do
    build_phone_findings(phone, data)
  end

  @spec build_ip_findings(String.t(), map()) :: [Finding.t()]
  defp build_ip_findings(ip, data) do
    fraud_score = Map.get(data, "fraud_score", 0)
    country = Map.get(data, "country_code", "Unknown")
    city = Map.get(data, "city", "Unknown")
    isp = Map.get(data, "ISP", "Unknown")
    organization = Map.get(data, "organization", "Unknown")

    is_vpn = Map.get(data, "vpn", false)
    is_proxy = Map.get(data, "proxy", false)
    is_tor = Map.get(data, "tor", false)
    is_bot = Map.get(data, "bot_status", false)
    is_crawler = Map.get(data, "is_crawler", false)

    risk_level = calculate_ip_risk(fraud_score, is_vpn, is_proxy, is_tor)

    main_finding = [
      Finding.new(
        title: "IPQualityScore: #{ip} - Fraud Score #{fraud_score}",
        snippet: build_ip_snippet(ip, data),
        category: :technical,
        risk_level: risk_level,
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://www.ipqualityscore.com/",
        metadata: %{
          provider: "ipqualityscore",
          ip: ip,
          fraud_score: fraud_score,
          country: country,
          city: city,
          isp: isp,
          organization: organization,
          is_vpn: is_vpn,
          is_proxy: is_proxy,
          is_tor: is_tor,
          is_bot: is_bot,
          is_crawler: is_crawler,
          mobile: Map.get(data, "mobile", false),
          host: Map.get(data, "host"),
          connection_type: Map.get(data, "connection_type"),
          abuse_velocity: Map.get(data, "abuse_velocity"),
          recent_abuse: Map.get(data, "recent_abuse", false),
          bot_status: Map.get(data, "bot_status", false)
        }
      )
    ]

    # Add VPN/Proxy finding if detected
    anonymizer_finding =
      if is_vpn or is_proxy or is_tor do
        type =
          cond do
            is_tor -> "Tor Exit Node"
            is_vpn -> "VPN"
            is_proxy -> "Proxy"
            true -> "Anonymous"
          end

        [
          Finding.new(
            title: "IPQualityScore: #{ip} - #{type} Detected",
            snippet: "This IP is identified as a #{type}. ISP: #{isp}",
            category: :technical,
            risk_level: if(is_tor, do: :high, else: :medium),
            confidence: 0.95,
            source_type: :tech_analysis,
            source_ref: "https://www.ipqualityscore.com/",
            metadata: %{
              provider: "ipqualityscore",
              ip: ip,
              anonymizer_type: type,
              is_vpn: is_vpn,
              is_proxy: is_proxy,
              is_tor: is_tor
            }
          )
        ]
      else
        []
      end

    main_finding ++ anonymizer_finding
  end

  @spec build_email_findings(String.t(), map()) :: [Finding.t()]
  defp build_email_findings(email, data) do
    valid = Map.get(data, "valid", false)
    disposable = Map.get(data, "disposable", false)
    timed_out = Map.get(data, "timed_out", false)
    deliverability = Map.get(data, "deliverability", "unknown")
    catch_all = Map.get(data, "catch_all", false)
    fraud_score = Map.get(data, "fraud_score", 0)
    recent_abuse = Map.get(data, "recent_abuse", false)
    suspect = Map.get(data, "suspect", false)
    honeypot = Map.get(data, "honeypot", false)
    spam_trap_score = Map.get(data, "spam_trap_score", "none")
    overall_score = Map.get(data, "overall_score", 0)
    leaked = Map.get(data, "leaked", false)

    risk_level = calculate_email_risk(fraud_score, disposable, honeypot, recent_abuse)

    [
      Finding.new(
        title: "IPQualityScore: #{mask_email(email)} - Score #{overall_score}",
        snippet: build_email_snippet(email, data),
        category: :identity,
        risk_level: risk_level,
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://www.ipqualityscore.com/",
        metadata: %{
          provider: "ipqualityscore",
          email: mask_email(email),
          valid: valid,
          disposable: disposable,
          timed_out: timed_out,
          deliverability: deliverability,
          catch_all: catch_all,
          fraud_score: fraud_score,
          recent_abuse: recent_abuse,
          suspect: suspect,
          honeypot: honeypot,
          spam_trap_score: spam_trap_score,
          overall_score: overall_score,
          leaked: leaked,
          first_name: Map.get(data, "first_name"),
          domain_age: Map.get(data, "domain_age", %{})
        }
      )
    ]
  end

  @spec build_phone_findings(String.t(), map()) :: [Finding.t()]
  defp build_phone_findings(phone, data) do
    valid = Map.get(data, "valid", false)
    fraud_score = Map.get(data, "fraud_score", 0)
    recent_abuse = Map.get(data, "recent_abuse", false)
    voip = Map.get(data, "VOIP", false)
    prepaid = Map.get(data, "prepaid", false)
    risky = Map.get(data, "risky", false)
    active = Map.get(data, "active", false)
    carrier = Map.get(data, "carrier", "Unknown")
    line_type = Map.get(data, "line_type", "Unknown")
    country = Map.get(data, "country", "Unknown")
    city = Map.get(data, "city")
    region = Map.get(data, "region")

    risk_level = calculate_phone_risk(fraud_score, voip, risky, recent_abuse)

    [
      Finding.new(
        title: "IPQualityScore: #{mask_phone(phone)} - Score #{fraud_score}",
        snippet: build_phone_snippet(phone, data),
        category: :identity,
        risk_level: risk_level,
        confidence: 0.85,
        source_type: :tech_analysis,
        source_ref: "https://www.ipqualityscore.com/",
        metadata: %{
          provider: "ipqualityscore",
          phone: mask_phone(phone),
          valid: valid,
          fraud_score: fraud_score,
          recent_abuse: recent_abuse,
          voip: voip,
          prepaid: prepaid,
          risky: risky,
          active: active,
          carrier: carrier,
          line_type: line_type,
          country: country,
          city: city,
          region: region,
          name: Map.get(data, "name"),
          do_not_call: Map.get(data, "do_not_call", false)
        }
      )
    ]
  end

  # ============================================================================
  # Risk Calculation
  # ============================================================================

  @spec calculate_ip_risk(integer(), boolean(), boolean(), boolean()) :: atom()
  defp calculate_ip_risk(fraud_score, is_vpn, is_proxy, is_tor) do
    cond do
      is_tor -> :critical
      fraud_score >= 85 -> :critical
      fraud_score >= 75 or is_vpn or is_proxy -> :high
      fraud_score >= 50 -> :medium
      true -> :low
    end
  end

  @spec calculate_email_risk(integer(), boolean(), boolean(), boolean()) :: atom()
  defp calculate_email_risk(fraud_score, disposable, honeypot, recent_abuse) do
    cond do
      honeypot -> :critical
      fraud_score >= 85 or recent_abuse -> :high
      fraud_score >= 75 or disposable -> :medium
      fraud_score >= 50 -> :medium
      true -> :low
    end
  end

  @spec calculate_phone_risk(integer(), boolean(), boolean(), boolean()) :: atom()
  defp calculate_phone_risk(fraud_score, voip, risky, recent_abuse) do
    cond do
      fraud_score >= 85 or recent_abuse -> :high
      fraud_score >= 75 or risky -> :medium
      fraud_score >= 50 or voip -> :medium
      true -> :low
    end
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_ip_snippet(String.t(), map()) :: String.t()
  defp build_ip_snippet(_ip, data) do
    fraud_score = Map.get(data, "fraud_score", 0)
    country = Map.get(data, "country_code", "Unknown")
    city = Map.get(data, "city", "Unknown")
    isp = Map.get(data, "ISP", "Unknown")

    flags = []
    flags = if Map.get(data, "vpn", false), do: ["VPN" | flags], else: flags
    flags = if Map.get(data, "proxy", false), do: ["Proxy" | flags], else: flags
    flags = if Map.get(data, "tor", false), do: ["Tor" | flags], else: flags
    flags = if Map.get(data, "bot_status", false), do: ["Bot" | flags], else: flags

    flag_str = if Enum.empty?(flags), do: "", else: " [#{Enum.join(flags, ", ")}]"

    """
    Fraud Score: #{fraud_score}#{flag_str}
    Location: #{city}, #{country}
    ISP: #{isp}
    """
    |> String.trim()
  end

  @spec build_email_snippet(String.t(), map()) :: String.t()
  defp build_email_snippet(_email, data) do
    score = Map.get(data, "overall_score", 0)
    valid = Map.get(data, "valid", false)
    deliverability = Map.get(data, "deliverability", "unknown")

    flags = []
    flags = if Map.get(data, "disposable", false), do: ["Disposable" | flags], else: flags
    flags = if Map.get(data, "honeypot", false), do: ["Honeypot" | flags], else: flags
    flags = if Map.get(data, "recent_abuse", false), do: ["Abuse" | flags], else: flags
    flags = if Map.get(data, "leaked", false), do: ["Leaked" | flags], else: flags

    flag_str = if Enum.empty?(flags), do: "", else: " [#{Enum.join(flags, ", ")}]"

    """
    Score: #{score}#{flag_str}
    Valid: #{valid} | Deliverability: #{deliverability}
    """
    |> String.trim()
  end

  @spec build_phone_snippet(String.t(), map()) :: String.t()
  defp build_phone_snippet(_phone, data) do
    fraud_score = Map.get(data, "fraud_score", 0)
    carrier = Map.get(data, "carrier", "Unknown")
    line_type = Map.get(data, "line_type", "Unknown")
    country = Map.get(data, "country", "Unknown")

    flags = []
    flags = if Map.get(data, "VOIP", false), do: ["VOIP" | flags], else: flags
    flags = if Map.get(data, "prepaid", false), do: ["Prepaid" | flags], else: flags
    flags = if Map.get(data, "risky", false), do: ["Risky" | flags], else: flags

    flag_str = if Enum.empty?(flags), do: "", else: " [#{Enum.join(flags, ", ")}]"

    """
    Fraud Score: #{fraud_score}#{flag_str}
    Carrier: #{carrier} (#{line_type})
    Country: #{country}
    """
    |> String.trim()
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @spec valid_ip?(String.t()) :: boolean()
  defp valid_ip?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  @spec valid_email?(String.t()) :: boolean()
  defp valid_email?(string) do
    String.match?(string, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)
  end

  @spec valid_phone?(String.t()) :: boolean()
  defp valid_phone?(string) do
    String.match?(string, ~r/^\+?[\d\s\-\(\)]{7,}$/)
  end

  @spec mask_email(String.t()) :: String.t()
  defp mask_email(email) do
    case String.split(email, "@") do
      [local, domain] when byte_size(local) > 2 ->
        "#{String.first(local)}***#{String.last(local)}@#{domain}"

      _ ->
        "***@***"
    end
  end

  @spec mask_phone(String.t()) :: String.t()
  defp mask_phone(phone) do
    digits = String.replace(phone, ~r/[^\d]/, "")
    len = String.length(digits)

    if len > 4 do
      last4 = String.slice(digits, -4, 4)
      "***-***-#{last4}"
    else
      "****"
    end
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
      %{provider: :ipqualityscore, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
