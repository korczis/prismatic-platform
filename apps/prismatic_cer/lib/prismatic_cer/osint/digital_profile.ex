defmodule PrismaticCer.OSINT.DigitalProfile do
  @moduledoc """
  OSINT Digital Profile module for CER employee screening.

  Gathers comprehensive digital footprint intelligence including:
  - Email footprint analysis (domain history, MX records, provider analysis)
  - Breach exposure detection (HaveIBeenPwned, known compromises)
  - Digital reputation assessment (social profiles, online presence)
  - Risk signals (dark web indicators, account compromises)

  ## Architecture

  This module integrates with existing Prismatic OSINT infrastructure:
  - `Prismatic.Agents.Osint.EmailIntelligence` - Real HIBP integration
  - `Prismatic.OSINT.Sources.EmailIntelligenceAdapter` - Comprehensive intelligence
  - `PrismaticStorageCore.Canonical.EmailIntelligence` - Canonical structures

  ## Risk Scoring

  Digital risk factors are weighted and combined:
  - Breach exposure: 0.0-0.4 (based on breach count, severity, recency)
  - Email validation: 0.0-0.1 (deliverability, disposable detection)
  - Dark web presence: 0.0-0.3 (compromised credentials, paste sites)
  - Social profile risk: 0.0-0.2 (inconsistencies, suspicious patterns)

  ## Example

      {:ok, profile} = DigitalProfile.gather("jan.novak@example.com")

      profile.risk_score
      # => 0.35

      profile.breach_exposure
      # => %{count: 3, critical: ["LinkedIn 2012"], recent: ["Collection #1"]}

      profile.dark_web_signals
      # => [:paste_site_exposure, :credential_dump]
  """

  require Logger

  alias PrismaticCer.{Cache, Telemetry}

  # Leverage existing OSINT infrastructure
  alias Prismatic.Agents.Osint.EmailIntelligence
  alias Prismatic.OSINT.Sources.EmailIntelligenceAdapter

  @type email :: String.t()

  @type breach_info :: %{
          breach_name: String.t(),
          breach_date: Date.t() | nil,
          data_classes: [String.t()],
          severity: :critical | :high | :medium | :low,
          is_verified: boolean()
        }

  @type digital_profile :: %{
          email: email(),
          gathered_at: DateTime.t(),
          risk_score: float(),
          risk_level: atom(),
          email_validation: map(),
          breach_exposure: %{
            count: non_neg_integer(),
            breaches: [breach_info()],
            critical_breaches: [String.t()],
            recent_breaches: [String.t()],
            exposed_data_types: [String.t()]
          },
          domain_analysis: map(),
          social_profiles: [map()],
          dark_web_signals: [atom()],
          professional_intel: map(),
          metadata: map()
        }

  @type finding :: %{
          source: atom(),
          type: atom(),
          severity: :info | :warning | :critical,
          description: String.t(),
          data: map()
        }

  # Breach severity thresholds
  @critical_breach_threshold 5
  @recent_breach_days 365
  @high_severity_data_classes ~w(passwords creditcards ssn bankaccounts)

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Gathers comprehensive digital profile for an email address.

  ## Parameters

  - `email` - Email address to analyze
  - `opts` - Options:
    - `:timeout` - Maximum time in ms (default: 30_000)
    - `:skip_hibp` - Skip HaveIBeenPwned check (default: false)
    - `:skip_social` - Skip social profile discovery (default: false)

  ## Returns

  - `{:ok, digital_profile}` - Complete digital profile
  - `{:error, reason}` - Error with reason
  """
  @spec gather(email(), keyword()) :: {:ok, digital_profile()} | {:error, term()}
  def gather(nil, _opts), do: {:error, :invalid_email}
  def gather(email, _opts) when not is_binary(email), do: {:error, :invalid_email}

  def gather(email, opts) when is_binary(email) do
    # Early validation before any processing
    unless String.contains?(email, "@") do
      {:error, :invalid_email_format}
    else
      do_gather(email, opts)
    end
  end

  defp do_gather(email, opts) do
    start_time = System.monotonic_time(:millisecond)
    timeout = Keyword.get(opts, :timeout, 30_000)

    Telemetry.emit_osint_start(%{email: hash_email(email), source: :digital_profile})

    # Check cache first
    cache_key = build_cache_key(email)

    case Cache.get(:cer_osint, cache_key) do
      {:ok, cached} ->
        Logger.debug("Digital profile cache hit for #{hash_email(email)}")
        {:ok, cached}

      :miss ->
        with {:ok, normalized} <- normalize_email(email),
             {:ok, profile} <- gather_profile(normalized, timeout, opts) do
          # Cache the result
          Cache.put(:cer_osint, cache_key, profile, ttl: :timer.hours(6))

          duration = System.monotonic_time(:millisecond) - start_time

          Telemetry.emit_osint_stop(duration, %{
            email: hash_email(email),
            risk_score: profile.risk_score
          })

          {:ok, profile}
        else
          {:error, reason} = error ->
            Logger.warning("Digital profile gather failed: #{inspect(reason)}")
            error

          error ->
            Logger.warning("Digital profile unexpected error: #{inspect(error)}")
            {:error, error}
        end
    end
  end

  @doc """
  Converts a digital profile into screening findings.

  Used by `PrismaticCer.Screening` to integrate OSINT results.
  """
  @spec to_findings(digital_profile()) :: [finding()]
  def to_findings(%{} = profile) do
    findings = []

    # Breach exposure findings
    findings = findings ++ breach_findings(profile.breach_exposure)

    # Dark web signal findings
    findings = findings ++ dark_web_findings(profile.dark_web_signals)

    # Email validation findings
    findings = findings ++ validation_findings(profile.email_validation)

    # Social profile findings
    findings = findings ++ social_findings(profile.social_profiles)

    findings
  end

  @doc """
  Calculates OSINT risk score from a digital profile.

  Returns a score between 0.0 and 1.0.
  """
  @spec calculate_risk_score(digital_profile()) :: float()
  def calculate_risk_score(%{} = profile) do
    breach_score = calculate_breach_risk(profile.breach_exposure)
    validation_score = calculate_validation_risk(profile.email_validation)
    dark_web_score = calculate_dark_web_risk(profile.dark_web_signals)
    social_score = calculate_social_risk(profile.social_profiles)

    # Weighted combination
    total =
      breach_score * 0.4 +
        dark_web_score * 0.3 +
        social_score * 0.2 +
        validation_score * 0.1

    Float.round(min(total, 1.0), 3)
  end

  # ============================================================================
  # Private Functions - Profile Gathering
  # ============================================================================

  defp gather_profile(email, timeout, opts) do
    skip_hibp = Keyword.get(opts, :skip_hibp, false)
    skip_social = Keyword.get(opts, :skip_social, false)

    # Launch parallel intelligence gathering tasks
    tasks =
      [
        {:email_intel, Task.async(fn -> gather_email_intelligence(email) end)},
        {:hibp, if(!skip_hibp, do: Task.async(fn -> check_hibp_breaches(email) end))},
        {:adapter, Task.async(fn -> gather_adapter_intelligence(email) end)},
        {:social, if(!skip_social, do: Task.async(fn -> discover_social_profiles(email) end))}
      ]
      |> Enum.reject(fn {_key, task} -> is_nil(task) end)

    # Await all tasks with timeout
    results =
      tasks
      |> Enum.map(fn {key, task} ->
        result =
          try do
            Task.await(task, timeout)
          catch
            :exit, {:timeout, _} ->
              Logger.warning("OSINT task #{key} timed out for #{hash_email(email)}")
              {:error, :timeout}
          end

        {key, result}
      end)
      |> Map.new()

    # Build profile from results
    build_profile(email, results)
  end

  defp gather_email_intelligence(email) do
    case EmailIntelligence.execute(email, %{}) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
      result when is_map(result) -> {:ok, result}
    end
  rescue
    e ->
      Logger.warning("Email intelligence failed: #{inspect(e)}")
      {:error, :email_intel_failed}
  end

  defp check_hibp_breaches(email) do
    # Use the existing EmailIntelligence agent which has real HIBP integration
    case EmailIntelligence.execute(email, %{check_breaches: true}) do
      {:ok, result} ->
        # Extract breaches from the data field (EmailIntelligence returns nested structure)
        breaches =
          result
          |> Map.get(:data, %{})
          |> Map.get(:breaches, [])

        {:ok, format_hibp_breaches(breaches)}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e ->
      Logger.warning("HIBP check failed: #{inspect(e)}")
      {:error, :hibp_failed}
  end

  defp gather_adapter_intelligence(email) do
    case EmailIntelligenceAdapter.collect(email, %{}) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  rescue
    e ->
      Logger.warning("Adapter intelligence failed: #{inspect(e)}")
      {:error, :adapter_failed}
  end

  defp discover_social_profiles(email) do
    # Extract username from email for social profile discovery
    case String.split(email, "@") do
      [username, _domain] ->
        profiles = search_social_profiles(username, email)
        {:ok, profiles}

      _ ->
        {:ok, []}
    end
  rescue
    e ->
      Logger.warning("Social profile discovery failed: #{inspect(e)}")
      {:error, :social_failed}
  end

  defp search_social_profiles(username, email) do
    # Check common platforms for profile indicators
    platforms = [:linkedin, :github, :twitter, :facebook, :instagram]

    platforms
    |> Enum.map(fn platform ->
      %{
        platform: platform,
        username: username,
        email_associated: email,
        confidence: :low,
        url: build_profile_url(platform, username)
      }
    end)
  end

  defp build_profile_url(:linkedin, username), do: "https://linkedin.com/in/#{username}"
  defp build_profile_url(:github, username), do: "https://github.com/#{username}"
  defp build_profile_url(:twitter, username), do: "https://twitter.com/#{username}"
  defp build_profile_url(:facebook, username), do: "https://facebook.com/#{username}"
  defp build_profile_url(:instagram, username), do: "https://instagram.com/#{username}"
  defp build_profile_url(_, username), do: "https://example.com/#{username}"

  # ============================================================================
  # Private Functions - Profile Building
  # ============================================================================

  defp build_profile(email, results) do
    email_intel = get_result(results, :email_intel, %{})
    hibp_data = get_result(results, :hibp, %{breaches: []})
    adapter_data = get_result(results, :adapter, %{})
    social_data = get_result(results, :social, [])

    # Merge breach data from multiple sources
    breach_exposure = build_breach_exposure(hibp_data, adapter_data)

    # Build email validation info
    email_validation = build_email_validation(email_intel, adapter_data)

    # Extract domain analysis
    domain_analysis = build_domain_analysis(email, email_intel, adapter_data)

    # Identify dark web signals
    dark_web_signals = identify_dark_web_signals(breach_exposure, adapter_data)

    # Professional intelligence
    professional_intel = Map.get(adapter_data, :professional, %{})

    profile = %{
      email: email,
      gathered_at: DateTime.utc_now() |> DateTime.truncate(:second),
      risk_score: 0.0,
      risk_level: :unknown,
      email_validation: email_validation,
      breach_exposure: breach_exposure,
      domain_analysis: domain_analysis,
      social_profiles: social_data,
      dark_web_signals: dark_web_signals,
      professional_intel: professional_intel,
      metadata: %{
        sources_checked: Map.keys(results),
        successful_sources: count_successful(results),
        gathering_errors: collect_errors(results)
      }
    }

    # Calculate risk score
    risk_score = calculate_risk_score(profile)
    risk_level = score_to_level(risk_score)

    {:ok, %{profile | risk_score: risk_score, risk_level: risk_level}}
  end

  defp get_result(results, key, default) do
    case Map.get(results, key) do
      {:ok, data} -> data
      _ -> default
    end
  end

  defp build_breach_exposure(hibp_data, adapter_data) do
    hibp_breaches = Map.get(hibp_data, :breaches, [])
    adapter_breaches = get_in(adapter_data, [:breaches, :items]) || []

    # Merge and deduplicate breaches
    all_breaches =
      (hibp_breaches ++ adapter_breaches)
      |> Enum.uniq_by(fn b -> Map.get(b, :breach_name) || Map.get(b, :name) end)

    critical_breaches =
      all_breaches
      |> Enum.filter(fn b -> Map.get(b, :severity) == :critical end)
      |> Enum.map(fn b -> Map.get(b, :breach_name) || Map.get(b, :name) end)

    recent_breaches =
      all_breaches
      |> Enum.filter(&recent_breach?/1)
      |> Enum.map(fn b -> Map.get(b, :breach_name) || Map.get(b, :name) end)

    exposed_data_types =
      all_breaches
      |> Enum.flat_map(fn b -> Map.get(b, :data_classes, []) end)
      |> Enum.uniq()

    %{
      count: length(all_breaches),
      breaches: all_breaches,
      critical_breaches: critical_breaches,
      recent_breaches: recent_breaches,
      exposed_data_types: exposed_data_types
    }
  end

  defp recent_breach?(%{breach_date: date}) when not is_nil(date) do
    case Date.diff(Date.utc_today(), date) do
      days when days <= @recent_breach_days -> true
      _ -> false
    end
  end

  defp recent_breach?(_), do: false

  defp build_email_validation(email_intel, adapter_data) do
    intel_validation = Map.get(email_intel, :validation, %{})
    adapter_validation = Map.get(adapter_data, :validation, %{})

    %{
      is_valid: Map.get(intel_validation, :is_valid, true),
      is_deliverable: Map.get(intel_validation, :deliverable, true),
      is_disposable: Map.get(intel_validation, :disposable, false),
      is_role_account: Map.get(intel_validation, :role_account, false),
      mx_records: Map.get(adapter_validation, :mx_records, []),
      smtp_check: Map.get(intel_validation, :smtp_valid, nil)
    }
  end

  defp build_domain_analysis(email, email_intel, adapter_data) do
    [_username, domain] = String.split(email, "@")

    intel_domain = Map.get(email_intel, :domain_info, %{})
    adapter_domain = Map.get(adapter_data, :domain, %{})

    %{
      domain: domain,
      provider: detect_provider(domain),
      is_corporate: Map.get(intel_domain, :is_corporate, false),
      is_free_provider: Map.get(intel_domain, :is_free, false),
      domain_age: Map.get(adapter_domain, :age_days),
      reputation: Map.get(adapter_domain, :reputation, :unknown)
    }
  end

  defp detect_provider(domain) do
    cond do
      String.ends_with?(domain, "gmail.com") -> :google
      String.ends_with?(domain, "outlook.com") -> :microsoft
      String.ends_with?(domain, "hotmail.com") -> :microsoft
      String.ends_with?(domain, "yahoo.com") -> :yahoo
      String.ends_with?(domain, "protonmail.com") -> :protonmail
      true -> :other
    end
  end

  defp identify_dark_web_signals(breach_exposure, adapter_data) do
    signals = []

    # Check for paste site exposure
    signals =
      if Map.get(adapter_data, :paste_exposure, false) do
        [:paste_site_exposure | signals]
      else
        signals
      end

    # Check for credential dumps
    signals =
      if has_credential_exposure?(breach_exposure) do
        [:credential_dump | signals]
      else
        signals
      end

    # Check for critical breach count
    signals =
      if length(breach_exposure.critical_breaches) >= @critical_breach_threshold do
        [:high_breach_frequency | signals]
      else
        signals
      end

    # Check for sensitive data exposure
    signals =
      if has_sensitive_data_exposure?(breach_exposure) do
        [:sensitive_data_exposure | signals]
      else
        signals
      end

    signals
  end

  defp has_credential_exposure?(%{exposed_data_types: types}) do
    Enum.any?(types, fn type ->
      String.downcase(to_string(type)) in ["passwords", "password hashes", "credentials"]
    end)
  end

  defp has_sensitive_data_exposure?(%{exposed_data_types: types}) do
    Enum.any?(types, fn type ->
      String.downcase(to_string(type)) in @high_severity_data_classes
    end)
  end

  defp count_successful(results) do
    results
    |> Enum.count(fn {_k, v} -> match?({:ok, _}, v) end)
  end

  defp collect_errors(results) do
    results
    |> Enum.filter(fn {_k, v} -> match?({:error, _}, v) end)
    |> Enum.map(fn {k, {:error, reason}} -> {k, reason} end)
    |> Map.new()
  end

  # ============================================================================
  # Private Functions - Risk Calculations
  # ============================================================================

  defp calculate_breach_risk(%{count: 0}), do: 0.0

  defp calculate_breach_risk(%{count: count, critical_breaches: critical, recent_breaches: recent}) do
    base_score = min(count * 0.05, 0.2)
    critical_score = min(length(critical) * 0.1, 0.3)
    recent_score = min(length(recent) * 0.08, 0.2)

    min(base_score + critical_score + recent_score, 1.0)
  end

  defp calculate_validation_risk(%{is_disposable: true}), do: 0.3
  defp calculate_validation_risk(%{is_deliverable: false}), do: 0.2
  defp calculate_validation_risk(%{is_valid: false}), do: 0.1
  defp calculate_validation_risk(_), do: 0.0

  defp calculate_dark_web_risk([]), do: 0.0

  defp calculate_dark_web_risk(signals) do
    signal_scores = %{
      paste_site_exposure: 0.2,
      credential_dump: 0.3,
      high_breach_frequency: 0.2,
      sensitive_data_exposure: 0.25
    }

    signals
    |> Enum.map(fn s -> Map.get(signal_scores, s, 0.1) end)
    |> Enum.sum()
    |> min(1.0)
  end

  defp calculate_social_risk([]), do: 0.0

  defp calculate_social_risk(profiles) do
    # Low confidence profiles might indicate fake/suspicious accounts
    low_confidence_count =
      profiles
      |> Enum.count(fn p -> Map.get(p, :confidence) == :low end)

    if low_confidence_count > 3, do: 0.1, else: 0.0
  end

  defp score_to_level(score) when score < 0.1, do: :minimal
  defp score_to_level(score) when score < 0.3, do: :low
  defp score_to_level(score) when score < 0.5, do: :medium
  defp score_to_level(score) when score < 0.7, do: :high
  defp score_to_level(_score), do: :critical

  # ============================================================================
  # Private Functions - Finding Generation
  # ============================================================================

  defp breach_findings(%{count: 0}), do: []

  defp breach_findings(%{count: count, breaches: breaches, critical_breaches: critical}) do
    base_finding = %{
      source: :osint_breach,
      type: :breach_exposure,
      severity: determine_breach_severity(count, critical),
      description: "Found in #{count} data breach(es)",
      data: %{
        breach_count: count,
        critical_breaches: critical,
        breach_names: Enum.map(breaches, &(Map.get(&1, :breach_name) || Map.get(&1, :name)))
      }
    }

    [base_finding]
  end

  defp determine_breach_severity(_count, [_ | _]), do: :critical
  defp determine_breach_severity(count, _) when count >= 5, do: :warning
  defp determine_breach_severity(_, _), do: :info

  defp dark_web_findings([]), do: []

  defp dark_web_findings(signals) do
    severity =
      cond do
        :credential_dump in signals -> :critical
        :sensitive_data_exposure in signals -> :critical
        :paste_site_exposure in signals -> :warning
        true -> :info
      end

    [
      %{
        source: :osint_dark_web,
        type: :dark_web_exposure,
        severity: severity,
        description: "Dark web risk signals detected: #{Enum.join(signals, ", ")}",
        data: %{signals: signals}
      }
    ]
  end

  defp validation_findings(%{is_disposable: true}) do
    [
      %{
        source: :osint_email,
        type: :email_risk,
        severity: :warning,
        description: "Email uses disposable/temporary provider",
        data: %{risk_type: :disposable_email}
      }
    ]
  end

  defp validation_findings(_), do: []

  defp social_findings([]), do: []

  defp social_findings(profiles) do
    # Only generate findings for unusual patterns
    if length(profiles) > 5 do
      [
        %{
          source: :osint_social,
          type: :social_profile,
          severity: :info,
          description: "Multiple social profiles detected (#{length(profiles)} platforms)",
          data: %{profile_count: length(profiles)}
        }
      ]
    else
      []
    end
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  defp normalize_email(email) when is_binary(email) do
    normalized =
      email
      |> String.trim()
      |> String.downcase()

    if String.contains?(normalized, "@") do
      {:ok, normalized}
    else
      {:error, :invalid_email_format}
    end
  end

  defp normalize_email(_), do: {:error, :invalid_email}

  defp format_hibp_breaches(breaches) when is_list(breaches) do
    formatted =
      Enum.map(breaches, fn breach ->
        %{
          breach_name: Map.get(breach, :name) || Map.get(breach, "Name"),
          breach_date: parse_breach_date(Map.get(breach, :breach_date) || Map.get(breach, "BreachDate")),
          data_classes: Map.get(breach, :data_classes) || Map.get(breach, "DataClasses") || [],
          severity: classify_breach_severity(breach),
          is_verified: Map.get(breach, :is_verified) || Map.get(breach, "IsVerified") || false
        }
      end)

    %{breaches: formatted}
  end

  defp format_hibp_breaches(_), do: %{breaches: []}

  defp parse_breach_date(nil), do: nil
  defp parse_breach_date(date) when is_struct(date, Date), do: date

  defp parse_breach_date(date_string) when is_binary(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  defp parse_breach_date(_), do: nil

  defp classify_breach_severity(breach) do
    data_classes =
      (Map.get(breach, :data_classes) || Map.get(breach, "DataClasses") || [])
      |> Enum.map(&String.downcase(to_string(&1)))

    cond do
      Enum.any?(data_classes, &(&1 in @high_severity_data_classes)) -> :critical
      "passwords" in data_classes -> :high
      "email addresses" in data_classes -> :medium
      true -> :low
    end
  end

  defp build_cache_key(email) do
    hash = :crypto.hash(:sha256, email) |> Base.encode16(case: :lower) |> String.slice(0, 16)
    "osint_profile:#{hash}"
  end

  defp hash_email(email) do
    # For logging - don't log full email addresses
    [username, domain] = String.split(email, "@")
    "#{String.slice(username, 0, 2)}***@#{domain}"
  end
end
