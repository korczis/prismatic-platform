defmodule PrismaticOsintCore.Intelligence.AnalysisPatterns do
  @moduledoc """
  Epistemic OSINT Analysis Patterns.

  Provides structured analytical frameworks for intelligence investigations,
  implementing established intelligence analysis methodologies adapted for
  OSINT due diligence.

  ## Analysis Frameworks

  - **ACH (Analysis of Competing Hypotheses)** - Evaluate multiple hypotheses against evidence
  - **Structured Analytic Techniques (SATs)** - Key assumptions check, devil's advocacy
  - **Link Analysis** - Identify relationships and networks
  - **Pattern-of-Life Analysis** - Behavioral pattern detection
  - **Gap Analysis** - Identify intelligence gaps requiring collection

  ## NABLA Integration

  All analysis patterns enforce:
  - Signal Plurality: Every conclusion requires multiple independent signals
  - Contradiction Preservation: Competing hypotheses maintained until resolution
  - Provenance Mandatory: Every analytical step traceable to source evidence
  - Unknown Valid: Explicitly tracking what is NOT known

  ## Usage

      # ACH analysis
      {:ok, result} = AnalysisPatterns.competing_hypotheses(hypotheses, evidence)

      # Gap analysis
      {:ok, gaps} = AnalysisPatterns.identify_gaps(findings, required_coverage)

      # Key assumptions check
      {:ok, checked} = AnalysisPatterns.key_assumptions_check(assessment)
  """

  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  # ===========================================================================
  # Type Definitions
  # ===========================================================================

  @typedoc "A hypothesis to evaluate"
  @type hypothesis :: %{
          id: String.t(),
          description: String.t(),
          category: atom(),
          prior_probability: float()
        }

  @typedoc "Evidence item for ACH"
  @type evidence_item :: %{
          id: String.t(),
          description: String.t(),
          source: String.t(),
          reliability: float(),
          diagnosticity: %{String.t() => :consistent | :inconsistent | :neutral}
        }

  @typedoc "ACH result"
  @type ach_result :: %{
          hypotheses: [hypothesis_score()],
          evidence_matrix: [[atom()]],
          winning_hypothesis: hypothesis_score() | nil,
          confidence: float(),
          key_discriminators: [evidence_item()],
          analysis_notes: [String.t()]
        }

  @typedoc "Scored hypothesis"
  @type hypothesis_score :: %{
          hypothesis: hypothesis(),
          consistency_score: float(),
          inconsistency_count: non_neg_integer(),
          weighted_score: float(),
          rank: pos_integer()
        }

  @typedoc "Intelligence gap"
  @type intelligence_gap :: %{
          domain: atom(),
          description: String.t(),
          priority: :critical | :high | :medium | :low,
          current_coverage: float(),
          required_coverage: float(),
          collection_suggestions: [String.t()]
        }

  # ===========================================================================
  # Public API - Analysis of Competing Hypotheses (ACH)
  # ===========================================================================

  @doc """
  Perform Analysis of Competing Hypotheses (ACH).

  ACH is a structured analytic technique that evaluates multiple hypotheses
  against available evidence. Instead of looking for confirming evidence,
  it focuses on finding evidence that discriminates between hypotheses.

  ## How ACH Works

  1. Define hypotheses (possible explanations)
  2. List evidence items with reliability ratings
  3. For each evidence-hypothesis pair, assess: consistent, inconsistent, or neutral
  4. Focus on inconsistencies - the hypothesis with FEWEST inconsistencies wins
  5. Identify key discriminating evidence

  ## Parameters

  - `hypotheses` - List of hypotheses to evaluate
  - `evidence` - List of evidence items with diagnosticity ratings

  ## Returns

  `{:ok, ach_result()}` with ranked hypotheses and analysis.

  ## Examples

      hypotheses = [
        %{id: "h1", description: "Company is legitimate", category: :identity, prior_probability: 0.7},
        %{id: "h2", description: "Company is shell entity", category: :identity, prior_probability: 0.3}
      ]

      evidence = [
        %{id: "e1", description: "Active in ARES registry", source: "ARES",
          reliability: 0.95, diagnosticity: %{"h1" => :consistent, "h2" => :neutral}},
        %{id: "e2", description: "No employees found", source: "CSU",
          reliability: 0.80, diagnosticity: %{"h1" => :inconsistent, "h2" => :consistent}}
      ]

      {:ok, result} = AnalysisPatterns.competing_hypotheses(hypotheses, evidence)
  """
  @spec competing_hypotheses([hypothesis()], [evidence_item()]) :: {:ok, ach_result()}
  def competing_hypotheses(hypotheses, evidence)
      when is_list(hypotheses) and is_list(evidence) do
    # Build evidence matrix
    matrix =
      Enum.map(evidence, fn e ->
        Enum.map(hypotheses, fn h ->
          Map.get(e.diagnosticity, h.id, :neutral)
        end)
      end)

    # Score each hypothesis
    scored_hypotheses =
      hypotheses
      |> Enum.with_index()
      |> Enum.map(fn {hypothesis, h_index} ->
        # Count weighted consistency/inconsistency
        {consistent_count, inconsistent_count, _neutral_count} =
          evidence
          |> Enum.reduce({0.0, 0, 0}, fn evidence_item, {cons, incons, neut} ->
            rating = Map.get(evidence_item.diagnosticity, hypothesis.id, :neutral)
            weight = evidence_item.reliability

            case rating do
              :consistent -> {cons + weight, incons, neut}
              :inconsistent -> {cons, incons + 1, neut}
              :neutral -> {cons, incons, neut + 1}
            end
          end)

        # ACH: fewer inconsistencies = better hypothesis
        weighted_score =
          if evidence != [] do
            consistent_count / length(evidence) -
              inconsistent_count * 0.3 +
              hypothesis.prior_probability * 0.1
          else
            hypothesis.prior_probability
          end

        %{
          hypothesis: hypothesis,
          consistency_score: Float.round(consistent_count, 3),
          inconsistency_count: inconsistent_count,
          weighted_score: Float.round(weighted_score, 4),
          column_index: h_index,
          rank: 0
        }
      end)
      |> Enum.sort_by(& &1.weighted_score, :desc)
      |> Enum.with_index(1)
      |> Enum.map(fn {h, rank} -> %{h | rank: rank} end)

    # Identify key discriminating evidence
    key_discriminators =
      evidence
      |> Enum.filter(fn e ->
        ratings = Map.values(e.diagnosticity)
        # Evidence is discriminating if it has both consistent and inconsistent ratings
        :consistent in ratings and :inconsistent in ratings
      end)
      |> Enum.sort_by(& &1.reliability, :desc)

    # Determine winner and confidence
    winning = List.first(scored_hypotheses)

    confidence =
      case scored_hypotheses do
        [first, second | _] ->
          gap = first.weighted_score - second.weighted_score

          cond do
            gap > 0.5 -> 0.9
            gap > 0.3 -> 0.75
            gap > 0.1 -> 0.6
            true -> 0.4
          end

        [_single] ->
          0.5

        [] ->
          0.0
      end

    # Generate analysis notes
    analysis_notes = generate_ach_notes(scored_hypotheses, key_discriminators, confidence)

    result = %{
      hypotheses: scored_hypotheses,
      evidence_matrix: matrix,
      winning_hypothesis: winning,
      confidence: confidence,
      key_discriminators: key_discriminators,
      analysis_notes: analysis_notes
    }

    {:ok, result}
  end

  # ===========================================================================
  # Public API - Intelligence Gap Analysis
  # ===========================================================================

  @doc """
  Identify intelligence gaps in current findings coverage.

  Analyzes what information is available vs. what is needed for a complete
  assessment, identifying specific collection requirements.

  ## Required Coverage Domains

  - `:identity` - Basic entity identification and verification
  - `:legal` - Legal status, registrations, court records
  - `:financial` - Financial health, filings, accounts
  - `:ownership` - Beneficial ownership chain
  - `:sanctions` - Sanctions and PEP screening
  - `:reputation` - Media coverage, adverse news
  - `:network` - Infrastructure and digital presence

  ## Examples

      findings = [
        Finding.new(title: "ARES Registration", category: :identity, ...),
        Finding.new(title: "Court Record", category: :legal, ...)
      ]

      {:ok, gaps} = AnalysisPatterns.identify_gaps(findings)
      # => [%{domain: :financial, priority: :high, current_coverage: 0.0, ...}]
  """
  @spec identify_gaps([Finding.t()], keyword()) :: {:ok, [intelligence_gap()]}
  def identify_gaps(findings, opts \\ []) when is_list(findings) do
    standard = Keyword.get(opts, :standard, :edd)

    required_domains = get_required_domains(standard)

    # Calculate current coverage per domain
    current_coverage =
      findings
      |> Enum.group_by(& &1.category)
      |> Map.new(fn {category, category_findings} ->
        coverage = calculate_domain_coverage(category, category_findings)
        {category, coverage}
      end)

    # Identify gaps
    gaps =
      required_domains
      |> Enum.map(fn {domain, required} ->
        current = Map.get(current_coverage, domain, 0.0)
        gap = max(required - current, 0.0)

        if gap > 0.0 do
          %{
            domain: domain,
            description: gap_description(domain, current, required),
            priority: gap_priority(gap, domain),
            current_coverage: Float.round(current, 2),
            required_coverage: required,
            collection_suggestions: suggest_collection(domain, findings)
          }
        end
      end)
      |> Enum.filter(&(&1 != nil))
      |> Enum.sort_by(fn gap -> priority_order(gap.priority) end)

    {:ok, gaps}
  end

  # ===========================================================================
  # Public API - Key Assumptions Check
  # ===========================================================================

  @doc """
  Perform Key Assumptions Check on an assessment.

  Identifies the key assumptions underlying an assessment and evaluates
  their validity, helping to avoid analytical blind spots.

  ## Examples

      assessment = %{
        conclusions: ["Company is low risk"],
        evidence: findings,
        risk_score: 0.2
      }
      {:ok, checked} = AnalysisPatterns.key_assumptions_check(assessment)
  """
  @spec key_assumptions_check(map()) :: {:ok, map()}
  def key_assumptions_check(assessment) when is_map(assessment) do
    evidence = Map.get(assessment, :evidence, [])
    risk_score = Map.get(assessment, :risk_score, 0.5)

    assumptions = extract_implicit_assumptions(evidence, risk_score)

    checked_assumptions =
      assumptions
      |> Enum.map(fn assumption ->
        validity = assess_assumption_validity(assumption, evidence)

        Map.merge(assumption, %{
          validity: validity,
          checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })
      end)

    vulnerable_assumptions =
      checked_assumptions
      |> Enum.filter(fn a -> a.validity < 0.6 end)

    result = %{
      assumptions: checked_assumptions,
      total_assumptions: length(checked_assumptions),
      vulnerable_count: length(vulnerable_assumptions),
      vulnerable_assumptions: vulnerable_assumptions,
      overall_robustness:
        if checked_assumptions != [] do
          checked_assumptions
          |> Enum.map(& &1.validity)
          |> Enum.sum()
          |> Kernel./(length(checked_assumptions))
          |> Float.round(3)
        else
          1.0
        end,
      recommendation:
        if vulnerable_assumptions != [] do
          "Assessment has #{length(vulnerable_assumptions)} vulnerable assumption(s). Consider additional collection to strengthen analytical basis."
        else
          "Key assumptions appear well-supported by available evidence."
        end
    }

    {:ok, result}
  end

  # ===========================================================================
  # Public API - Pattern of Life Analysis
  # ===========================================================================

  @doc """
  Detect behavioral patterns from temporal finding data.

  Identifies recurring patterns in entity activity that may indicate
  risk or provide investigative leads.

  ## Patterns Detected

  - Activity clustering (bursts of activity)
  - Regular cadence patterns (e.g., quarterly filings)
  - Anomalous gaps in expected activity
  - Seasonal patterns

  ## Examples

      {:ok, patterns} = AnalysisPatterns.detect_behavioral_patterns(findings)
  """
  @spec detect_behavioral_patterns([Finding.t()]) :: {:ok, map()}
  def detect_behavioral_patterns(findings) when is_list(findings) do
    timestamped =
      findings
      |> Enum.filter(fn f -> f.inserted_at != nil end)
      |> Enum.sort_by(fn f -> DateTime.to_unix(f.inserted_at) end)

    patterns = %{
      activity_clusters: detect_activity_clusters(timestamped),
      category_patterns: detect_category_patterns(timestamped),
      risk_trajectory: calculate_risk_trajectory(timestamped),
      anomalies: detect_temporal_anomalies(timestamped),
      analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, patterns}
  end

  # ===========================================================================
  # Private Functions - ACH
  # ===========================================================================

  defp generate_ach_notes(scored_hypotheses, key_discriminators, confidence) do
    notes = []

    # Note about confidence level
    notes =
      case confidence do
        c when c >= 0.8 ->
          ["HIGH CONFIDENCE: Strong discrimination between hypotheses" | notes]

        c when c >= 0.6 ->
          [
            "MODERATE CONFIDENCE: Some discrimination, but competing hypotheses remain viable"
            | notes
          ]

        _ ->
          [
            "LOW CONFIDENCE: Insufficient discrimination between hypotheses. Additional evidence needed."
            | notes
          ]
      end

    # Note about key discriminators
    notes =
      if key_discriminators != [] do
        disc_names = Enum.map(key_discriminators, & &1.description) |> Enum.join(", ")

        [
          "Key discriminating evidence: #{disc_names}"
          | notes
        ]
      else
        [
          "WARNING: No discriminating evidence found. All evidence is equally consistent with multiple hypotheses."
          | notes
        ]
      end

    # Note about close competitors
    notes =
      case scored_hypotheses do
        [h1, h2 | _] when abs(h1.weighted_score - h2.weighted_score) < 0.1 ->
          [
            "ATTENTION: Top two hypotheses are nearly indistinguishable (score gap: #{Float.round(abs(h1.weighted_score - h2.weighted_score), 3)}). Seek discriminating evidence."
            | notes
          ]

        _ ->
          notes
      end

    Enum.reverse(notes)
  end

  # ===========================================================================
  # Private Functions - Gap Analysis
  # ===========================================================================

  defp get_required_domains(:edd) do
    # Enhanced Due Diligence requirements
    %{
      identity: 0.8,
      legal: 0.7,
      financial: 0.6,
      relationships: 0.6,
      reputation: 0.5,
      technical: 0.3,
      activity: 0.4
    }
  end

  defp get_required_domains(:sdd) do
    # Simplified Due Diligence
    %{
      identity: 0.6,
      legal: 0.5,
      financial: 0.3,
      relationships: 0.2,
      reputation: 0.2,
      technical: 0.1,
      activity: 0.2
    }
  end

  defp get_required_domains(_standard) do
    # Standard Due Diligence
    %{
      identity: 0.7,
      legal: 0.6,
      financial: 0.5,
      relationships: 0.4,
      reputation: 0.3,
      technical: 0.2,
      activity: 0.3
    }
  end

  defp calculate_domain_coverage(category, findings) do
    # Score based on: number of findings, confidence, source diversity
    finding_count = length(findings)
    avg_confidence = Enum.map(findings, & &1.confidence) |> average()

    source_diversity =
      findings
      |> Enum.map(& &1.source_type)
      |> Enum.uniq()
      |> length()

    count_score = min(finding_count / 5.0, 1.0)
    confidence_score = avg_confidence
    diversity_score = min(source_diversity / 3.0, 1.0)

    _category = category

    (count_score * 0.4 + confidence_score * 0.4 + diversity_score * 0.2)
    |> Float.round(3)
  end

  defp gap_description(domain, current, required) do
    domain_name = Atom.to_string(domain) |> String.replace("_", " ") |> String.capitalize()

    "#{domain_name} coverage at #{Float.round(current * 100, 1)}%, requires #{Float.round(required * 100, 1)}%"
  end

  defp gap_priority(gap, domain) do
    cond do
      gap > 0.5 and domain in [:identity, :legal] -> :critical
      gap > 0.3 and domain in [:identity, :legal, :financial] -> :high
      gap > 0.2 -> :medium
      true -> :low
    end
  end

  defp priority_order(:critical), do: 0
  defp priority_order(:high), do: 1
  defp priority_order(:medium), do: 2
  defp priority_order(:low), do: 3

  defp suggest_collection(domain, _existing_findings) do
    case domain do
      :identity ->
        [
          "Query business registry (ARES/Companies House) for entity verification",
          "Search for online presence (website, social media)",
          "Verify registered address"
        ]

      :legal ->
        [
          "Check court records (ISIR, Justice.cz)",
          "Search for regulatory actions or enforcement",
          "Verify compliance status with relevant authorities"
        ]

      :financial ->
        [
          "Obtain latest financial filings from registry",
          "Check for credit reports or ratings",
          "Analyze published accounts and annual reports"
        ]

      :relationships ->
        [
          "Map officer and director connections",
          "Identify beneficial ownership chain",
          "Check for cross-directorships and related entities"
        ]

      :reputation ->
        [
          "Search news databases for adverse media",
          "Check review sites and industry forums",
          "Search for any regulatory sanctions or penalties"
        ]

      :technical ->
        [
          "Analyze domain and hosting infrastructure",
          "Check for security vulnerabilities",
          "Verify digital certificates and configurations"
        ]

      :activity ->
        [
          "Verify business operations and revenue sources",
          "Check trade records and import/export data",
          "Review public procurement participation"
        ]

      _ ->
        ["Conduct additional research on #{domain}"]
    end
  end

  # ===========================================================================
  # Private Functions - Key Assumptions Check
  # ===========================================================================

  defp extract_implicit_assumptions(evidence, risk_score) do
    assumptions = []

    # Data completeness assumption
    assumptions = [
      %{
        description: "Available data is representative of the entity's full profile",
        type: :completeness,
        importance: :high,
        evidence_support: min(length(evidence) / 10.0, 1.0)
      }
      | assumptions
    ]

    # Source reliability assumption
    avg_conf =
      if evidence != [] do
        evidence |> Enum.map(& &1.confidence) |> Enum.sum() |> Kernel./(length(evidence))
      else
        0.5
      end

    assumptions = [
      %{
        description: "Sources are reliable and not compromised",
        type: :reliability,
        importance: :high,
        evidence_support: avg_conf
      }
      | assumptions
    ]

    # Temporal validity assumption
    assumptions = [
      %{
        description: "Historical data remains relevant to current assessment",
        type: :temporal,
        importance: :medium,
        evidence_support: 0.7
      }
      | assumptions
    ]

    # Risk score calibration assumption
    assumptions =
      if risk_score < 0.3 do
        [
          %{
            description: "Low risk score reflects genuine low risk (not just lack of data)",
            type: :calibration,
            importance: :critical,
            evidence_support:
              if length(evidence) >= 5 do
                0.8
              else
                0.4
              end
          }
          | assumptions
        ]
      else
        assumptions
      end

    assumptions
  end

  defp assess_assumption_validity(assumption, evidence) do
    base_support = assumption.evidence_support

    # Adjust based on evidence volume
    volume_factor =
      if Enum.count(evidence) >= 10 do
        1.1
      else
        0.9
      end

    min(base_support * volume_factor, 1.0) |> Float.round(3)
  end

  # ===========================================================================
  # Private Functions - Pattern Detection
  # ===========================================================================

  defp detect_activity_clusters(findings) do
    if length(findings) < 3 do
      []
    else
      # Detect clusters using simple gap analysis
      findings
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.with_index()
      |> Enum.reduce([], fn {[f1, f2], _idx}, acc ->
        gap_hours = DateTime.diff(f2.inserted_at, f1.inserted_at, :hour)

        if gap_hours < 24 do
          # Close together - part of a cluster
          case acc do
            [cluster | rest] ->
              [Map.update!(cluster, :findings, fn fs -> [f2 | fs] end) | rest]

            [] ->
              [%{start: f1.inserted_at, findings: [f2, f1]}]
          end
        else
          acc
        end
      end)
      |> Enum.map(fn cluster ->
        %{
          start: cluster.start,
          finding_count: length(cluster.findings),
          duration_hours:
            DateTime.diff(List.last(cluster.findings).inserted_at, cluster.start, :hour)
        }
      end)
    end
  end

  defp detect_category_patterns(findings) do
    findings
    |> Enum.group_by(& &1.category)
    |> Map.new(fn {category, cat_findings} ->
      {category,
       %{
         count: length(cat_findings),
         avg_confidence: cat_findings |> Enum.map(& &1.confidence) |> average(),
         risk_levels:
           cat_findings
           |> Enum.group_by(& &1.risk_level)
           |> Map.new(fn {l, fs} -> {l, length(fs)} end)
       }}
    end)
  end

  defp calculate_risk_trajectory(findings) do
    if length(findings) < 2 do
      :insufficient_data
    else
      # Calculate moving risk average
      risk_values =
        findings
        |> Enum.map(fn f ->
          case f.risk_level do
            :critical -> 1.0
            :high -> 0.75
            :medium -> 0.5
            :low -> 0.25
          end
        end)

      recent = Enum.take(risk_values, -3) |> average()
      older = Enum.take(risk_values, 3) |> average()

      cond do
        recent > older + 0.2 -> :escalating
        recent < older - 0.2 -> :de_escalating
        true -> :stable
      end
    end
  end

  defp detect_temporal_anomalies(findings) do
    if length(findings) < 5 do
      []
    else
      # Detect unusual gaps
      findings
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.filter(fn [f1, f2] ->
        gap_days = DateTime.diff(f2.inserted_at, f1.inserted_at, :day)
        gap_days > 90
      end)
      |> Enum.map(fn [f1, f2] ->
        %{
          type: :activity_gap,
          from: f1.inserted_at,
          to: f2.inserted_at,
          gap_days: DateTime.diff(f2.inserted_at, f1.inserted_at, :day)
        }
      end)
    end
  end

  defp average([]), do: 0.0
  defp average(list), do: Enum.sum(list) / length(list)
end
