# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Compliance.Assessor do
  @moduledoc """
  Compliance Assessment Service for External Attack Surface.

  Assesses external perimeter against compliance frameworks:
  - NIS2 Directive (EU 2022/2555)
  - ZKB 264/2025 Sb. (Czech Cybersecurity Act)

  Integrates with `prismatic_compliance` for framework definitions
  and assessment logic, adding perimeter-specific controls.

  ## Assessment Flow

  1. Gather attack surface data
  2. Extract evidence from findings
  3. Map evidence to framework controls
  4. Calculate compliance scores
  5. Generate findings and recommendations

  ## Example

      {:ok, assessment} = Assessor.assess("example.com", [:nis2, :zkb_264_2025]) # REAL:DOCTEST_OK - documentation/test example
      # => %{
      #   domain: "example.com", # REAL:DOCTEST_OK - documentation/test example
      #   frameworks: [...],
      #   overall_score: 0.72,
      #   findings: [...],
      #   recommendations: [...]
      # }
  """

  use GenServer

  alias PrismaticPerimeterWeb.AttackSurface

  require Logger

  # Commented out for future implementation - prismatic_compliance integration
  # alias PrismaticCompliance.Schema.{Framework, Requirement}

  @type assessment :: %{
          domain: String.t(),
          assessed_at: DateTime.t(),
          frameworks: [framework_assessment()],
          overall_score: float(),
          overall_status: :compliant | :partial | :non_compliant,
          findings: [finding()],
          recommendations: [String.t()],
          evidence_count: non_neg_integer()
        }

  @type framework_assessment :: %{
          framework_id: atom(),
          framework_name: String.t(),
          score: float(),
          status: :compliant | :partial | :non_compliant,
          requirements: [requirement_result()],
          critical_gaps: [String.t()]
        }

  @type requirement_result :: %{
          id: String.t(),
          name: String.t(),
          status: :compliant | :partial | :non_compliant | :not_assessed,
          score: float(),
          controls_passed: non_neg_integer(),
          controls_total: non_neg_integer(),
          evidence: [map()]
        }

  @type finding :: %{
          id: String.t(),
          framework: atom(),
          requirement_id: String.t(),
          severity: atom(),
          title: String.t(),
          description: String.t(),
          remediation: String.t()
        }

  defstruct cache: %{}

  @type t :: %__MODULE__{
          cache: map()
        }

  # Compliance thresholds
  @compliant_threshold 0.85
  @partial_threshold 0.50

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the assessor GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Assesses compliance for a domain against specified frameworks.

  ## Options

  - `:include_recommendations` - Generate recommendations. Default: true
  - `:depth` - Assessment depth. Default: :standard

  ## Examples

      {:ok, assessment} = Assessor.assess("example.com", [:nis2]) # REAL:DOCTEST_OK - documentation/test example
      {:ok, assessment} = Assessor.assess("example.com", [:nis2, :zkb_264_2025]) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec assess(String.t(), [atom()], keyword()) :: {:ok, assessment()} | {:error, term()}
  def assess(domain, frameworks, opts \\ []) do
    GenServer.call(__MODULE__, {:assess, domain, frameworks, opts}, 60_000)
  end

  @doc """
  Gets supported compliance frameworks.
  """
  @spec list_frameworks() :: {:ok, [atom()]}
  def list_frameworks do
    {:ok, [:nis2, :zkb_264_2025]}
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  def init(_opts) do
    Logger.info("[Compliance.Assessor] Starting...")
    {:ok, %__MODULE__{}}
  end

  @impl true
  def handle_call({:assess, domain, frameworks, opts}, _from, state) do
    :telemetry.execute(
      [:prismatic_perimeter, :compliance, :assess, :start],
      %{system_time: System.system_time()},
      %{domain: domain, frameworks: frameworks}
    )

    start_time = System.monotonic_time(:millisecond)

    case do_assessment(domain, frameworks, opts) do
      {:ok, assessment} ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_perimeter, :compliance, :assess, :stop],
          %{duration: duration, score: assessment.overall_score},
          %{domain: domain, frameworks: frameworks}
        )

        {:reply, {:ok, assessment}, state}

      error ->
        {:reply, error, state}
    end
  end

  # ============================================================================
  # Assessment Logic
  # ============================================================================

  defp do_assessment(domain, frameworks, opts) do
    include_recommendations = Keyword.get(opts, :include_recommendations, true)

    with {:ok, surface} <- get_attack_surface(domain),
         {:ok, evidence} <- extract_evidence(surface),
         {:ok, framework_assessments} <- assess_frameworks(frameworks, evidence) do
      overall_score = calculate_overall_score(framework_assessments)
      overall_status = score_to_status(overall_score)

      findings = extract_findings(framework_assessments)

      recommendations =
        if include_recommendations do
          generate_recommendations(framework_assessments, findings)
        else
          []
        end

      assessment = %{
        domain: domain,
        assessed_at: DateTime.utc_now(),
        frameworks: framework_assessments,
        overall_score: overall_score,
        overall_status: overall_status,
        findings: findings,
        recommendations: recommendations,
        evidence_count: length(evidence)
      }

      {:ok, assessment}
    end
  end

  defp get_attack_surface(domain) do
    case AttackSurface.Monitor.get_current(domain) do
      {:ok, surface} -> {:ok, surface}
      {:error, :not_monitored} -> AttackSurface.Monitor.discover(domain)
      error -> error
    end
  end

  defp extract_evidence(surface) do
    evidence =
      [
        # Domain evidence
        extract_domain_evidence(surface),
        # Network evidence
        extract_network_evidence(surface),
        # Certificate evidence
        extract_certificate_evidence(surface),
        # Vulnerability evidence
        extract_vulnerability_evidence(surface),
        # Cloud evidence
        extract_cloud_evidence(surface)
      ]
      |> List.flatten()

    {:ok, evidence}
  end

  defp extract_domain_evidence(%{assets: %{domains: domains, subdomains: subs}}) do
    domains_list = List.wrap(domains) ++ List.wrap(subs)

    case domains_list do
      [_ | _] ->
        [
          %{
            type: :osint_data,
            field: "data.domains",
            value: domains_list,
            confidence: 0.95,
            source: :attack_surface_discovery
          }
        ]

      [] ->
        []
    end
  end

  defp extract_domain_evidence(_), do: []

  defp extract_network_evidence(%{assets: %{hosts: hosts}, services: services}) do
    host_evidence =
      case List.wrap(hosts) do
        [_ | _] ->
          [
            %{
              type: :osint_data,
              field: "data.hosts",
              value: hosts,
              confidence: 0.90,
              source: :network_scan
            }
          ]

        [] ->
          []
      end

    service_evidence =
      case List.wrap(services) do
        [_ | _] ->
          [
            %{
              type: :analysis,
              field: "data.services",
              value: services,
              confidence: 0.85,
              source: :service_detection
            }
          ]

        [] ->
          []
      end

    host_evidence ++ service_evidence
  end

  defp extract_network_evidence(_), do: []

  defp extract_certificate_evidence(%{assets: %{certificates: certs}}) do
    case List.wrap(certs) do
      [_ | _] ->
        [
          %{
            type: :osint_data,
            field: "data.certificates",
            value: certs,
            confidence: 0.95,
            source: :certificate_transparency
          }
        ]

      [] ->
        []
    end
  end

  defp extract_certificate_evidence(_), do: []

  defp extract_vulnerability_evidence(%{vulnerabilities: vulns}) when is_list(vulns) do
    case vulns do
      [_ | _] ->
        [
          %{
            type: :osint_data,
            field: "data.vulnerabilities",
            value: vulns,
            confidence: 0.80,
            source: :vulnerability_scan
          }
        ]

      [] ->
        []
    end
  end

  defp extract_vulnerability_evidence(_), do: []

  defp extract_cloud_evidence(%{assets: %{cloud_resources: resources}}) do
    case List.wrap(resources) do
      [_ | _] ->
        [
          %{
            type: :osint_data,
            field: "data.cloud_resources",
            value: resources,
            confidence: 0.85,
            source: :cloud_detection
          }
        ]

      [] ->
        []
    end
  end

  defp extract_cloud_evidence(_), do: []

  # ============================================================================
  # Framework Assessment
  # ============================================================================

  defp assess_frameworks(frameworks, evidence) do
    assessments =
      Enum.map(frameworks, fn framework_id ->
        assess_framework(framework_id, evidence)
      end)

    {:ok, assessments}
  end

  defp assess_framework(:nis2, evidence) do
    framework = PrismaticCompliance.Frameworks.NIS2.definition()
    assess_framework_impl(framework, evidence)
  end

  defp assess_framework(:zkb_264_2025, evidence) do
    framework = PrismaticCompliance.Frameworks.ZKB264_2025.definition()
    assess_framework_impl(framework, evidence)
  end

  defp assess_framework(:zkb, evidence) do
    # Legacy ZKB redirect
    assess_framework(:zkb_264_2025, evidence)
  end

  defp assess_framework(framework_id, _evidence) do
    %{
      framework_id: framework_id,
      framework_name: "Unknown Framework",
      score: 0.0,
      status: :not_assessed,
      requirements: [],
      critical_gaps: ["Framework not supported"]
    }
  end

  defp assess_framework_impl(framework, evidence) do
    requirements =
      framework.requirements
      |> Enum.map(fn req ->
        assess_requirement(req, evidence)
      end)

    score = calculate_framework_score(requirements)
    status = score_to_status(score)

    critical_gaps =
      requirements
      |> Enum.filter(fn r ->
        r.status == :non_compliant and r.priority == :critical
      end)
      |> Enum.map(& &1.name)

    %{
      framework_id: framework.id,
      framework_name: framework.name,
      score: score,
      status: status,
      requirements: requirements,
      critical_gaps: critical_gaps
    }
  end

  defp assess_requirement(requirement, evidence) do
    controls_results =
      requirement.controls
      |> Enum.map(fn control ->
        assess_control(control, evidence)
      end)

    controls_passed = Enum.count(controls_results, & &1.passed)
    controls_total = length(controls_results)

    score =
      if controls_total > 0 do
        controls_passed / controls_total
      else
        0.0
      end

    status = score_to_status(score)

    %{
      id: requirement.id,
      name: requirement.name,
      priority: requirement.priority,
      status: status,
      score: Float.round(score, 2),
      controls_passed: controls_passed,
      controls_total: controls_total,
      evidence:
        controls_results
        |> Enum.filter(& &1.passed)
        |> Enum.flat_map(& &1.matching_evidence)
    }
  end

  defp assess_control(control, evidence) do
    matching_evidence =
      evidence
      |> Enum.filter(fn ev ->
        matches_control?(ev, control)
      end)

    %{
      id: control.id,
      passed: match?([_ | _], matching_evidence),
      matching_evidence: matching_evidence,
      weight: control.weight
    }
  end

  defp matches_control?(evidence, control) do
    # Check if evidence matches any of the control's matchers
    Enum.any?(control.evidence_matchers, fn matcher ->
      matches_matcher?(evidence, matcher)
    end)
  end

  defp matches_matcher?(evidence, %{field: field, exists: true}) do
    get_nested_field(evidence, field) != nil
  end

  defp matches_matcher?(evidence, %{field: field, value: expected_value}) do
    get_nested_field(evidence, field) == expected_value
  end

  defp matches_matcher?(evidence, %{field: field, min: min_value}) do
    case get_nested_field(evidence, field) do
      value when is_number(value) -> value >= min_value
      _ -> false
    end
  end

  defp matches_matcher?(evidence, %{field: field, contains: substring}) do
    case get_nested_field(evidence, field) do
      value when is_binary(value) -> String.contains?(value, substring)
      _ -> false
    end
  end

  defp matches_matcher?(_evidence, _matcher), do: false

  defp get_nested_field(map, field) when is_binary(field) do
    field
    |> String.split(".")
    |> Enum.reduce(map, fn key, acc ->
      case acc do
        %{} = m ->
          # Memory Safety: Use String.to_existing_atom/1 instead of String.to_atom/1
          # to prevent unbounded atom creation from external field paths.
          # Falls back to string key lookup if atom does not exist.
          atom_result =
            try do
              String.to_existing_atom(key)
            rescue
              ArgumentError -> nil
            end

          case atom_result do
            nil -> Map.get(m, key)
            atom_key -> Map.get(m, key) || Map.get(m, atom_key)
          end

        _ ->
          nil
      end
    end)
  end

  # ============================================================================
  # Score Calculation
  # ============================================================================

  defp calculate_overall_score(framework_assessments) do
    case framework_assessments do
      [_ | _] ->
        count = length(framework_assessments)

        avg =
          framework_assessments
          |> Enum.map(& &1.score)
          |> Enum.sum()
          |> Kernel./(count)

        Float.round(avg, 2)

      [] ->
        0.0
    end
  end

  defp calculate_framework_score(requirements) do
    case requirements do
      [_ | _] ->
        weighted_sum =
          requirements
          |> Enum.map(fn r ->
            weight = priority_weight(r.priority)
            r.score * weight
          end)
          |> Enum.sum()

        total_weight =
          requirements
          |> Enum.map(fn r -> priority_weight(r.priority) end)
          |> Enum.sum()

        if total_weight > 0 do
          Float.round(weighted_sum / total_weight, 2)
        else
          0.0
        end

      [] ->
        0.0
    end
  end

  defp priority_weight(:critical), do: 1.5
  defp priority_weight(:high), do: 1.2
  defp priority_weight(:medium), do: 1.0
  defp priority_weight(:low), do: 0.8
  defp priority_weight(_), do: 1.0

  defp score_to_status(score) when score >= @compliant_threshold, do: :compliant
  defp score_to_status(score) when score >= @partial_threshold, do: :partial
  defp score_to_status(_), do: :non_compliant

  # ============================================================================
  # Findings and Recommendations
  # ============================================================================

  defp extract_findings(framework_assessments) do
    framework_assessments
    |> Enum.flat_map(fn fa ->
      fa.requirements
      |> Enum.filter(fn r -> r.status in [:non_compliant, :partial] end)
      |> Enum.map(fn r ->
        %{
          id: generate_finding_id(),
          framework: fa.framework_id,
          requirement_id: r.id,
          severity: requirement_to_severity(r),
          title: "#{r.name} - #{status_label(r.status)}",
          description:
            "Requirement #{r.id} is #{status_label(r.status)} (#{r.controls_passed}/#{r.controls_total} controls passed)",
          remediation: requirement_remediation(r)
        }
      end)
    end)
  end

  defp generate_finding_id do
    :crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower)
  end

  defp requirement_to_severity(%{priority: :critical, status: :non_compliant}), do: :critical
  defp requirement_to_severity(%{priority: :critical, status: :partial}), do: :high
  defp requirement_to_severity(%{priority: :high, status: :non_compliant}), do: :high
  defp requirement_to_severity(%{priority: :high, status: :partial}), do: :medium
  defp requirement_to_severity(%{status: :non_compliant}), do: :medium
  defp requirement_to_severity(_), do: :low

  defp status_label(:compliant), do: "Compliant"
  defp status_label(:partial), do: "Partially Compliant"
  defp status_label(:non_compliant), do: "Non-Compliant"
  defp status_label(:not_assessed), do: "Not Assessed"

  defp requirement_remediation(%{id: id}) do
    case id do
      "NIS2-RM" <> _ -> "Implement formal risk assessment process and document risk treatment decisions"
      "NIS2-IH" <> _ -> "Establish incident response procedures and test them regularly"
      "NIS2-BC" <> _ -> "Develop and test business continuity and disaster recovery plans"
      "NIS2-SC" <> _ -> "Assess and monitor supplier security posture"
      "NIS2-NS" <> _ -> "Review and secure network infrastructure"
      "NIS2-VM" <> _ -> "Implement vulnerability management program with regular scanning"
      "ZKB264-AM" <> _ -> "Maintain comprehensive asset inventory with classification"
      "ZKB264-RM" <> _ -> "Conduct regular risk assessments per NUKIB guidelines"
      "ZKB264-SC" <> _ -> "Verify supplier compliance with Czech registry data"
      "ZKB264-IR" <> _ -> "Configure NUKIB incident reporting channel"
      "ZKB264-VM" <> _ -> "Implement vulnerability scanning and patch management"
      _ -> "Address control gaps and implement required security measures"
    end
  end

  defp generate_recommendations(framework_assessments, findings) do
    # Priority recommendations based on critical gaps
    critical_recs =
      framework_assessments
      |> Enum.flat_map(& &1.critical_gaps)
      |> Enum.take(3)
      |> Enum.map(&"CRITICAL: Address #{&1}")

    # Highest severity findings
    high_severity_recs =
      findings
      |> Enum.filter(&(&1.severity in [:critical, :high]))
      |> Enum.take(5)
      |> Enum.map(& &1.remediation)

    (critical_recs ++ high_severity_recs)
    |> Enum.uniq()
    |> Enum.take(8)
  end
end
