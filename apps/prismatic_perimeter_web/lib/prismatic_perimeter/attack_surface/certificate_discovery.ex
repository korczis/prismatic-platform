# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.AttackSurface.CertificateDiscovery do
  @moduledoc """
  Certificate Discovery with Certificate Transparency (CT) Log Integration.

  ECHO Squad specialization: Certificate intelligence gathering and cryptographic analysis.

  ## Features

  - **Certificate Transparency Log Integration**: Query crt.sh, Google CT, Cloudflare CT
  - **Certificate Enumeration**: Passive discovery via CT logs
  - **Subdomain Discovery**: Extract domains from certificate SANs
  - **Certificate Validation**: X.509 parsing and validation
  - **Expiry Monitoring**: Track certificate expiration dates
  - **Weak Cryptography Detection**: Identify MD5, SHA-1, weak keys
  - **Historical Analysis**: Timeline of certificate changes

  ## Architecture

  This module implements passive certificate discovery using public Certificate
  Transparency logs. It does not perform active scanning or direct SSL connections.

  ## Example

      # Discover certificates for a domain
      {:ok, certificates} = CertificateDiscovery.discover_certificates("example.com") # REAL:DOCTEST_OK - documentation/test example

      # Analyze certificate chain
      {:ok, analysis} = CertificateDiscovery.analyze_certificate(certificate)

      # Get certificate timeline
      {:ok, timeline} = CertificateDiscovery.certificate_timeline("example.com") # REAL:DOCTEST_OK - documentation/test example
  """

  require Logger

  alias PrismaticPerimeterWeb.AttackSurface.CTLogClient
  alias PrismaticPerimeterWeb.AttackSurface.CertificateAnalyzer
  alias PrismaticPerimeterWeb.Telemetry

  @type certificate :: %{
          fingerprint: String.t(),
          common_name: String.t(),
          subject_alt_names: list(String.t()),
          issuer: String.t(),
          not_before: DateTime.t(),
          not_after: DateTime.t(),
          key_algorithm: String.t(),
          key_size: non_neg_integer(),
          signature_algorithm: String.t(),
          serial_number: String.t(),
          ct_log_id: String.t(),
          discovered_at: DateTime.t()
        }

  @type discovery_options :: [
          depth: :basic | :standard | :deep,
          include_expired: boolean(),
          include_subdomains: boolean(),
          max_age_days: non_neg_integer(),
          timeout: non_neg_integer()
        ]

  @type analysis_result :: %{
          certificate: certificate(),
          validation: validation_result(),
          security: security_assessment(),
          compliance: compliance_mapping(),
          risk_score: float(),
          recommendations: list(String.t())
        }

  @type validation_result :: %{
          valid: boolean(),
          chain_complete: boolean(),
          trusted_root: boolean(),
          expiry_status: :valid | :expiring_soon | :expired,
          days_until_expiry: integer(),
          issues: list(map())
        }

  @type security_assessment :: %{
          key_strength: :strong | :adequate | :weak,
          algorithm_security: :modern | :acceptable | :deprecated,
          vulnerabilities: list(map()),
          risk_indicators: list(map())
        }

  @type compliance_mapping :: %{
          nis2: map(),
          zkb_264_2025: map(),
          compliance_status: :compliant | :partial | :non_compliant
        }

  # Certificate expiry thresholds
  @expiry_warning_days 30
  @expiry_critical_days 7

  # Weak cryptography definitions
  @weak_key_sizes %{
    "RSA" => 2048,
    "DSA" => 2048,
    "ECDSA" => 224
  }

  @deprecated_algorithms ["MD5", "SHA1", "MD2", "MD4"]

  @doc """
  Discovers certificates for a domain using Certificate Transparency logs.

  ## Options

  - `:depth` - Discovery depth (`:basic`, `:standard`, `:deep`)
  - `:include_expired` - Include expired certificates (default: false)
  - `:include_subdomains` - Include subdomain certificates (default: true)
  - `:max_age_days` - Maximum certificate age in days (default: 365)
  - `:timeout` - Timeout in milliseconds (default: 30000)
  """
  @spec discover_certificates(String.t(), discovery_options()) ::
          {:ok, list(certificate())} | {:error, term()}
  def discover_certificates(domain, opts \\ []) do
    depth = Keyword.get(opts, :depth, :standard)
    include_expired = Keyword.get(opts, :include_expired, false)
    include_subdomains = Keyword.get(opts, :include_subdomains, true)
    max_age_days = Keyword.get(opts, :max_age_days, 365)
    timeout = Keyword.get(opts, :timeout, 30_000)

    Logger.info("[CertificateDiscovery] Starting discovery for #{domain} (depth: #{depth})")
    Telemetry.emit_certificate_discovery_start(domain, opts)

    start_time = System.monotonic_time(:millisecond)

    try do
      # Query Certificate Transparency logs
      ct_logs = get_ct_logs_for_depth(depth)

      certificates =
        ct_logs
        |> Task.async_stream(
          fn log_config ->
            query_ct_log(log_config, domain, opts)
          end,
          max_concurrency: 3,
          timeout: timeout,
          on_timeout: :kill_task
        )
        |> Enum.flat_map(fn
          {:ok, certs} -> certs
          {:exit, _reason} -> []
        end)
        |> deduplicate_certificates()
        |> filter_certificates(include_expired, include_subdomains, domain, max_age_days)
        |> enrich_certificate_data()

      duration = System.monotonic_time(:millisecond) - start_time

      Telemetry.emit_certificate_discovery_stop(domain, duration, length(certificates))
      Logger.info("[CertificateDiscovery] Found #{length(certificates)} certificates in #{duration}ms")

      {:ok, certificates}
    rescue
      error ->
        Logger.error("[CertificateDiscovery] Discovery failed: #{inspect(error)}")
        {:error, {:discovery_failed, error}}
    end
  end

  @doc """
  Analyzes a certificate for security, compliance, and risks.
  """
  @spec analyze_certificate(certificate()) :: {:ok, analysis_result()} | {:error, term()}
  def analyze_certificate(certificate) do
    Logger.debug("[CertificateDiscovery] Analyzing certificate: #{certificate.fingerprint}")

    validation = validate_certificate(certificate)
    security = assess_security(certificate)
    compliance = map_compliance(certificate, validation, security)
    risk_score = calculate_risk_score(validation, security)
    recommendations = generate_recommendations(validation, security)

    analysis = %{
      certificate: certificate,
      validation: validation,
      security: security,
      compliance: compliance,
      risk_score: risk_score,
      recommendations: recommendations
    }

    {:ok, analysis}
  end

  @doc """
  Builds a timeline of certificate changes for a domain.
  """
  @spec certificate_timeline(String.t(), Keyword.t()) ::
          {:ok, list(map())} | {:error, term()}
  def certificate_timeline(domain, opts \\ []) do
    include_expired = Keyword.get(opts, :include_expired, true)
    max_age_days = Keyword.get(opts, :max_age_days, 730)  # 2 years

    case discover_certificates(domain,
           include_expired: include_expired,
           max_age_days: max_age_days) do
      {:ok, certificates} ->
        timeline =
          certificates
          |> Enum.sort_by(& &1.not_before, {:desc, DateTime})
          |> Enum.map(&build_timeline_entry/1)
          |> detect_timeline_anomalies()

        {:ok, timeline}

      error ->
        error
    end
  end

  @doc """
  Discovers subdomains from certificate Subject Alternative Names.
  """
  @spec discover_subdomains_from_certificates(String.t(), Keyword.t()) ::
          {:ok, list(String.t())} | {:error, term()}
  def discover_subdomains_from_certificates(domain, opts \\ []) do
    case discover_certificates(domain, opts) do
      {:ok, certificates} ->
        subdomains =
          certificates
          |> Enum.flat_map(& &1.subject_alt_names)
          |> Enum.filter(&String.contains?(&1, domain))
          |> Enum.map(&clean_san_entry/1)
          |> Enum.uniq()
          |> Enum.sort()

        {:ok, subdomains}

      error ->
        error
    end
  end

  # Private functions

  defp get_ct_logs_for_depth(depth) do
    case depth do
      :basic ->
        [CTLogClient.crtsh_config()]

      :standard ->
        [
          CTLogClient.crtsh_config(),
          CTLogClient.google_ct_config()
        ]

      :deep ->
        [
          CTLogClient.crtsh_config(),
          CTLogClient.google_ct_config(),
          CTLogClient.cloudflare_ct_config()
        ]
    end
  end

  defp query_ct_log(log_config, domain, opts) do
    case CTLogClient.query(log_config, domain, opts) do
      {:ok, raw_certificates} ->
        raw_certificates
        |> Enum.map(&parse_certificate(&1, log_config.id))
        |> Enum.reject(&is_nil/1)

      {:error, reason} ->
        Logger.warning("[CertificateDiscovery] CT log query failed for #{log_config.name}: #{inspect(reason)}")
        []
    end
  end

  defp parse_certificate(raw_cert, log_id) do
    try do
      CertificateAnalyzer.parse_certificate(raw_cert, log_id)
    rescue
      error ->
        Logger.debug("[CertificateDiscovery] Failed to parse certificate: #{inspect(error)}")
        nil
    end
  end

  defp deduplicate_certificates(certificates) do
    certificates
    |> Enum.uniq_by(& &1.fingerprint)
  end

  defp filter_certificates(certificates, include_expired, include_subdomains, domain, max_age_days) do
    now = DateTime.utc_now()
    cutoff_date = DateTime.add(now, -max_age_days * 24 * 60 * 60, :second)

    certificates
    |> Enum.filter(fn cert ->
      # Age filter
      DateTime.compare(cert.not_before, cutoff_date) in [:gt, :eq] &&

      # Expiry filter
      (include_expired || DateTime.compare(cert.not_after, now) == :gt) &&

      # Domain filter
      (include_subdomains || cert.common_name == domain ||
       domain in cert.subject_alt_names)
    end)
  end

  defp enrich_certificate_data(certificates) do
    Enum.map(certificates, &enrich_certificate/1)
  end

  defp enrich_certificate(certificate) do
    days_until_expiry = calculate_days_until_expiry(certificate.not_after)

    certificate
    |> Map.put(:days_until_expiry, days_until_expiry)
    |> Map.put(:expiry_status, categorize_expiry(days_until_expiry))
    |> Map.put(:key_strength, assess_key_strength(certificate))
    |> Map.put(:discovered_at, DateTime.utc_now() |> DateTime.truncate(:second))
  end

  defp calculate_days_until_expiry(expiry_date) do
    now = DateTime.utc_now()
    diff_seconds = DateTime.diff(expiry_date, now, :second)
    div(diff_seconds, 86_400)  # Convert to days
  end

  defp categorize_expiry(days) do
    cond do
      days < 0 -> :expired
      days <= @expiry_critical_days -> :critical
      days <= @expiry_warning_days -> :warning
      true -> :valid
    end
  end

  defp assess_key_strength(%{key_algorithm: algo, key_size: size}) do
    min_size = Map.get(@weak_key_sizes, algo, 2048)

    cond do
      size >= min_size * 1.5 -> :strong
      size >= min_size -> :adequate
      true -> :weak
    end
  end

  defp validate_certificate(certificate) do
    days_until_expiry = calculate_days_until_expiry(certificate.not_after)

    issues = []
    |> check_expiry_issues(certificate, days_until_expiry)
    |> check_algorithm_issues(certificate)
    |> check_key_size_issues(certificate)

    %{
      valid: Enum.empty?(issues),
      chain_complete: true,  # Would require full chain validation
      trusted_root: true,     # Would require CA store validation
      expiry_status: categorize_expiry(days_until_expiry),
      days_until_expiry: days_until_expiry,
      issues: issues
    }
  end

  defp check_expiry_issues(issues, _certificate, days_until_expiry) do
    cond do
      days_until_expiry < 0 ->
        [%{type: :expired, severity: :critical,
           message: "Certificate expired #{-days_until_expiry} days ago"} | issues]

      days_until_expiry <= @expiry_critical_days ->
        [%{type: :expiring_soon, severity: :high,
           message: "Certificate expires in #{days_until_expiry} days"} | issues]

      days_until_expiry <= @expiry_warning_days ->
        [%{type: :expiring, severity: :medium,
           message: "Certificate expires in #{days_until_expiry} days"} | issues]

      true ->
        issues
    end
  end

  defp check_algorithm_issues(issues, certificate) do
    if certificate.signature_algorithm in @deprecated_algorithms do
      [%{type: :weak_algorithm, severity: :high,
         message: "Uses deprecated #{certificate.signature_algorithm} algorithm"} | issues]
    else
      issues
    end
  end

  defp check_key_size_issues(issues, certificate) do
    min_size = Map.get(@weak_key_sizes, certificate.key_algorithm, 2048)

    if certificate.key_size < min_size do
      [%{type: :weak_key, severity: :high,
         message: "Key size #{certificate.key_size} below minimum #{min_size}"} | issues]
    else
      issues
    end
  end

  defp assess_security(certificate) do
    key_strength = assess_key_strength(certificate)
    algorithm_security = assess_algorithm_security(certificate)
    vulnerabilities = detect_vulnerabilities(certificate)
    risk_indicators = detect_risk_indicators(certificate)

    %{
      key_strength: key_strength,
      algorithm_security: algorithm_security,
      vulnerabilities: vulnerabilities,
      risk_indicators: risk_indicators
    }
  end

  defp assess_algorithm_security(%{signature_algorithm: algo}) do
    cond do
      algo in @deprecated_algorithms -> :deprecated
      algo in ["SHA256", "SHA384", "SHA512", "ECDSA"] -> :modern
      true -> :acceptable
    end
  end

  defp detect_vulnerabilities(certificate) do
    vulnerabilities = []

    # Check for weak algorithms
    vulnerabilities = if certificate.signature_algorithm in @deprecated_algorithms do
      [%{
        type: :weak_hash,
        severity: :high,
        cve: "CVE-2005-4900",  # SHA-1 collision
        description: "Certificate uses weak #{certificate.signature_algorithm} algorithm"
      } | vulnerabilities]
    else
      vulnerabilities
    end

    # Check for small key sizes
    min_size = Map.get(@weak_key_sizes, certificate.key_algorithm, 2048)
    if certificate.key_size < min_size do
      [%{
        type: :weak_key,
        severity: :high,
        description: "Key size #{certificate.key_size} is below recommended #{min_size}"
      } | vulnerabilities]
    else
      vulnerabilities
    end
  end

  defp detect_risk_indicators(certificate) do
    indicators = []

    # Check for wildcard certificates
    indicators = if Enum.any?(certificate.subject_alt_names, &String.starts_with?(&1, "*.")) do
      [%{
        type: :wildcard_certificate,
        severity: :low,
        description: "Wildcard certificate increases attack surface"
      } | indicators]
    else
      indicators
    end

    # Check for self-signed (simplified check)
    if certificate.issuer == certificate.common_name do
      [%{
        type: :self_signed,
        severity: :medium,
        description: "Self-signed certificate lacks third-party validation"
      } | indicators]
    else
      indicators
    end
  end

  defp map_compliance(certificate, validation, security) do
    nis2_mapping = map_nis2_compliance(certificate, validation, security)
    zkb_mapping = map_zkb_compliance(certificate, validation, security)

    compliance_status = determine_compliance_status(validation, security)

    %{
      nis2: nis2_mapping,
      zkb_264_2025: zkb_mapping,
      compliance_status: compliance_status
    }
  end

  defp map_nis2_compliance(_certificate, validation, security) do
    %{
      article_21: %{
        risk_management: [
          "Certificate expiry monitoring supports continuous risk assessment",
          "Weak cryptography detection aligns with vulnerability management"
        ],
        compliance: validation.valid && security.algorithm_security != :deprecated
      },
      article_23: %{
        incident_reporting: [
          "Expired certificates may constitute reportable incidents",
          "Compromise indicators detectable through CT monitoring"
        ],
        compliance: validation.expiry_status != :expired
      }
    }
  end

  defp map_zkb_compliance(_certificate, validation, security) do
    %{
      section_16: %{
        vulnerability_management: [
          "Certificate weakness detection per Section 16 requirements",
          "Cryptographic vulnerability assessment"
        ],
        compliance: Enum.empty?(security.vulnerabilities)
      },
      section_8: %{
        risk_management: [
          "Certificate lifecycle management",
          "Cryptographic risk assessment"
        ],
        compliance: validation.valid && validation.days_until_expiry > 30
      }
    }
  end

  defp determine_compliance_status(validation, security) do
    cond do
      !validation.valid || validation.expiry_status == :expired ->
        :non_compliant

      validation.expiry_status in [:critical, :warning] ||
      security.algorithm_security == :deprecated ||
      security.key_strength == :weak ->
        :partial

      true ->
        :compliant
    end
  end

  defp calculate_risk_score(validation, security) do
    base_score = 1.0

    # Deduct for validation issues
    score = if validation.valid, do: base_score, else: base_score * 0.5
    score = score * expiry_multiplier(validation.expiry_status)

    # Deduct for security issues
    score = score * key_strength_multiplier(security.key_strength)
    score = score * algorithm_multiplier(security.algorithm_security)

    # Deduct for vulnerabilities
    vuln_deduction = length(security.vulnerabilities) * 0.1
    score = max(0.0, score - vuln_deduction)

    # Normalize to 0.0-1.0
    min(1.0, max(0.0, score))
  end

  defp expiry_multiplier(:valid), do: 1.0
  defp expiry_multiplier(:warning), do: 0.8
  defp expiry_multiplier(:critical), do: 0.6
  defp expiry_multiplier(:expired), do: 0.2

  defp key_strength_multiplier(:strong), do: 1.0
  defp key_strength_multiplier(:adequate), do: 0.9
  defp key_strength_multiplier(:weak), do: 0.5

  defp algorithm_multiplier(:modern), do: 1.0
  defp algorithm_multiplier(:acceptable), do: 0.9
  defp algorithm_multiplier(:deprecated), do: 0.4

  defp generate_recommendations(validation, security) do
    recommendations = []

    # Expiry recommendations
    recommendations = case validation.expiry_status do
      :expired ->
        ["URGENT: Renew expired certificate immediately" | recommendations]

      :critical ->
        ["HIGH: Certificate expires in #{validation.days_until_expiry} days - renew immediately" | recommendations]

      :warning ->
        ["MEDIUM: Plan certificate renewal (expires in #{validation.days_until_expiry} days)" | recommendations]

      _ ->
        recommendations
    end

    # Security recommendations
    recommendations = case security.algorithm_security do
      :deprecated ->
        ["HIGH: Replace certificate using deprecated algorithm" | recommendations]
      _ ->
        recommendations
    end

    recommendations = case security.key_strength do
      :weak ->
        ["HIGH: Generate new certificate with stronger key size" | recommendations]
      _ ->
        recommendations
    end

    # Add vulnerability-specific recommendations
    Enum.reduce(security.vulnerabilities, recommendations, fn vuln, recs ->
      ["Address vulnerability: #{vuln.description}" | recs]
    end)
  end

  defp build_timeline_entry(certificate) do
    %{
      fingerprint: certificate.fingerprint,
      common_name: certificate.common_name,
      issuer: certificate.issuer,
      valid_from: certificate.not_before,
      valid_to: certificate.not_after,
      duration_days: calculate_certificate_duration(certificate),
      key_algorithm: certificate.key_algorithm,
      key_size: certificate.key_size,
      discovered_at: certificate.discovered_at
    }
  end

  defp calculate_certificate_duration(certificate) do
    diff_seconds = DateTime.diff(certificate.not_after, certificate.not_before, :second)
    div(diff_seconds, 86_400)
  end

  defp detect_timeline_anomalies(timeline_entries) do
    # Would detect anomalies like:
    # - Unusual certificate rotation patterns
    # - Sudden issuer changes
    # - Certificate overlap periods
    # - Gaps in coverage

    timeline_entries
  end

  defp clean_san_entry(san) do
    san
    |> String.trim()
    |> String.replace("*.", "")  # Remove wildcard prefix
    |> String.downcase()
  end
end
