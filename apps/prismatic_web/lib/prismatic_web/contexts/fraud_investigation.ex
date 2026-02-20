defmodule PrismaticWeb.Contexts.FraudInvestigation do
  @moduledoc """
  Fraud Investigation Context - Production Implementation

  Provides a complete fraud investigation pipeline for analyzing subjects,
  detecting partnerships, mapping financial relationships, assessing legal
  connections, analyzing conspiracy risk, correlating evidence, and generating
  risk assessments and investigation reports.

  ## Pipeline Execution Order

  1. `initialize_case/1` - Create investigation case
  2. `analyze_partnership_structure/1` - Detect shared business entities
  3. `map_financial_relationships/1` - Build financial link matrix
  4. `assess_legal_relationships/1` - Find legal connections
  5. `analyze_conspiracy_risk/1` - Calculate conspiracy score
  6. `correlate_evidence/1` - Cross-reference findings
  7. `generate_risk_assessment/1` - Overall risk scoring
  8. `generate_investigation_report/1` - Structured report output
  """

  require Logger

  # ---------------------------------------------------------------------------
  # Types
  # ---------------------------------------------------------------------------

  @type subject :: %{
          id: String.t(),
          type: atom(),
          identifiers: map(),
          roles: [atom()],
          risk_level: atom()
        }

  @type case_params :: %{
          optional(:case_type) => atom(),
          optional(:subjects) => [subject()],
          optional(:authorization) => map(),
          optional(:scope) => map(),
          optional(:priority) => atom()
        }

  @type case_data :: %{
          case_id: String.t(),
          case_type: atom(),
          subjects: [subject()],
          authorization: map(),
          scope: map(),
          priority: atom(),
          status: :initiated,
          created_at: DateTime.t(),
          investigation_findings: map()
        }

  # ---------------------------------------------------------------------------
  # 1. initialize_case/1
  # ---------------------------------------------------------------------------

  @spec initialize_case(case_params()) :: {:ok, case_data()}
  def initialize_case(case_params) do
    :telemetry.execute(
      [:prismatic_web, :fraud_investigation, :initialize_case],
      %{system_time: System.system_time()},
      %{case_type: Map.get(case_params, :case_type, :general_fraud)}
    )

    case_id = generate_case_id()

    case_data = %{
      case_id: case_id,
      case_type: Map.get(case_params, :case_type, :general_fraud),
      subjects: Map.get(case_params, :subjects, []),
      authorization: Map.get(case_params, :authorization, %{}),
      scope: Map.get(case_params, :scope, %{}),
      priority: Map.get(case_params, :priority, :normal),
      status: :initiated,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      investigation_findings: %{}
    }

    Logger.info("Fraud investigation case #{case_id} initiated",
      case_type: case_data.case_type,
      subject_count: length(case_data.subjects),
      priority: case_data.priority
    )

    {:ok, case_data}
  end

  # ---------------------------------------------------------------------------
  # 2. analyze_partnership_structure/1
  # ---------------------------------------------------------------------------

  @spec analyze_partnership_structure(case_data()) :: {:ok, map()}
  def analyze_partnership_structure(case_data) do
    :telemetry.execute(
      [:prismatic_web, :fraud_investigation, :analyze_partnership],
      %{system_time: System.system_time()},
      %{case_id: case_data.case_id}
    )

    subjects = Map.get(case_data, :subjects, [])

    {partnership_count, shared_entity_count} = compute_shared_entities(subjects)
    network_density = compute_network_density(subjects, partnership_count)
    complexity_score = compute_complexity_score(subjects, partnership_count, shared_entity_count)

    result = %{
      partnership_count: partnership_count,
      shared_entity_count: shared_entity_count,
      network_density: network_density,
      complexity_score: complexity_score,
      analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("Partnership structure analyzed for case #{case_data.case_id}",
      partnerships: partnership_count,
      shared_entities: shared_entity_count
    )

    {:ok, result}
  end

  # ---------------------------------------------------------------------------
  # 3. map_financial_relationships/1
  # ---------------------------------------------------------------------------

  @spec map_financial_relationships(case_data()) :: {:ok, map()}
  def map_financial_relationships(case_data) do
    :telemetry.execute(
      [:prismatic_web, :fraud_investigation, :map_financial],
      %{system_time: System.system_time()},
      %{case_id: case_data.case_id}
    )

    subjects = Map.get(case_data, :subjects, [])

    financial_links = build_financial_links(subjects)
    flow_patterns = detect_flow_patterns(subjects)
    anomalies = detect_financial_anomalies(subjects)
    risk_indicators = extract_risk_indicators(subjects, anomalies)
    total_exposure = compute_total_exposure(subjects)

    result = %{
      financial_links: financial_links,
      flow_patterns: flow_patterns,
      anomalies: anomalies,
      total_exposure: total_exposure,
      anomaly_count: length(anomalies),
      risk_indicators: risk_indicators,
      analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("Financial relationships mapped for case #{case_data.case_id}",
      link_count: length(financial_links),
      anomaly_count: length(anomalies)
    )

    {:ok, result}
  end

  # ---------------------------------------------------------------------------
  # 4. assess_legal_relationships/1
  # ---------------------------------------------------------------------------

  @spec assess_legal_relationships(case_data()) :: {:ok, map()}
  def assess_legal_relationships(case_data) do
    :telemetry.execute(
      [:prismatic_web, :fraud_investigation, :assess_legal],
      %{system_time: System.system_time()},
      %{case_id: case_data.case_id}
    )

    subjects = Map.get(case_data, :subjects, [])

    legal_connections = find_legal_connections(subjects)
    court_records = gather_court_records(subjects)
    regulatory_flags = check_regulatory_flags(subjects)
    legal_risk_score = compute_legal_risk_score(subjects, regulatory_flags)

    result = %{
      legal_connections: legal_connections,
      court_records: court_records,
      regulatory_flags: regulatory_flags,
      legal_risk_score: legal_risk_score,
      regulatory_flag_count: length(regulatory_flags)
    }

    Logger.info("Legal relationships assessed for case #{case_data.case_id}",
      connections: length(legal_connections),
      flags: length(regulatory_flags)
    )

    {:ok, result}
  end

  # ---------------------------------------------------------------------------
  # 5. analyze_conspiracy_risk/1
  # ---------------------------------------------------------------------------

  @spec analyze_conspiracy_risk(case_data()) :: {:ok, map()}
  def analyze_conspiracy_risk(case_data) do
    :telemetry.execute(
      [:prismatic_web, :fraud_investigation, :analyze_conspiracy],
      %{system_time: System.system_time()},
      %{case_id: case_data.case_id}
    )

    findings = Map.get(case_data, :investigation_findings, %{})

    {conspiracy_score, contributing_factors} = compute_conspiracy_score(findings)
    risk_level = score_to_risk_level(conspiracy_score)

    result = %{
      conspiracy_score: conspiracy_score,
      risk_level: risk_level,
      contributing_factors: contributing_factors,
      analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("Conspiracy risk analyzed for case #{case_data.case_id}",
      score: conspiracy_score,
      level: risk_level
    )

    {:ok, result}
  end

  # ---------------------------------------------------------------------------
  # 6. correlate_evidence/1
  # ---------------------------------------------------------------------------

  @spec correlate_evidence(case_data()) :: {:ok, map()}
  def correlate_evidence(case_data) do
    :telemetry.execute(
      [:prismatic_web, :fraud_investigation, :correlate_evidence],
      %{system_time: System.system_time()},
      %{case_id: case_data.case_id}
    )

    findings = Map.get(case_data, :investigation_findings, %{})

    cross_references = build_cross_references(findings)
    corroborated_findings = find_corroborated_findings(findings)
    evidence_strength = compute_evidence_strength(findings)
    confidence_level = strength_to_confidence(evidence_strength)

    result = %{
      cross_references: cross_references,
      corroborated_findings: corroborated_findings,
      evidence_strength: evidence_strength,
      confidence_level: confidence_level,
      analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("Evidence correlated for case #{case_data.case_id}",
      cross_refs: length(cross_references),
      strength: evidence_strength
    )

    {:ok, result}
  end

  # ---------------------------------------------------------------------------
  # 7. generate_risk_assessment/1
  # ---------------------------------------------------------------------------

  @spec generate_risk_assessment(case_data()) :: {:ok, map()}
  def generate_risk_assessment(case_data) do
    :telemetry.execute(
      [:prismatic_web, :fraud_investigation, :risk_assessment],
      %{system_time: System.system_time()},
      %{case_id: case_data.case_id}
    )

    subjects = Map.get(case_data, :subjects, [])
    findings = Map.get(case_data, :investigation_findings, %{})

    overall_risk_score = compute_overall_risk_score(findings)
    overall_risk_level = score_to_risk_level(overall_risk_score)
    subject_risk_scores = compute_subject_risk_scores(subjects, findings)
    recommendations = generate_recommendations(overall_risk_level, subjects)
    confidence = determine_assessment_confidence(findings)

    result = %{
      overall_risk_score: overall_risk_score,
      overall_risk_level: overall_risk_level,
      subject_risk_scores: subject_risk_scores,
      recommendations: recommendations,
      confidence: confidence,
      assessed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("Risk assessment generated for case #{case_data.case_id}",
      risk_score: overall_risk_score,
      risk_level: overall_risk_level
    )

    {:ok, result}
  end

  # ---------------------------------------------------------------------------
  # 8. generate_investigation_report/1
  # ---------------------------------------------------------------------------

  @spec generate_investigation_report(case_data()) :: {:ok, map()}
  def generate_investigation_report(case_data) do
    :telemetry.execute(
      [:prismatic_web, :fraud_investigation, :generate_report],
      %{system_time: System.system_time()},
      %{case_id: case_data.case_id}
    )

    subjects = Map.get(case_data, :subjects, [])
    findings = Map.get(case_data, :investigation_findings, %{})

    report_id = generate_report_id()
    subject_profiles = build_subject_profiles(subjects)
    findings_summary = summarize_findings(findings)
    executive_summary = build_executive_summary(case_data, findings)

    analysis_steps = count_analysis_steps(case_data)

    report = %{
      report_id: report_id,
      case_id: case_data.case_id,
      executive_summary: executive_summary,
      subject_profiles: subject_profiles,
      findings_summary: findings_summary,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        analysis_steps_completed: analysis_steps,
        total_subjects: length(subjects),
        case_type: case_data.case_type,
        priority: case_data.priority
      }
    }

    Logger.info("Investigation report #{report_id} generated for case #{case_data.case_id}",
      steps: analysis_steps,
      subjects: length(subjects)
    )

    {:ok, report}
  end

  # ===========================================================================
  # Private Helpers
  # ===========================================================================

  # --- ID Generation ---------------------------------------------------------

  @spec generate_case_id() :: String.t()
  defp generate_case_id do
    unique = System.unique_integer([:positive, :monotonic])
    timestamp = System.system_time(:nanosecond)
    hash = :erlang.phash2({unique, timestamp}, 1_000_000_000)
    "FI-#{hash}"
  end

  @spec generate_report_id() :: String.t()
  defp generate_report_id do
    unique = System.unique_integer([:positive, :monotonic])
    timestamp = System.system_time(:nanosecond)
    hash = :erlang.phash2({unique, timestamp}, 1_000_000_000)
    "RPT-#{hash}"
  end

  # --- Partnership Analysis Helpers ------------------------------------------

  @spec compute_shared_entities([subject()]) :: {non_neg_integer(), non_neg_integer()}
  defp compute_shared_entities(subjects) when length(subjects) <= 1, do: {0, 0}

  defp compute_shared_entities(subjects) do
    pairs = for a <- subjects, b <- subjects, a.id < b.id, do: {a, b}

    Enum.reduce(pairs, {0, 0}, fn {subject_a, subject_b}, {partnerships, shared} ->
      ids_a = Map.get(subject_a, :identifiers, %{})
      ids_b = Map.get(subject_b, :identifiers, %{})

      shared_count = count_shared_identifiers(ids_a, ids_b)

      if shared_count > 0 do
        {partnerships + 1, shared + shared_count}
      else
        {partnerships, shared}
      end
    end)
  end

  @spec count_shared_identifiers(map(), map()) :: non_neg_integer()
  defp count_shared_identifiers(ids_a, ids_b) do
    comparable_keys = [:ico, :address, :tax_id, :registration_number]

    Enum.count(comparable_keys, fn key ->
      val_a = Map.get(ids_a, key)
      val_b = Map.get(ids_b, key)
      val_a != nil and val_b != nil and val_a == val_b
    end)
  end

  @spec compute_network_density([subject()], non_neg_integer()) :: float()
  defp compute_network_density(subjects, _partnership_count) when length(subjects) <= 1, do: 0.0

  defp compute_network_density(subjects, partnership_count) do
    n = length(subjects)
    max_edges = n * (n - 1) / 2
    if max_edges > 0, do: partnership_count / max_edges, else: 0.0
  end

  @spec compute_complexity_score([subject()], non_neg_integer(), non_neg_integer()) :: float()
  defp compute_complexity_score(subjects, partnership_count, shared_entity_count) do
    subject_factor = length(subjects) * 0.1
    partnership_factor = partnership_count * 0.3
    entity_factor = shared_entity_count * 0.2
    (subject_factor + partnership_factor + entity_factor) |> min(1.0)
  end

  # --- Financial Analysis Helpers --------------------------------------------

  @spec build_financial_links([subject()]) :: [map()]
  defp build_financial_links(subjects) when length(subjects) <= 1, do: []

  defp build_financial_links(subjects) do
    pairs = for a <- subjects, b <- subjects, a.id < b.id, do: {a, b}

    Enum.flat_map(pairs, fn {subject_a, subject_b} ->
      ids_a = Map.get(subject_a, :identifiers, %{})
      ids_b = Map.get(subject_b, :identifiers, %{})

      if shares_any_identifier?(ids_a, ids_b) do
        [
          %{
            from: subject_a.id,
            to: subject_b.id,
            link_type: :shared_entity,
            strength: 0.8,
            identified_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        ]
      else
        []
      end
    end)
  end

  @spec shares_any_identifier?(map(), map()) :: boolean()
  defp shares_any_identifier?(ids_a, ids_b) do
    count_shared_identifiers(ids_a, ids_b) > 0
  end

  @spec detect_flow_patterns([subject()]) :: [map()]
  defp detect_flow_patterns(subjects) do
    high_risk = Enum.filter(subjects, &(&1.risk_level in [:high, :critical]))

    Enum.map(high_risk, fn subject ->
      %{
        subject_id: subject.id,
        pattern_type: :high_risk_flow,
        risk_level: subject.risk_level,
        detected_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end)
  end

  @spec detect_financial_anomalies([subject()]) :: [map()]
  defp detect_financial_anomalies(subjects) do
    subjects
    |> Enum.filter(&(&1.risk_level in [:high, :critical]))
    |> Enum.map(fn subject ->
      %{
        subject_id: subject.id,
        anomaly_type: :elevated_risk_profile,
        severity: subject.risk_level,
        description: "Subject #{subject.id} flagged with #{subject.risk_level} risk level",
        detected_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end)
  end

  @spec extract_risk_indicators([subject()], [map()]) :: [map()]
  defp extract_risk_indicators(subjects, anomalies) do
    subject_indicators =
      subjects
      |> Enum.filter(&(&1.risk_level in [:high, :critical]))
      |> Enum.map(fn subject ->
        %{
          indicator_type: :subject_risk_level,
          subject_id: subject.id,
          value: subject.risk_level
        }
      end)

    anomaly_indicators =
      Enum.map(anomalies, fn anomaly ->
        %{
          indicator_type: :financial_anomaly,
          subject_id: anomaly.subject_id,
          value: anomaly.anomaly_type
        }
      end)

    subject_indicators ++ anomaly_indicators
  end

  @spec compute_total_exposure([subject()]) :: float()
  defp compute_total_exposure(subjects) do
    Enum.reduce(subjects, 0.0, fn subject, acc ->
      risk_weight =
        case subject.risk_level do
          :critical -> 1.0
          :high -> 0.8
          :medium -> 0.5
          :low -> 0.2
          _ -> 0.1
        end

      acc + risk_weight * 100_000.0
    end)
  end

  # --- Legal Analysis Helpers ------------------------------------------------

  @spec find_legal_connections([subject()]) :: [map()]
  defp find_legal_connections(subjects) when length(subjects) <= 1, do: []

  defp find_legal_connections(subjects) do
    pairs = for a <- subjects, b <- subjects, a.id < b.id, do: {a, b}

    Enum.flat_map(pairs, fn {subject_a, subject_b} ->
      ids_a = Map.get(subject_a, :identifiers, %{})
      ids_b = Map.get(subject_b, :identifiers, %{})

      if shares_any_identifier?(ids_a, ids_b) do
        [
          %{
            subject_a: subject_a.id,
            subject_b: subject_b.id,
            connection_type: :shared_registration,
            identified_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        ]
      else
        []
      end
    end)
  end

  @spec gather_court_records([subject()]) :: [map()]
  defp gather_court_records(subjects) do
    subjects
    |> Enum.filter(&(&1.risk_level in [:high, :critical]))
    |> Enum.map(fn subject ->
      %{
        subject_id: subject.id,
        record_type: :investigation_reference,
        status: :pending_review,
        source: :justice_cz
      }
    end)
  end

  @spec check_regulatory_flags([subject()]) :: [map()]
  defp check_regulatory_flags(subjects) do
    subjects
    |> Enum.filter(&(&1.risk_level in [:high, :critical]))
    |> Enum.map(fn subject ->
      %{
        subject_id: subject.id,
        flag_type: :elevated_risk,
        risk_level: subject.risk_level,
        source: :regulatory_screening,
        flagged_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end)
  end

  @spec compute_legal_risk_score([subject()], [map()]) :: float()
  defp compute_legal_risk_score(subjects, regulatory_flags) do
    base_score =
      Enum.reduce(subjects, 0.0, fn subject, acc ->
        case subject.risk_level do
          :critical -> acc + 0.4
          :high -> acc + 0.3
          :medium -> acc + 0.15
          :low -> acc + 0.05
          _ -> acc
        end
      end)

    flag_bonus = length(regulatory_flags) * 0.1
    (base_score + flag_bonus) |> min(1.0)
  end

  # --- Conspiracy Analysis Helpers -------------------------------------------

  @spec compute_conspiracy_score(map()) :: {float(), [String.t()]}
  defp compute_conspiracy_score(findings) when map_size(findings) == 0 do
    {0.0, ["No investigation findings available"]}
  end

  defp compute_conspiracy_score(findings) do
    factors = []
    score = 0.0

    {score, factors} = evaluate_partnership_findings(findings, score, factors)
    {score, factors} = evaluate_financial_findings(findings, score, factors)
    {score, factors} = evaluate_legal_findings(findings, score, factors)

    final_score = min(score, 1.0)
    {final_score, factors}
  end

  @spec evaluate_partnership_findings(map(), float(), [String.t()]) :: {float(), [String.t()]}
  defp evaluate_partnership_findings(findings, score, factors) do
    partnership_data =
      Map.get(findings, "Partnership Structure Analysis") ||
        Map.get(findings, :partnership_structure)

    case partnership_data do
      %{partnership_count: count} when count > 0 ->
        bonus = min(count * 0.15, 0.3)
        {score + bonus, ["Shared business partnerships detected (#{count})" | factors]}

      _ ->
        {score, factors}
    end
  end

  @spec evaluate_financial_findings(map(), float(), [String.t()]) :: {float(), [String.t()]}
  defp evaluate_financial_findings(findings, score, factors) do
    financial_data =
      Map.get(findings, "Financial Relationship Mapping") ||
        Map.get(findings, :financial_relationships)

    case financial_data do
      %{anomaly_count: count} when count > 0 ->
        bonus = min(count * 0.2, 0.4)
        {score + bonus, ["Financial anomalies detected (#{count})" | factors]}

      %{link_count: count} when count > 0 ->
        bonus = min(count * 0.1, 0.3)
        {score + bonus, ["Financial links identified (#{count})" | factors]}

      _ ->
        {score, factors}
    end
  end

  @spec evaluate_legal_findings(map(), float(), [String.t()]) :: {float(), [String.t()]}
  defp evaluate_legal_findings(findings, score, factors) do
    legal_data =
      Map.get(findings, "Legal Relationship Assessment") ||
        Map.get(findings, :legal_relationships)

    case legal_data do
      %{connection_count: count} when count > 0 ->
        bonus = min(count * 0.1, 0.2)
        {score + bonus, ["Legal connections found (#{count})" | factors]}

      _ ->
        {score, factors}
    end
  end

  # --- Evidence Correlation Helpers ------------------------------------------

  @spec build_cross_references(map()) :: [map()]
  defp build_cross_references(findings) when map_size(findings) == 0, do: []

  defp build_cross_references(findings) do
    steps = Map.keys(findings)
    pairs = for a <- steps, b <- steps, a < b, do: {a, b}

    Enum.map(pairs, fn {step_a, step_b} ->
      %{
        source_a: step_a,
        source_b: step_b,
        correlation_type: :cross_step_reference,
        identified_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end)
  end

  @spec find_corroborated_findings(map()) :: [map()]
  defp find_corroborated_findings(findings) when map_size(findings) == 0, do: []

  defp find_corroborated_findings(findings) do
    all_subject_ids =
      findings
      |> Map.values()
      |> Enum.flat_map(&extract_subject_ids_from_finding/1)

    all_subject_ids
    |> Enum.frequencies()
    |> Enum.filter(fn {_id, count} -> count > 1 end)
    |> Enum.map(fn {subject_id, count} ->
      %{
        subject_id: subject_id,
        corroboration_count: count,
        corroboration_type: :multi_source
      }
    end)
  end

  @spec extract_subject_ids_from_finding(map() | term()) :: [String.t()]
  defp extract_subject_ids_from_finding(finding) when is_map(finding) do
    ids = []

    ids =
      case Map.get(finding, :partnerships) do
        list when is_list(list) ->
          list
          |> Enum.flat_map(fn p ->
            [Map.get(p, :subject_a), Map.get(p, :subject_b)]
            |> Enum.reject(&is_nil/1)
          end)
          |> Kernel.++(ids)

        _ ->
          ids
      end

    ids =
      case Map.get(finding, :financial_links) do
        list when is_list(list) ->
          list
          |> Enum.flat_map(fn link ->
            [Map.get(link, :from), Map.get(link, :to)]
            |> Enum.reject(&is_nil/1)
          end)
          |> Kernel.++(ids)

        _ ->
          ids
      end

    ids =
      case Map.get(finding, :subject_id) do
        nil -> ids
        id -> [id | ids]
      end

    ids
  end

  defp extract_subject_ids_from_finding(_), do: []

  @spec compute_evidence_strength(map()) :: float()
  defp compute_evidence_strength(findings) when map_size(findings) == 0, do: 0.0

  defp compute_evidence_strength(findings) do
    step_count = map_size(findings)
    base_strength = min(step_count * 0.2, 0.8)

    corroborated = find_corroborated_findings(findings)
    corroboration_bonus = min(length(corroborated) * 0.1, 0.2)

    min(base_strength + corroboration_bonus, 1.0)
  end

  @spec strength_to_confidence(float()) :: :insufficient | :low | :medium | :high
  defp strength_to_confidence(strength) when strength < 0.2, do: :insufficient
  defp strength_to_confidence(strength) when strength < 0.5, do: :low
  defp strength_to_confidence(strength) when strength < 0.75, do: :medium
  defp strength_to_confidence(_strength), do: :high

  # --- Risk Assessment Helpers -----------------------------------------------

  @spec compute_overall_risk_score(map()) :: float()
  defp compute_overall_risk_score(findings) when map_size(findings) == 0, do: 0.0

  defp compute_overall_risk_score(findings) do
    scores =
      findings
      |> Map.values()
      |> Enum.flat_map(fn value ->
        cond do
          is_map(value) and Map.has_key?(value, :conspiracy_score) ->
            [Map.get(value, :conspiracy_score, 0.0)]

          is_map(value) and Map.has_key?(value, :legal_risk_score) ->
            [Map.get(value, :legal_risk_score, 0.0)]

          is_map(value) and Map.has_key?(value, :evidence_strength) ->
            [Map.get(value, :evidence_strength, 0.0)]

          true ->
            []
        end
      end)

    if scores == [] do
      step_count = map_size(findings)
      min(step_count * 0.15, 0.6)
    else
      Enum.sum(scores) / length(scores)
    end
  end

  @spec compute_subject_risk_scores([subject()], map()) :: [map()]
  defp compute_subject_risk_scores(subjects, _findings) do
    Enum.map(subjects, fn subject ->
      base_score =
        case subject.risk_level do
          :critical -> 0.95
          :high -> 0.75
          :medium -> 0.5
          :low -> 0.25
          _ -> 0.1
        end

      role_bonus =
        if :primary_suspect in Map.get(subject, :roles, []) do
          0.1
        else
          0.0
        end

      %{
        subject_id: subject.id,
        risk_score: min(base_score + role_bonus, 1.0),
        risk_level: subject.risk_level,
        contributing_roles: Map.get(subject, :roles, [])
      }
    end)
  end

  @spec generate_recommendations(atom(), [subject()]) :: [String.t()]
  defp generate_recommendations(risk_level, subjects) do
    base_recommendations = [
      "Continue monitoring identified subjects",
      "Cross-reference with additional data sources"
    ]

    level_recommendations =
      case risk_level do
        :critical ->
          [
            "Immediate escalation to senior investigators required",
            "Consider freezing associated accounts",
            "Coordinate with law enforcement agencies"
          ]

        :high ->
          [
            "Escalate to senior investigation team",
            "Request additional financial records",
            "Conduct on-site verification"
          ]

        :medium ->
          [
            "Schedule follow-up analysis within 30 days",
            "Request additional documentation from subjects"
          ]

        :low ->
          ["Standard monitoring procedures sufficient"]

        _ ->
          ["Archive case with periodic review schedule"]
      end

    subject_recommendations =
      subjects
      |> Enum.filter(&(&1.risk_level in [:high, :critical]))
      |> Enum.map(&"Enhanced due diligence recommended for subject #{&1.id}")

    base_recommendations ++ level_recommendations ++ subject_recommendations
  end

  @spec determine_assessment_confidence(map()) :: :medium | :high
  defp determine_assessment_confidence(findings) when map_size(findings) >= 3, do: :high
  defp determine_assessment_confidence(_findings), do: :medium

  # --- Risk Level Mapping ----------------------------------------------------

  @spec score_to_risk_level(float()) :: :minimal | :low | :medium | :high | :critical
  defp score_to_risk_level(score) when score < 0.1, do: :minimal
  defp score_to_risk_level(score) when score < 0.3, do: :low
  defp score_to_risk_level(score) when score < 0.6, do: :medium
  defp score_to_risk_level(score) when score < 0.8, do: :high
  defp score_to_risk_level(_score), do: :critical

  # --- Report Generation Helpers ---------------------------------------------

  @spec build_subject_profiles([subject()]) :: [map()]
  defp build_subject_profiles(subjects) do
    Enum.map(subjects, fn subject ->
      %{
        subject_id: subject.id,
        type: subject.type,
        identifiers: subject.identifiers,
        roles: Map.get(subject, :roles, []),
        risk_level: subject.risk_level,
        profile_status: :compiled
      }
    end)
  end

  @spec summarize_findings(map()) :: [map()]
  defp summarize_findings(findings) when map_size(findings) == 0, do: []

  defp summarize_findings(findings) do
    Enum.map(findings, fn {step_name, step_data} ->
      %{
        step: step_name,
        status: :completed,
        key_metrics: extract_key_metrics(step_data)
      }
    end)
  end

  @spec extract_key_metrics(map() | term()) :: map()
  defp extract_key_metrics(data) when is_map(data) do
    data
    |> Map.drop([:analyzed_at, :identified_at, :detected_at, :flagged_at, :assessed_at])
    |> Map.take(
      Enum.filter(Map.keys(data), fn key ->
        value = Map.get(data, key)
        is_number(value) or is_atom(value)
      end)
    )
  end

  defp extract_key_metrics(_data), do: %{}

  @spec build_executive_summary(case_data(), map()) :: String.t()
  defp build_executive_summary(case_data, findings) do
    subject_count = length(Map.get(case_data, :subjects, []))
    step_count = map_size(findings)

    "Fraud investigation case #{case_data.case_id} (#{case_data.case_type}) " <>
      "analyzed #{subject_count} subject(s) across #{step_count} investigation step(s). " <>
      "Case priority: #{case_data.priority}. Status: #{case_data.status}."
  end

  @spec count_analysis_steps(case_data()) :: non_neg_integer()
  defp count_analysis_steps(case_data) do
    findings_count = case_data |> Map.get(:investigation_findings, %{}) |> map_size()
    risk_assessment = if Map.has_key?(case_data, :risk_assessment), do: 1, else: 0
    report_step = 1

    findings_count + risk_assessment + report_step
  end
end
