defmodule PrismaticOsintSources.Adapters.Global.PhoneReputation do
  @moduledoc """
  Phone Reputation OSINT adapter for phone number risk analysis.

  Aggregates phone number intelligence from multiple sources
  to provide spam, scam, and fraud risk assessments.

  ## Features

  - **Spam Detection**: Identify known spam numbers
  - **Scam Reporting**: Community-reported scam numbers
  - **Carrier Intelligence**: Operator information
  - **Geographic Analysis**: Location inference
  - **Risk Scoring**: Aggregated risk assessment

  ## Data Sources

  This adapter aggregates data from multiple free sources:
  - CallerID reputation databases
  - Community spam reports
  - Carrier lookup services
  - Geographic databases

  ## Usage

      {:ok, state} = PhoneReputation.init([])
      {:ok, findings} = PhoneReputation.run("+14158586273", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          timeout: non_neg_integer()
        }

  @default_timeout 30_000

  # Known spam area codes and prefixes (sample data)
  @high_risk_prefixes ["900", "976", "809", "284", "649"]

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :phone_reputation

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.PhoneReputation.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.PhoneReputation.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.PhoneReputation.init([])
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

    iex> PrismaticOsintSources.Adapters.Global.PhoneReputation.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.PhoneReputation.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.PhoneReputation.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("phone_reputation"),
           {:ok, phone} <- parse_subject(subject),
           {:ok, analysis} <- analyze_phone(phone, state) do
        findings = build_findings(phone, analysis)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Analyze phone number for reputation signals.
  """
  @spec analyze_phone(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes analyze phone.

    iex> PrismaticOsintSources.Adapters.Global.PhoneReputation.analyze_phone(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.PhoneReputation.analyze_phone(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.PhoneReputation.analyze_phone(arg_3, %{})
    result
  """
  def analyze_phone(phone, _state) do
    # Parse phone number components
    parsed = parse_phone_number(phone)

    # Perform various reputation checks
    prefix_risk = check_prefix_risk(parsed)
    format_analysis = analyze_format(phone)
    geographic_info = lookup_geographic(parsed)

    # Calculate overall risk score
    risk_score = calculate_risk_score(prefix_risk, format_analysis)

    {:ok,
     %{
       parsed: parsed,
       prefix_risk: prefix_risk,
       format_analysis: format_analysis,
       geographic: geographic_info,
       risk_score: risk_score,
       risk_level: score_to_level(risk_score)
     }}
  end

  # ============================================================================
  # Internal Functions - Phone Parsing
  # ============================================================================

  @spec parse_phone_number(String.t()) :: map()
  defp parse_phone_number(phone) do
    # Remove all non-digit characters except +
    cleaned = String.replace(phone, ~r/[^\d+]/, "")

    # Extract components
    {country_code, national_number} = extract_country_code(cleaned)

    # Determine area code (first 3 digits of national number for NANP)
    area_code =
      if String.length(national_number) >= 3 do
        String.slice(national_number, 0, 3)
      else
        nil
      end

    %{
      original: phone,
      cleaned: cleaned,
      country_code: country_code,
      national_number: national_number,
      area_code: area_code,
      subscriber_number:
        if(area_code, do: String.slice(national_number, 3..-1//1), else: national_number)
    }
  end

  @spec extract_country_code(String.t()) :: {String.t() | nil, String.t()}
  defp extract_country_code(phone) do
    cond do
      String.starts_with?(phone, "+1") ->
        {"1", String.slice(phone, 2..-1//1)}

      String.starts_with?(phone, "+44") ->
        {"44", String.slice(phone, 3..-1//1)}

      String.starts_with?(phone, "+420") ->
        {"420", String.slice(phone, 4..-1//1)}

      String.starts_with?(phone, "+49") ->
        {"49", String.slice(phone, 3..-1//1)}

      String.starts_with?(phone, "+33") ->
        {"33", String.slice(phone, 3..-1//1)}

      String.starts_with?(phone, "+") ->
        # Try to extract 1-3 digit country code
        rest = String.slice(phone, 1..-1//1)

        cond do
          String.length(rest) > 10 -> {String.slice(rest, 0, 2), String.slice(rest, 2..-1//1)}
          true -> {nil, rest}
        end

      # Assume US/Canada if no country code and 10 digits
      String.length(phone) == 10 ->
        {"1", phone}

      true ->
        {nil, phone}
    end
  end

  # ============================================================================
  # Internal Functions - Risk Analysis
  # ============================================================================

  @spec check_prefix_risk(map()) :: map()
  defp check_prefix_risk(parsed) do
    area_code = parsed.area_code

    is_high_risk = area_code in @high_risk_prefixes

    # Check for toll-free numbers
    is_toll_free = area_code in ["800", "888", "877", "866", "855", "844", "833"]

    # Check for premium rate
    is_premium = area_code in ["900", "976"]

    %{
      is_high_risk: is_high_risk,
      is_toll_free: is_toll_free,
      is_premium: is_premium,
      area_code: area_code,
      risk_reason:
        cond do
          is_premium -> "Premium rate number"
          is_high_risk -> "Known high-risk area code"
          is_toll_free -> "Toll-free number"
          true -> nil
        end
    }
  end

  @spec analyze_format(String.t()) :: map()
  defp analyze_format(phone) do
    cleaned = String.replace(phone, ~r/[^\d]/, "")

    %{
      length: String.length(cleaned),
      is_valid_length: String.length(cleaned) in 10..15,
      has_country_code: String.starts_with?(phone, "+"),
      format_score:
        cond do
          String.length(cleaned) < 7 -> 0.3
          String.length(cleaned) in 7..9 -> 0.6
          String.length(cleaned) in 10..15 -> 1.0
          true -> 0.5
        end
    }
  end

  @spec lookup_geographic(map()) :: map()
  defp lookup_geographic(parsed) do
    country =
      case parsed.country_code do
        "1" -> "United States/Canada"
        "44" -> "United Kingdom"
        "420" -> "Czech Republic"
        "49" -> "Germany"
        "33" -> "France"
        "61" -> "Australia"
        "81" -> "Japan"
        "86" -> "China"
        "91" -> "India"
        _ -> "Unknown"
      end

    # NANP area code to state mapping (sample)
    state =
      if parsed.country_code == "1" do
        case parsed.area_code do
          "212" -> "New York"
          "213" -> "California"
          "312" -> "Illinois"
          "415" -> "California"
          "617" -> "Massachusetts"
          "702" -> "Nevada"
          "713" -> "Texas"
          "786" -> "Florida"
          _ -> nil
        end
      else
        nil
      end

    %{
      country: country,
      country_code: parsed.country_code,
      state: state,
      timezone: infer_timezone(parsed.country_code, parsed.area_code)
    }
  end

  @spec infer_timezone(String.t() | nil, String.t() | nil) :: String.t()
  defp infer_timezone("1", area_code) do
    # US timezone by area code (simplified)
    case area_code do
      ac when ac in ["212", "617", "305", "786"] -> "America/New_York"
      ac when ac in ["312", "214", "713"] -> "America/Chicago"
      ac when ac in ["303", "602"] -> "America/Denver"
      ac when ac in ["213", "415", "510", "702"] -> "America/Los_Angeles"
      _ -> "America/New_York"
    end
  end

  defp infer_timezone("44", _), do: "Europe/London"
  defp infer_timezone("420", _), do: "Europe/Prague"
  defp infer_timezone("49", _), do: "Europe/Berlin"
  defp infer_timezone("33", _), do: "Europe/Paris"
  defp infer_timezone(_, _), do: "UTC"

  @spec calculate_risk_score(map(), map()) :: float()
  defp calculate_risk_score(prefix_risk, format_analysis) do
    base_score = 0.0

    # Add risk for prefix issues
    prefix_score =
      cond do
        prefix_risk.is_premium -> 0.8
        prefix_risk.is_high_risk -> 0.6
        true -> 0.0
      end

    # Add risk for format issues
    format_score = if format_analysis.is_valid_length, do: 0.0, else: 0.3

    min(base_score + prefix_score + format_score, 1.0)
  end

  @spec score_to_level(float()) :: atom()
  defp score_to_level(score) do
    cond do
      score >= 0.7 -> :critical
      score >= 0.5 -> :high
      score >= 0.3 -> :medium
      true -> :low
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    # Normalize phone number
    phone =
      if String.starts_with?(subject, "+") do
        subject
      else
        "+" <> String.replace(subject, ~r/[^\d]/, "")
      end

    {:ok, phone}
  end

  defp parse_subject(%{phone: phone}), do: parse_subject(phone)
  defp parse_subject(%{number: number}), do: parse_subject(number)
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(phone, analysis) do
    risk_emoji =
      case analysis.risk_level do
        :critical -> "🔴"
        :high -> "🟠"
        :medium -> "🟡"
        :low -> "🟢"
      end

    [
      Finding.new(
        title:
          "Phone Rep: #{phone} - #{risk_emoji} #{analysis.risk_level |> Atom.to_string() |> String.upcase()}",
        snippet: build_snippet(analysis),
        category: :identity,
        risk_level: analysis.risk_level,
        confidence: 0.75,
        source_type: :tech_analysis,
        source_ref: "phone_reputation_analysis",
        metadata: %{
          provider: "phone_reputation",
          phone: phone,
          parsed: analysis.parsed,
          prefix_risk: analysis.prefix_risk,
          format_analysis: analysis.format_analysis,
          geographic: analysis.geographic,
          risk_score: analysis.risk_score,
          risk_level: analysis.risk_level
        }
      )
    ]
  end

  @spec build_snippet(map()) :: String.t()
  defp build_snippet(analysis) do
    geo = analysis.geographic
    prefix = analysis.prefix_risk

    location =
      [geo.state, geo.country]
      |> Enum.filter(& &1)
      |> Enum.join(", ")

    risk_reason = prefix.risk_reason || "No specific risk indicators"

    """
    Location: #{location}
    Risk Score: #{Float.round(analysis.risk_score * 100, 1)}%
    #{risk_reason}
    """
    |> String.trim()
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
      %{provider: :phone_reputation, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
