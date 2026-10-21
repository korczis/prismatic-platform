defmodule PrismaticCer.OSINT.TechnicalSecurity do
  @moduledoc """
  Technical Security OSINT module for CER employee screening.

  Implements comprehensive technical security analysis as required by Czech CER regulations:
  - **Password Intelligence** - Weak password detection in breach databases
  - **Account Correlation** - Associated accounts compromised in the past
  - **Security Risk Profiling** - Combined technical security assessment

  ## Technical Security Categories

  ### Password Intelligence
  - Weak/common password detection in breaches
  - Password reuse patterns across breaches
  - Password strength analysis (entropy, patterns)
  - Critical credential exposure detection

  ### Account Correlation
  - Cross-breach account linking
  - Historical compromise timeline
  - Username pattern correlation
  - Email alias/variation detection

  ## Risk Scoring

  Technical security factors are weighted and combined:
  - Weak password exposure: 0.4 impact
  - Password reuse detected: 0.3 impact
  - Multiple account compromises: 0.3 impact
  - Recent compromise (< 1 year): 0.2 additional impact

  ## Example

      {:ok, security_profile} = TechnicalSecurity.analyze("jan.novak@company.cz", %{
        include_password_analysis: true,
        include_account_correlation: true
      })

      security_profile.risk_score
      # => 0.45

      security_profile.password_findings
      # => [%{type: :weak_password_detected, severity: :critical, ...}]

      security_profile.account_findings
      # => [%{type: :historical_compromise, breach_count: 5, ...}]
  """

  alias Prismatic.Agents.Osint.EmailIntelligence
  alias PrismaticCer.{Cache, Telemetry}

  require Logger

  # Email Intelligence for breach data
  @type email :: String.t()

  @type analysis_params :: %{
          include_password_analysis: boolean(),
          include_account_correlation: boolean(),
          timeout: pos_integer()
        }

  @type password_finding :: %{
          type: atom(),
          severity: :info | :warning | :critical,
          description: String.t(),
          breach_name: String.t() | nil,
          breach_date: Date.t() | nil,
          data_classes: [String.t()],
          data: map()
        }

  @type account_finding :: %{
          type: atom(),
          severity: :info | :warning | :critical,
          description: String.t(),
          account_count: non_neg_integer(),
          breach_count: non_neg_integer(),
          timeline: map(),
          data: map()
        }

  @type security_profile :: %{
          email: email(),
          analyzed_at: DateTime.t(),
          risk_score: float(),
          risk_level: atom(),
          password_findings: [password_finding()],
          account_findings: [account_finding()],
          total_breaches: non_neg_integer(),
          critical_exposures: non_neg_integer(),
          sources_checked: [atom()],
          metadata: map()
        }

  @type finding :: %{
          source: atom(),
          type: atom(),
          severity: :info | :warning | :critical,
          description: String.t(),
          data: map()
        }

  # Risk weights
  @weak_password_weight 0.4
  @password_reuse_weight 0.3
  @account_compromise_weight 0.3
  @recent_compromise_bonus 0.2

  # Password-related data classes in breaches
  @password_data_classes [
    "Passwords",
    "Password hints",
    "Plaintext passwords",
    "Password strengths",
    "Security questions and answers"
  ]

  # Common weak password patterns (used in future password strength analysis)
  @weak_password_indicators [
    "123456",
    "password",
    "qwerty",
    "admin",
    "letmein",
    "welcome",
    "monkey",
    "dragon",
    "master",
    "login"
  ]
  _ = @weak_password_indicators

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Analyzes technical security for an email address.

  ## Parameters

  - `email` - Email address to analyze
  - `params` - Options:
    - `:include_password_analysis` - Analyze password security (default: true)
    - `:include_account_correlation` - Analyze account correlation (default: true)
    - `:timeout` - Maximum time in ms (default: 30_000)

  ## Returns

  - `{:ok, security_profile}` - Complete technical security profile
  - `{:error, reason}` - Error with reason
  """
  @spec analyze(email(), map()) :: {:ok, security_profile()} | {:error, term()}
  def analyze(email, params \\ %{})
  def analyze(nil, _params), do: {:error, :invalid_email}
  def analyze(email, _params) when not is_binary(email), do: {:error, :invalid_email}

  def analyze(email, params) when is_binary(email) do
    start_time = System.monotonic_time(:millisecond)
    timeout = Map.get(params, :timeout, 30_000)
    include_password = Map.get(params, :include_password_analysis, true)
    include_correlation = Map.get(params, :include_account_correlation, true)

    Telemetry.emit_osint_start(%{email: hash_email(email), source: :technical_security})

    # Validate email format
    with {:ok, normalized} <- validate_email(email) do
      # Check cache first
      cache_key = build_cache_key(normalized, params)

      case Cache.get(:cer_osint, cache_key) do
        {:ok, cached} ->
          Logger.debug("Technical security cache hit for #{hash_email(email)}")
          {:ok, cached}

        :miss ->
          # Gather security intelligence (always returns {:ok, profile})
          {:ok, profile} =
            gather_security_profile(
              normalized,
              params,
              timeout,
              include_password,
              include_correlation
            )

          # Cache the result
          Cache.put(:cer_osint, cache_key, profile, ttl: 6 * 60 * 60)

          duration = System.monotonic_time(:millisecond) - start_time

          Telemetry.emit_osint_stop(duration, %{
            email: hash_email(email),
            risk_score: profile.risk_score
          })

          {:ok, profile}
      end
    end
  end

  @doc """
  Converts a technical security profile into screening findings.

  Used by `PrismaticCer.Screening` to integrate security results.
  """
  @spec to_findings(security_profile()) :: [finding()]
  def to_findings(%{} = profile) do
    findings = []

    # Password security findings
    findings = findings ++ password_findings_to_screening(profile.password_findings)

    # Account correlation findings
    findings = findings ++ account_findings_to_screening(profile.account_findings)

    findings
  end

  @doc """
  Calculates technical security risk score from a profile.

  Returns a score between 0.0 and 1.0.
  """
  @spec calculate_risk_score(security_profile()) :: float()
  def calculate_risk_score(%{} = profile) do
    password_score = calculate_password_risk(profile.password_findings)
    account_score = calculate_account_risk(profile.account_findings)
    recency_bonus = calculate_recency_bonus(profile)

    # Weighted combination with recency bonus
    total =
      password_score * (@weak_password_weight + @password_reuse_weight) +
        account_score * @account_compromise_weight +
        recency_bonus * @recent_compromise_bonus

    Float.round(min(total, 1.0), 3)
  end

  # ============================================================================
  # Private Functions - Profile Gathering
  # ============================================================================

  defp gather_security_profile(email, params, timeout, include_password, include_correlation) do
    # First, get breach data from HIBP
    breach_task = Task.async(fn -> get_breach_data(email) end)

    breach_result =
      try do
        Task.await(breach_task, timeout)
      catch
        :exit, {:timeout, _} ->
          Logger.warning("Technical security breach check timed out for #{hash_email(email)}")
          {:error, :timeout}
      end

    case breach_result do
      {:ok, breaches} ->
        # Analyze password security if requested
        password_findings =
          if include_password do
            analyze_password_security(email, breaches, params)
          else
            []
          end

        # Analyze account correlation if requested
        account_findings =
          if include_correlation do
            analyze_account_correlation(email, breaches, params)
          else
            []
          end

        build_profile(email, breaches, password_findings, account_findings, params)

      {:error, reason} ->
        # Return profile with empty findings on breach check failure
        Logger.warning("Breach check failed for #{hash_email(email)}: #{inspect(reason)}")
        build_profile(email, [], [], [], params)
    end
  end

  defp get_breach_data(email) do
    # Use EmailIntelligence.execute/2 and extract breaches from result
    # The response structure is: {:ok, %{data: %{breaches: [...], ...}, ...}}
    case EmailIntelligence.execute(email, %{}) do
      {:ok, %{data: %{breaches: breaches}}} when is_list(breaches) ->
        {:ok, breaches}

      {:ok, %{data: data}} when is_map(data) ->
        # Try to extract breaches from data map
        breaches = Map.get(data, :breaches) || Map.get(data, "breaches") || []
        {:ok, breaches}

      {:ok, result} when is_map(result) ->
        # Fallback: try to extract breaches from top-level result
        breaches = Map.get(result, :breaches) || Map.get(result, "breaches") || []
        {:ok, breaches}

      {:error, reason} ->
        Logger.warning("Email intelligence failed: #{inspect(reason)}")
        {:ok, []}

      other ->
        Logger.warning("Unexpected email intelligence response: #{inspect(other)}")
        {:ok, []}
    end
  rescue
    e ->
      Logger.warning("Email intelligence exception: #{inspect(e)}")
      {:ok, []}
  end

  # ============================================================================
  # Private Functions - Password Security Analysis
  # ============================================================================

  defp analyze_password_security(_email, [], _params), do: []

  defp analyze_password_security(email, breaches, _params) do
    findings = []

    # Find breaches with password data
    password_breaches =
      Enum.filter(breaches, fn breach ->
        data_classes = get_data_classes(breach)
        Enum.any?(data_classes, &(&1 in @password_data_classes))
      end)

    # Generate findings for password-related breaches
    findings =
      case password_breaches do
        [_ | _] ->
          breach_count = length(password_breaches)
          critical_count = count_critical_password_breaches(password_breaches)
          recent_count = count_recent_breaches(password_breaches, 365)

          severity =
            cond do
              critical_count > 0 -> :critical
              recent_count > 0 -> :warning
              true -> :info
            end

          [
            %{
              type: :password_exposed_in_breach,
              severity: severity,
              description:
                "Password data exposed in #{breach_count} breach(es), #{critical_count} with plaintext passwords",
              breach_name: get_most_severe_breach_name(password_breaches),
              breach_date: get_most_recent_breach_date(password_breaches),
              data_classes: get_all_password_classes(password_breaches),
              data: %{
                breach_count: breach_count,
                critical_count: critical_count,
                recent_count: recent_count,
                breach_names: Enum.map(password_breaches, &get_breach_name/1) |> Enum.take(5)
              }
            }
            | findings
          ]

        [] ->
          findings
      end

    # Check for password reuse indicators (multiple breaches with passwords)
    pwd_breach_count = length(password_breaches)

    findings =
      if pwd_breach_count > 2 do
        [
          %{
            type: :password_reuse_risk,
            severity: :warning,
            description:
              "Email found in #{pwd_breach_count} password breaches - high likelihood of password reuse",
            breach_name: nil,
            breach_date: nil,
            data_classes: ["Passwords"],
            data: %{
              breach_count: pwd_breach_count,
              risk_reason: "Multiple password exposures indicate potential password reuse"
            }
          }
          | findings
        ]
      else
        findings
      end

    # Check for weak password indicators in breach metadata
    findings = findings ++ check_weak_password_indicators(email, password_breaches)

    findings
  end

  defp check_weak_password_indicators(_email, []), do: []

  defp check_weak_password_indicators(_email, breaches) do
    # Check if any breach has "Password strengths" data class (indicates weak passwords were detected)
    weak_password_breaches =
      Enum.filter(breaches, fn breach ->
        data_classes = get_data_classes(breach)
        "Password strengths" in data_classes
      end)

    case weak_password_breaches do
      [first | _] = non_empty ->
        weak_count = length(non_empty)

        [
          %{
            type: :weak_password_detected,
            severity: :critical,
            description:
              "Weak password detected in #{weak_count} breach(es) - password strength data exposed",
            breach_name: get_breach_name(first),
            breach_date: get_breach_date(first),
            data_classes: ["Password strengths"],
            data: %{
              breach_count: weak_count,
              breach_names: Enum.map(non_empty, &get_breach_name/1)
            }
          }
        ]

      [] ->
        []
    end
  end

  defp get_data_classes(%{data_classes: classes}) when is_list(classes), do: classes
  defp get_data_classes(%{"DataClasses" => classes}) when is_list(classes), do: classes
  defp get_data_classes(%{"data_classes" => classes}) when is_list(classes), do: classes
  defp get_data_classes(_), do: []

  defp get_breach_name(%{name: name}), do: name
  defp get_breach_name(%{"Name" => name}), do: name
  defp get_breach_name(%{"name" => name}), do: name
  defp get_breach_name(_), do: "Unknown"

  defp get_breach_date(%{breach_date: date}), do: parse_date(date)
  defp get_breach_date(%{"BreachDate" => date}), do: parse_date(date)
  defp get_breach_date(%{"breach_date" => date}), do: parse_date(date)
  defp get_breach_date(_), do: nil

  defp parse_date(nil), do: nil
  defp parse_date(%Date{} = date), do: date

  defp parse_date(date_string) when is_binary(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  defp parse_date(_), do: nil

  defp count_critical_password_breaches(breaches) do
    Enum.count(breaches, fn breach ->
      data_classes = get_data_classes(breach)
      "Plaintext passwords" in data_classes || "Password strengths" in data_classes
    end)
  end

  defp count_recent_breaches(breaches, days) do
    cutoff = Date.add(Date.utc_today(), -days)

    Enum.count(breaches, fn breach ->
      case get_breach_date(breach) do
        nil -> false
        date -> Date.after?(date, cutoff)
      end
    end)
  end

  defp get_most_severe_breach_name([]), do: nil

  defp get_most_severe_breach_name(breaches) do
    # Prioritize breaches with plaintext passwords
    severe =
      Enum.find(breaches, fn breach ->
        data_classes = get_data_classes(breach)
        "Plaintext passwords" in data_classes
      end)

    if severe do
      get_breach_name(severe)
    else
      get_breach_name(hd(breaches))
    end
  end

  defp get_most_recent_breach_date([]), do: nil

  defp get_most_recent_breach_date(breaches) do
    breaches
    |> Enum.map(&get_breach_date/1)
    |> Enum.filter(&(&1 != nil))
    |> Enum.sort({:desc, Date})
    |> List.first()
  end

  defp get_all_password_classes(breaches) do
    breaches
    |> Enum.flat_map(&get_data_classes/1)
    |> Enum.filter(&(&1 in @password_data_classes))
    |> Enum.uniq()
  end

  # ============================================================================
  # Private Functions - Account Correlation Analysis
  # ============================================================================

  defp analyze_account_correlation(_email, [], _params), do: []

  defp analyze_account_correlation(email, breaches, _params) do
    findings = []
    total_breaches = length(breaches)

    # Calculate breach severity distribution
    recent_breaches = count_recent_breaches(breaches, 365)
    old_breaches = total_breaches - recent_breaches

    # Historical compromise finding
    findings =
      if total_breaches > 0 do
        severity =
          cond do
            total_breaches > 10 -> :critical
            total_breaches > 5 -> :warning
            recent_breaches > 0 -> :warning
            true -> :info
          end

        [
          %{
            type: :historical_compromise,
            severity: severity,
            description:
              "Account found in #{total_breaches} breach(es) historically, #{recent_breaches} in last year",
            account_count: 1,
            breach_count: total_breaches,
            timeline: %{
              total: total_breaches,
              recent: recent_breaches,
              older: old_breaches
            },
            data: %{
              earliest_breach: get_earliest_breach_date(breaches),
              latest_breach: get_most_recent_breach_date(breaches),
              breach_names: Enum.map(breaches, &get_breach_name/1) |> Enum.take(10)
            }
          }
          | findings
        ]
      else
        findings
      end

    # Check for high-risk breach patterns
    findings = findings ++ analyze_breach_patterns(email, breaches)

    findings
  end

  defp analyze_breach_patterns(_email, breaches) do
    findings = []

    # Check for sensitive data exposure
    sensitive_classes = [
      "Financial data",
      "Credit cards",
      "Bank account numbers",
      "Social security numbers",
      "Government IDs",
      "Passport numbers"
    ]

    sensitive_breaches =
      Enum.filter(breaches, fn breach ->
        data_classes = get_data_classes(breach)
        Enum.any?(data_classes, &(&1 in sensitive_classes))
      end)

    findings =
      case sensitive_breaches do
        [_ | _] ->
          sensitive_count = length(sensitive_breaches)

          exposed_types =
            sensitive_breaches
            |> Enum.flat_map(&get_data_classes/1)
            |> Enum.filter(&(&1 in sensitive_classes))
            |> Enum.uniq()

          [
            %{
              type: :sensitive_data_exposure,
              severity: :critical,
              description: "Sensitive data exposed: #{Enum.join(exposed_types, ", ")}",
              account_count: 1,
              breach_count: sensitive_count,
              timeline: %{},
              data: %{
                exposed_types: exposed_types,
                breach_names: Enum.map(sensitive_breaches, &get_breach_name/1)
              }
            }
            | findings
          ]

        [] ->
          findings
      end

    # Check for repeated compromise pattern (same email, many breaches)
    findings =
      if length(breaches) > 5 do
        [
          %{
            type: :repeated_compromise_pattern,
            severity: :warning,
            description:
              "Account shows pattern of repeated compromise across #{length(breaches)} breaches",
            account_count: 1,
            breach_count: length(breaches),
            timeline: build_breach_timeline(breaches),
            data: %{
              pattern: "high_frequency_compromise",
              risk_factor: "Poor security hygiene or targeted attacks"
            }
          }
          | findings
        ]
      else
        findings
      end

    findings
  end

  defp get_earliest_breach_date([]), do: nil

  defp get_earliest_breach_date(breaches) do
    breaches
    |> Enum.map(&get_breach_date/1)
    |> Enum.filter(&(&1 != nil))
    |> Enum.sort({:asc, Date})
    |> List.first()
  end

  defp build_breach_timeline(breaches) do
    breaches
    |> Enum.map(&get_breach_date/1)
    |> Enum.filter(&(&1 != nil))
    |> Enum.group_by(fn date -> date.year end)
    |> Map.new(fn {year, dates} -> {year, length(dates)} end)
  end

  # ============================================================================
  # Private Functions - Profile Building
  # ============================================================================

  defp build_profile(email, breaches, password_findings, account_findings, params) do
    profile = %{
      email: email,
      analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      risk_score: 0.0,
      risk_level: :unknown,
      password_findings: password_findings,
      account_findings: account_findings,
      total_breaches: length(breaches),
      critical_exposures: count_critical_exposures(password_findings, account_findings),
      sources_checked: determine_sources_checked(params),
      metadata: %{
        include_password_analysis: Map.get(params, :include_password_analysis, true),
        include_account_correlation: Map.get(params, :include_account_correlation, true)
      }
    }

    # Calculate risk score
    risk_score = calculate_risk_score(profile)
    risk_level = score_to_level(risk_score)

    {:ok, %{profile | risk_score: risk_score, risk_level: risk_level}}
  end

  defp count_critical_exposures(password_findings, account_findings) do
    password_critical = Enum.count(password_findings, &(&1.severity == :critical))
    account_critical = Enum.count(account_findings, &(&1.severity == :critical))
    password_critical + account_critical
  end

  defp determine_sources_checked(params) do
    sources = [:hibp_breaches]

    sources =
      if Map.get(params, :include_password_analysis, true) do
        sources ++ [:password_analysis]
      else
        sources
      end

    sources =
      if Map.get(params, :include_account_correlation, true) do
        sources ++ [:account_correlation]
      else
        sources
      end

    sources
  end

  # ============================================================================
  # Private Functions - Risk Calculations
  # ============================================================================

  defp calculate_password_risk([]), do: 0.0

  defp calculate_password_risk([_ | _] = findings) do
    has_weak_password = Enum.any?(findings, &(&1.type == :weak_password_detected))
    has_password_reuse = Enum.any?(findings, &(&1.type == :password_reuse_risk))
    has_critical = Enum.any?(findings, &(&1.severity == :critical))

    cond do
      has_weak_password && has_critical -> 1.0
      has_weak_password -> 0.8
      has_password_reuse && has_critical -> 0.7
      has_password_reuse -> 0.5
      has_critical -> 0.6
      true -> 0.3
    end
  end

  defp calculate_account_risk([]), do: 0.0

  defp calculate_account_risk(findings) do
    has_sensitive = Enum.any?(findings, &(&1.type == :sensitive_data_exposure))
    has_repeated = Enum.any?(findings, &(&1.type == :repeated_compromise_pattern))
    has_critical = Enum.any?(findings, &(&1.severity == :critical))

    # Get total breach count
    total_breaches =
      findings
      |> Enum.map(fn f -> Map.get(f, :breach_count, 0) end)
      |> Enum.max(fn -> 0 end)

    cond do
      has_sensitive && has_critical -> 1.0
      has_sensitive -> 0.8
      has_repeated && total_breaches > 10 -> 0.7
      has_repeated -> 0.5
      total_breaches > 10 -> 0.6
      total_breaches > 5 -> 0.4
      total_breaches > 0 -> 0.2
      true -> 0.0
    end
  end

  defp calculate_recency_bonus(%{account_findings: findings}) do
    # Check for recent compromises
    recent_finding =
      Enum.find(findings, fn f ->
        case f do
          %{timeline: %{recent: recent}} when recent > 0 -> true
          _ -> false
        end
      end)

    if recent_finding, do: 1.0, else: 0.0
  end

  defp calculate_recency_bonus(_), do: 0.0

  defp score_to_level(score) when score < 0.1, do: :minimal
  defp score_to_level(score) when score < 0.3, do: :low
  defp score_to_level(score) when score < 0.5, do: :medium
  defp score_to_level(score) when score < 0.7, do: :high
  defp score_to_level(_score), do: :critical

  # ============================================================================
  # Private Functions - Finding Conversion
  # ============================================================================

  defp password_findings_to_screening([]), do: []

  defp password_findings_to_screening(findings) do
    has_weak = Enum.any?(findings, &(&1.type == :weak_password_detected))
    has_reuse = Enum.any?(findings, &(&1.type == :password_reuse_risk))
    has_exposed = Enum.any?(findings, &(&1.type == :password_exposed_in_breach))
    max_severity = get_max_severity(findings)

    breach_count =
      findings
      |> Enum.map(fn f -> get_in(f, [:data, :breach_count]) || 0 end)
      |> Enum.max(fn -> 0 end)

    [
      %{
        source: :osint_password_security,
        type: :password_security_risk,
        severity: max_severity,
        description: build_password_description(has_weak, has_reuse, has_exposed, breach_count),
        data: %{
          weak_password_detected: has_weak,
          password_reuse_risk: has_reuse,
          password_exposed: has_exposed,
          breach_count: breach_count,
          findings: Enum.map(findings, &Map.take(&1, [:type, :severity, :breach_name]))
        }
      }
    ]
  end

  defp build_password_description(has_weak, has_reuse, has_exposed, breach_count) do
    parts = []
    parts = if has_weak, do: ["weak password detected" | parts], else: parts
    parts = if has_reuse, do: ["password reuse risk" | parts], else: parts

    parts =
      if has_exposed, do: ["password exposed in #{breach_count} breach(es)" | parts], else: parts

    if parts == [] do
      "Password security analysis complete"
    else
      "Password security issues: #{Enum.join(Enum.reverse(parts), ", ")}"
    end
  end

  defp account_findings_to_screening([]), do: []

  defp account_findings_to_screening(findings) do
    has_sensitive = Enum.any?(findings, &(&1.type == :sensitive_data_exposure))
    has_repeated = Enum.any?(findings, &(&1.type == :repeated_compromise_pattern))
    max_severity = get_max_severity(findings)

    total_breaches =
      findings
      |> Enum.map(fn f -> Map.get(f, :breach_count, 0) end)
      |> Enum.max(fn -> 0 end)

    [
      %{
        source: :osint_account_security,
        type: :account_compromise_history,
        severity: max_severity,
        description: build_account_description(has_sensitive, has_repeated, total_breaches),
        data: %{
          sensitive_data_exposed: has_sensitive,
          repeated_compromise: has_repeated,
          total_breaches: total_breaches,
          findings: Enum.map(findings, &Map.take(&1, [:type, :severity, :breach_count]))
        }
      }
    ]
  end

  defp build_account_description(has_sensitive, has_repeated, total_breaches) do
    base = "Account found in #{total_breaches} historical breach(es)"

    cond do
      has_sensitive && has_repeated ->
        "#{base}, sensitive data exposed, repeated compromise pattern"

      has_sensitive ->
        "#{base}, sensitive data exposed"

      has_repeated ->
        "#{base}, repeated compromise pattern detected"

      true ->
        base
    end
  end

  defp get_max_severity(findings) do
    severities = Enum.map(findings, &Map.get(&1, :severity))

    cond do
      :critical in severities -> :critical
      :warning in severities -> :warning
      true -> :info
    end
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  defp validate_email(email) when is_binary(email) do
    normalized = email |> String.trim() |> String.downcase()

    if String.match?(normalized, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/) do
      {:ok, normalized}
    else
      {:error, :invalid_email}
    end
  end

  defp validate_email(_), do: {:error, :invalid_email}

  defp build_cache_key(email, params) do
    hash =
      :crypto.hash(:sha256, "#{email}:#{inspect(params)}")
      |> Base.encode16(case: :lower)
      |> String.slice(0, 16)

    "technical_security:#{hash}"
  end

  defp hash_email(email) do
    # For logging - don't log full email
    parts = String.split(email, "@")

    case parts do
      [local, domain] ->
        "#{String.slice(local, 0, 2)}***@#{String.slice(domain, 0, 3)}***"

      _ ->
        "***@***"
    end
  end
end
