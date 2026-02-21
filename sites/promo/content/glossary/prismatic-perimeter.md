+++
title = "Prismatic Perimeter"
weight = 48
[extra]
category = "security"
description = "External Attack Surface Management application with security ratings and compliance"
related_terms = ["easm", "security-rating", "nis2", "zkb", "attack-surface", "risk-score"]
+++

## Definition and Overview

Prismatic Perimeter (`prismatic_perimeter`) is the platform's External Attack Surface Management (EASM) application, designed to compete with commercial solutions like BitSight, Black Kite, and SecurityScorecard. It performs automated discovery of an organization's external-facing digital assets -- domains, IP addresses, SSL/TLS certificates, cloud resources, exposed services, and API endpoints -- then assigns security ratings (A-F grades with numeric scores from 300-900), identifies vulnerabilities, and assesses compliance against regulatory frameworks including the NIS2 Directive (EU 2022/2555) and ZKB 264/2025 Sb. (Czech cybersecurity regulation). The MVP was completed in Milestone M46, providing a LiveView dashboard for real-time security posture monitoring.

External Attack Surface Management addresses a critical gap in traditional security programs. Organizations know what assets they have deployed internally, but their external attack surface -- the collection of internet-facing resources visible to potential adversaries -- is often poorly understood. Shadow IT, forgotten subdomains, misconfigured cloud resources, expired certificates, and unpatched services create an attack surface that grows organically and invisibly. Prismatic Perimeter maps this surface through the same techniques that adversaries use for reconnaissance, providing defenders with the attacker's perspective of their organization.

The security rating system provides a quantitative, comparable measure of an organization's external security posture. Like a credit score for cybersecurity, ratings enable rapid assessment of third-party risk, regulatory compliance benchmarking, and trend tracking over time. The A-F grading scale is intuitive for non-technical stakeholders (board members, procurement teams, insurance underwriters), while the numeric score (300-900) provides granularity for security professionals tracking incremental improvements.

The compliance assessment module evaluates external security posture against specific regulatory requirements. NIS2, the EU's updated Network and Information Security Directive, mandates cybersecurity risk management for essential and important entities across 18 sectors. ZKB 264/2025 Sb., the Czech transposition of NIS2, adds jurisdiction-specific requirements. Prismatic Perimeter maps discovered assets and security findings to specific compliance controls, identifying gaps and producing evidence-based compliance reports.

## Technical Deep Dive

### Discovery Pipeline

The discovery pipeline operates as a multi-phase process, implemented as a GenStatem state machine that progresses through sequential discovery stages:

```elixir
defmodule PrismaticPerimeter.Discovery.Pipeline do
  @moduledoc """
  Multi-phase asset discovery pipeline for external attack surface mapping.
  Each phase enriches the asset inventory with additional intelligence.
  """

  @type discovery_result :: %{
    domain: String.t(),
    assets: list(map()),
    findings: list(map()),
    discovery_time_ms: non_neg_integer(),
    phases_completed: list(atom())
  }

  @phases [
    :dns_enumeration,
    :certificate_transparency,
    :whois_lookup,
    :subdomain_discovery,
    :port_scanning,
    :service_fingerprinting,
    :vulnerability_correlation,
    :cloud_resource_discovery
  ]

  @spec discover(String.t(), keyword()) :: {:ok, discovery_result()} | {:error, term()}
  def discover(domain, opts \\ []) do
    phases = Keyword.get(opts, :phases, @phases)
    timeout = Keyword.get(opts, :timeout, 120_000)

    initial_state = %{
      domain: domain,
      assets: [],
      findings: [],
      start_time: System.monotonic_time(:millisecond)
    }

    result =
      Enum.reduce_while(phases, {:ok, initial_state}, fn phase, {:ok, state} ->
        case execute_phase(phase, state, timeout) do
          {:ok, new_state} -> {:cont, {:ok, new_state}}
          {:error, reason} ->
            # Continue on phase failure, log the error
            :telemetry.execute(
              [:perimeter, :discovery, :phase_error],
              %{phase: phase},
              %{domain: domain, reason: reason}
            )
            {:cont, {:ok, %{state | findings: [{:phase_error, phase, reason} | state.findings]}}}
        end
      end)

    case result do
      {:ok, final_state} ->
        elapsed = System.monotonic_time(:millisecond) - final_state.start_time

        :telemetry.execute(
          [:perimeter, :discovery, :complete],
          %{duration_ms: elapsed, asset_count: length(final_state.assets)},
          %{domain: domain}
        )

        {:ok, %{
          domain: domain,
          assets: final_state.assets,
          findings: final_state.findings,
          discovery_time_ms: elapsed,
          phases_completed: phases
        }}

      error -> error
    end
  end

  defp execute_phase(:dns_enumeration, state, _timeout) do
    case PrismaticPerimeter.DNS.enumerate(state.domain) do
      {:ok, records} ->
        assets = Enum.map(records, &dns_record_to_asset/1)
        {:ok, %{state | assets: state.assets ++ assets}}
      error -> error
    end
  end

  defp execute_phase(:certificate_transparency, state, _timeout) do
    case PrismaticPerimeter.CertTransparency.query(state.domain) do
      {:ok, certs} ->
        assets = Enum.map(certs, &cert_to_asset/1)
        findings = Enum.flat_map(certs, &cert_findings/1)
        {:ok, %{state | assets: state.assets ++ assets, findings: state.findings ++ findings}}
      error -> error
    end
  end

  defp execute_phase(:service_fingerprinting, state, _timeout) do
    ip_assets = Enum.filter(state.assets, &(&1.type == :ip_address))

    services =
      ip_assets
      |> Task.async_stream(&PrismaticPerimeter.ServiceScanner.fingerprint/1, max_concurrency: 10)
      |> Enum.flat_map(fn
        {:ok, {:ok, services}} -> services
        _ -> []
      end)

    {:ok, %{state | assets: state.assets ++ services}}
  end
end
```

### Security Rating Engine

The rating engine calculates security scores across multiple assessment categories:

```elixir
defmodule PrismaticPerimeter.Rating.Engine do
  @moduledoc """
  Security rating engine calculating A-F grades from evidence-based assessment.
  Produces numeric scores (300-900) with industry percentile ranking.
  """

  @type rating :: %{
    grade: :A | :B | :C | :D | :F,
    score: 300..900,
    industry_percentile: 0..100,
    categories: map(),
    evidence: list(map()),
    assessed_at: DateTime.t()
  }

  @category_weights %{
    vulnerability_exposure: 0.25,
    certificate_hygiene: 0.15,
    dns_security: 0.15,
    configuration_posture: 0.15,
    patch_management: 0.10,
    encryption_strength: 0.10,
    information_leakage: 0.10
  }

  @grade_thresholds [
    {:A, 800},
    {:B, 680},
    {:C, 560},
    {:D, 440},
    {:F, 0}
  ]

  @spec calculate_rating(list(map()), list(map())) :: {:ok, rating()}
  def calculate_rating(assets, findings) do
    category_scores =
      @category_weights
      |> Enum.map(fn {category, weight} ->
        raw_score = assess_category(category, assets, findings)
        {category, %{raw: raw_score, weighted: raw_score * weight, weight: weight}}
      end)
      |> Enum.into(%{})

    total_score =
      category_scores
      |> Enum.map(fn {_, %{weighted: w}} -> w end)
      |> Enum.sum()
      |> normalize_to_range(300, 900)
      |> round()

    grade = score_to_grade(total_score)

    {:ok, %{
      grade: grade,
      score: total_score,
      industry_percentile: calculate_percentile(total_score),
      categories: category_scores,
      evidence: compile_evidence(assets, findings),
      assessed_at: DateTime.utc_now()
    }}
  end

  defp assess_category(:vulnerability_exposure, assets, findings) do
    vulns = Enum.filter(findings, &(&1.type == :vulnerability))
    critical = Enum.count(vulns, &(&1.severity == :critical))
    high = Enum.count(vulns, &(&1.severity == :high))
    medium = Enum.count(vulns, &(&1.severity == :medium))

    base_score = 1.0
    base_score - (critical * 0.3) - (high * 0.15) - (medium * 0.05)
    |> max(0.0)
  end

  defp assess_category(:certificate_hygiene, assets, _findings) do
    certs = Enum.filter(assets, &(&1.type == :certificate))
    if certs == [], do: 0.5, else: evaluate_certificates(certs)
  end

  defp assess_category(:dns_security, assets, _findings) do
    dns_records = Enum.filter(assets, &(&1.type == :dns_record))
    evaluate_dns_security(dns_records)
  end

  defp score_to_grade(score) do
    Enum.find_value(@grade_thresholds, fn {grade, threshold} ->
      if score >= threshold, do: grade
    end)
  end

  defp normalize_to_range(value, min, max) do
    clamped = value |> Kernel.max(0.0) |> Kernel.min(1.0)
    min + clamped * (max - min)
  end
end
```

### Compliance Assessment

The compliance module maps security findings to regulatory controls:

| Framework | Controls | Assessment Method |
|-----------|----------|-------------------|
| **NIS2 Article 21** | Risk management measures | Map findings to 10 security domains |
| **NIS2 Article 23** | Incident reporting | Assess incident detection capability |
| **ZKB Section 4** | Cybersecurity obligations | Czech-specific control mapping |
| **ZKB Section 8** | Incident response | Czech reporting requirements |

```elixir
defmodule PrismaticPerimeter.Compliance.Assessor do
  @moduledoc """
  Regulatory compliance assessment against NIS2 and ZKB frameworks.
  Maps discovered assets and findings to specific compliance controls.
  """

  @type compliance_result :: %{
    framework: :nis2 | :zkb,
    overall_compliance: float(),
    controls: list(map()),
    gaps: list(map()),
    evidence: list(map())
  }

  @spec assess(String.t(), list(atom())) :: {:ok, list(compliance_result())}
  def assess(domain, frameworks \\ [:nis2, :zkb]) do
    {assets, findings} = load_latest_assessment(domain)

    results =
      Enum.map(frameworks, fn framework ->
        controls = load_controls(framework)

        assessed_controls =
          Enum.map(controls, fn control ->
            status = evaluate_control(control, assets, findings)
            evidence = gather_evidence(control, assets, findings)

            %{
              control_id: control.id,
              description: control.description,
              status: status,
              evidence: evidence,
              remediation: if(status != :compliant, do: control.remediation, else: nil)
            }
          end)

        compliant_count = Enum.count(assessed_controls, &(&1.status == :compliant))
        total = length(assessed_controls)

        %{
          framework: framework,
          overall_compliance: if(total > 0, do: compliant_count / total, else: 0.0),
          controls: assessed_controls,
          gaps: Enum.filter(assessed_controls, &(&1.status != :compliant)),
          evidence: Enum.flat_map(assessed_controls, & &1.evidence)
        }
      end)

    {:ok, results}
  end
end
```

## Architecture and Implementation

### LiveView Dashboard

The Perimeter dashboard provides real-time security posture monitoring through Phoenix LiveView:

| Route | View | Purpose |
|-------|------|---------|
| `/perimeter` | `PerimeterDashboardLive` | Overview with security rating, asset count, top findings |
| `/perimeter/assets` | `AssetInventoryLive` | Searchable, filterable asset inventory |
| `/perimeter/compliance` | `ComplianceAssessmentLive` | NIS2/ZKB compliance status and gap analysis |
| `/perimeter/easm` | `EASMDashboardLive` | Advanced EASM with discovery pipeline status |

```elixir
defmodule PrismaticWeb.PerimeterDashboardLive do
  @moduledoc """
  LiveView dashboard for Prismatic Perimeter security posture monitoring.
  """
  use PrismaticWeb, :live_view

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(30_000, :refresh_data)
    end

    {:ok, assign_dashboard_data(socket)}
  end

  @impl Phoenix.LiveView
  def handle_info(:refresh_data, socket) do
    {:noreply, assign_dashboard_data(socket)}
  end

  defp assign_dashboard_data(socket) do
    socket
    |> assign(:security_rating, fetch_latest_rating())
    |> assign(:asset_count, count_assets())
    |> assign(:critical_findings, fetch_critical_findings())
    |> assign(:compliance_status, fetch_compliance_summary())
    |> assign(:recent_discoveries, fetch_recent_discoveries(10))
  end
end
```

### Application Architecture

```
PrismaticPerimeter.Application
├── PrismaticPerimeter.Cache (ETS)
├── PrismaticPerimeter.Discovery.Supervisor
│   ├── PrismaticPerimeter.DNS
│   ├── PrismaticPerimeter.CertTransparency
│   ├── PrismaticPerimeter.WHOIS
│   ├── PrismaticPerimeter.ServiceScanner
│   └── PrismaticPerimeter.CloudDiscovery
├── PrismaticPerimeter.Rating.Engine
├── PrismaticPerimeter.Compliance.Assessor
└── PrismaticPerimeter.Telemetry
```

## Usage in Prismatic Platform

Within the 90-app umbrella, prismatic_perimeter is a flagship application driving the security intelligence mission. It integrates with multiple platform components:

| Integration | Component | Purpose |
|------------|-----------|---------|
| **OSINT** | `prismatic_osint` | DNS, certificate, and WHOIS data sources |
| **Storage** | `prismatic_storage_ecto` | Persistent storage for assets and findings |
| **Web** | `prismatic_web` | LiveView dashboard rendering |
| **API** | `prismatic_api` | REST API endpoints for programmatic access |
| **Agents** | `prismatic_agents` | AIAD agents for automated scanning |

### Usage Examples

```elixir
# Discover external attack surface
{:ok, surface} = PrismaticPerimeter.discover("example.com")
# => %{assets: [...], findings: [...], discovery_time_ms: 45_000}

# Get security rating
{:ok, rating} = PrismaticPerimeter.security_rating("example.com")
# => %{grade: :B, score: 780, industry_percentile: 72}

# Assess compliance
{:ok, assessment} = PrismaticPerimeter.assess_compliance("example.com", [:nis2, :zkb])
# => [%{framework: :nis2, overall_compliance: 0.82, gaps: [...]}, ...]

# Continuous monitoring
PrismaticPerimeter.schedule_monitoring("example.com", interval: :daily)
```

## Best Practices

**Discover before rating.** Always run a complete discovery before calculating security ratings. Ratings based on incomplete asset inventories produce misleadingly high scores because undiscovered vulnerabilities are not counted.

**Update assessments regularly.** External attack surfaces change continuously. Schedule automated re-discovery and re-rating at least weekly, with continuous monitoring for critical changes (certificate expiration, new service exposure).

**Correlate across data sources.** The most valuable findings come from correlating signals across multiple sources. A newly discovered subdomain combined with an expired certificate and an open database port tells a much more concerning story than any single finding alone.

**Use ratings for trend analysis, not absolute judgment.** A B rating does not mean an organization is secure; it means their external posture is better than organizations rated C-F. Track rating trends over time to measure improvement rather than relying on absolute scores.

**Map compliance gaps to remediation priorities.** Not all compliance gaps have equal risk. Prioritize remediation based on the risk score of associated findings rather than treating all controls equally.

## Common Pitfalls

**Incomplete asset discovery.** Organizations often have more external assets than they expect. Ensure discovery covers wildcard certificates, cloud resources, CDN endpoints, and third-party services that may expose organizational data.

**False positives in vulnerability correlation.** Automated vulnerability correlation can produce false positives when service fingerprinting is imprecise. Verify critical findings manually before reporting to stakeholders.

**Stale ratings from cached data.** Rating calculations should use the most recent discovery data. Stale cache entries can produce outdated ratings that do not reflect current security posture.

**Compliance checkbox mentality.** Compliance assessment should identify genuine security improvements, not just produce passing scores. A control marked "compliant" based on minimal evidence may not represent actual security.

**Ignoring rate limits on external services.** Discovery involves querying external services (DNS, certificate logs, Shodan). Respect rate limits to avoid being blocked and to maintain sustainable access.

## Related Concepts

- [EASM](@/glossary/easm.md) -- Security discipline that Prismatic Perimeter implements
- [Security Rating](@/glossary/security-rating.md) -- A-F grading system produced by the rating engine
- [NIS2](@/glossary/nis2.md) -- EU cybersecurity directive assessed by the compliance module
- [ZKB](@/glossary/zkb.md) -- Czech cybersecurity regulation assessed alongside NIS2
- [Attack Surface](@/glossary/attack-surface.md) -- External exposure area that Prismatic Perimeter maps
- [OSINT](@/glossary/osint.md) -- Intelligence discipline powering asset discovery
- [GenStatem](@/glossary/gen-statem.md) -- State machine modelling the discovery pipeline

## See Also

- [prismatic_perimeter](../../../apps/prismatic_perimeter/README.md) -- Main EASM application facade
- [prismatic_perimeter_core](../../../apps/prismatic_perimeter_core/README.md) -- Core domain logic for discovery, rating, compliance
- [prismatic_perimeter_web](../../../apps/prismatic_perimeter_web/README.md) -- LiveView dashboards for Perimeter visualization
- [prismatic_osint_core](../../../apps/prismatic_osint_core/README.md) -- OSINT engine powering asset discovery
- [prismatic_osint_network](../../../apps/prismatic_osint_network/README.md) -- Network reconnaissance adapters
- [prismatic_compliance](../../../apps/prismatic_compliance/README.md) -- NIS2/ZKB compliance assessment
- [prismatic_web](../../../apps/prismatic_web/README.md) -- Main web interface hosting /perimeter routes
- [prismatic_api](../../../apps/prismatic_api/README.md) -- REST API exposing Perimeter endpoints
- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Apps](@/apps/_index.md) -- Umbrella applications including Prismatic Perimeter

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)