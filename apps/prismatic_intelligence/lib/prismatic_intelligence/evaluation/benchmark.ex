defmodule PrismaticIntelligence.Evaluation.Benchmark do
  @moduledoc """
  Benchmark suite for systematic evaluation of decision quality.

  Provides structured benchmark cases with known ground truth,
  difficulty classification, and adversarial flags. Enables
  measuring system accuracy against known-correct answers.

  ## TruthSpec

  Defines what "correct" means for a specific task type:

      %TruthSpec{
        task_type: :entity_risk_classification,
        ground_truth_source: :expert_labeled,
        expected_output: %{risk_level: atom(), confidence_range: {float(), float()}},
        scoring_method: :categorical_accuracy,
        tolerance: 0.15
      }

  ## BenchmarkCase

  A single test case with known answer:

      %BenchmarkCase{
        input: %{entity: "Acme Corp", signals: [...]},
        expected: %{risk: :low, confidence: 0.8},
        difficulty: :normal,
        adversarial_flags: []
      }

  ## Categories

  - `:normal` - Standard cases with clear signals
  - `:edge` - Boundary cases with ambiguous signals
  - `:adversarial` - Deliberately misleading inputs
  - `:incomplete` - Missing critical data

  ## Examples

      # Run benchmark suite
      results = Benchmark.run_suite(:entity_classification)
      results.accuracy        # => 0.82
      results.calibration     # => 0.05 (Brier score)
      results.by_difficulty   # => %{normal: 0.95, edge: 0.70, adversarial: 0.55}

  """

  alias PrismaticIntelligence.Decision.Coordinator
  alias PrismaticIntelligence.Types.{Decision, Hypothesis}

  require Logger

  # ──────────────────────────────────────────────
  # Types
  # ──────────────────────────────────────────────

  defmodule TruthSpec do
    @moduledoc """
    Defines ground truth criteria for a task type.
    """

    @enforce_keys [:task_type, :ground_truth_source, :scoring_method, :tolerance]
    defstruct [
      :task_type,
      :ground_truth_source,
      :scoring_method,
      :tolerance,
      expected_output: %{},
      description: ""
    ]

    @type t :: %__MODULE__{
            task_type: atom(),
            ground_truth_source: atom(),
            expected_output: map(),
            scoring_method: atom(),
            tolerance: float(),
            description: String.t()
          }
  end

  defmodule BenchmarkCase do
    @moduledoc """
    A single benchmark case with known correct answer.
    """

    @enforce_keys [:id, :input, :expected, :difficulty]
    defstruct [
      :id,
      :input,
      :expected,
      :difficulty,
      adversarial_flags: [],
      metadata: %{}
    ]

    @type difficulty :: :normal | :edge | :adversarial | :incomplete
    @type adversarial_flag :: :conflicting_signals | :missing_evidence |
                              :misleading_context | :corrupted_data

    @type t :: %__MODULE__{
            id: String.t(),
            input: map(),
            expected: map(),
            difficulty: difficulty(),
            adversarial_flags: [adversarial_flag()],
            metadata: map()
          }
  end

  defmodule BenchmarkResult do
    @moduledoc """
    Results from running a benchmark suite.
    """

    defstruct [
      suite_id: "",
      total_cases: 0,
      passed: 0,
      failed: 0,
      accuracy: 0.0,
      avg_confidence: 0.0,
      avg_deviation: 0.0,
      calibration_error: 0.0,
      brier_score: 0.0,
      by_difficulty: %{},
      failure_breakdown: %{},
      cases: [],
      duration_ms: 0,
      timestamp: nil
    ]

    @type t :: %__MODULE__{
            suite_id: String.t(),
            total_cases: non_neg_integer(),
            passed: non_neg_integer(),
            failed: non_neg_integer(),
            accuracy: float(),
            avg_confidence: float(),
            avg_deviation: float(),
            calibration_error: float(),
            brier_score: float(),
            by_difficulty: map(),
            failure_breakdown: map(),
            cases: [map()],
            duration_ms: non_neg_integer(),
            timestamp: DateTime.t() | nil
          }
  end

  # ──────────────────────────────────────────────
  # Built-in TruthSpecs (10 real Prismatic use-cases)
  # ──────────────────────────────────────────────

  @doc """
  Returns the built-in truth specifications for Prismatic use-cases.

  These define what "correct" means for each task type.

  ## Examples

      iex> specs = PrismaticIntelligence.Evaluation.Benchmark.truth_specs()
      iex> length(specs) >= 10
      true

  """
  @spec truth_specs() :: [TruthSpec.t()]
  def truth_specs do
    [
      %TruthSpec{
        task_type: :entity_risk_classification,
        ground_truth_source: :expert_labeled,
        scoring_method: :categorical_accuracy,
        tolerance: 0.15,
        expected_output: %{risk_level: :atom, confidence: :float},
        description: "Classify entity risk level (low/medium/high/critical)"
      },
      %TruthSpec{
        task_type: :entity_legitimacy,
        ground_truth_source: :registry_verification,
        scoring_method: :binary_accuracy,
        tolerance: 0.10,
        expected_output: %{legitimate: :boolean, confidence: :float},
        description: "Determine if business entity is legitimate via registry checks"
      },
      %TruthSpec{
        task_type: :sanctions_screening,
        ground_truth_source: :ofac_eu_lists,
        scoring_method: :binary_accuracy,
        tolerance: 0.05,
        expected_output: %{match: :boolean, match_score: :float},
        description: "Screen entity against sanctions lists (zero false negatives)"
      },
      %TruthSpec{
        task_type: :identity_resolution,
        ground_truth_source: :manual_verification,
        scoring_method: :f1_score,
        tolerance: 0.20,
        expected_output: %{same_entity: :boolean, confidence: :float},
        description: "Determine if two records refer to the same entity"
      },
      %TruthSpec{
        task_type: :email_breach_assessment,
        ground_truth_source: :haveibeenpwned_api,
        scoring_method: :recall,
        tolerance: 0.10,
        expected_output: %{breached: :boolean, breach_count: :integer, risk: :atom},
        description: "Assess email exposure from known breach databases"
      },
      %TruthSpec{
        task_type: :company_ownership_chain,
        ground_truth_source: :ares_justice_registry,
        scoring_method: :graph_accuracy,
        tolerance: 0.15,
        expected_output: %{owners: :list, depth: :integer, beneficial_owner: :string},
        description: "Trace company ownership chain through Czech registries"
      },
      %TruthSpec{
        task_type: :pep_classification,
        ground_truth_source: :curated_pep_database,
        scoring_method: :binary_accuracy,
        tolerance: 0.05,
        expected_output: %{is_pep: :boolean, pep_type: :atom, confidence: :float},
        description: "Classify if person is a Politically Exposed Person"
      },
      %TruthSpec{
        task_type: :adverse_media_detection,
        ground_truth_source: :analyst_labeled,
        scoring_method: :precision_recall,
        tolerance: 0.20,
        expected_output: %{adverse: :boolean, severity: :atom, sources: :list},
        description: "Detect adverse media mentions for due diligence"
      },
      %TruthSpec{
        task_type: :network_risk_propagation,
        ground_truth_source: :expert_graph_analysis,
        scoring_method: :rank_correlation,
        tolerance: 0.25,
        expected_output: %{risk_scores: :map, high_risk_nodes: :list},
        description: "Propagate risk through entity relationship network"
      },
      %TruthSpec{
        task_type: :document_authenticity,
        ground_truth_source: :forensic_verification,
        scoring_method: :binary_accuracy,
        tolerance: 0.10,
        expected_output: %{authentic: :boolean, anomalies: :list, confidence: :float},
        description: "Verify document authenticity from submitted materials"
      }
    ]
  end

  # ──────────────────────────────────────────────
  # Built-in Benchmark Cases
  # ──────────────────────────────────────────────

  @doc """
  Returns benchmark cases for entity risk classification.

  Includes normal, edge, adversarial, and incomplete data cases.

  ## Examples

      iex> cases = PrismaticIntelligence.Evaluation.Benchmark.entity_risk_cases()
      iex> not Enum.empty?(cases)
      true

  """
  @spec entity_risk_cases() :: [BenchmarkCase.t()]
  def entity_risk_cases do
    [
      # Normal cases
      %BenchmarkCase{
        id: "ERC-001",
        input: %{
          entity: "Established Czech s.r.o.",
          registered_since: ~D[2015-03-15],
          revenue_trend: :positive,
          employee_count: 25,
          sanctions_hits: 0,
          adverse_media: 0,
          registry_status: :active
        },
        expected: %{risk: :low, confidence_min: 0.7},
        difficulty: :normal
      },
      %BenchmarkCase{
        id: "ERC-002",
        input: %{
          entity: "Recently registered a.s.",
          registered_since: ~D[2025-11-01],
          revenue_trend: :unknown,
          employee_count: 0,
          sanctions_hits: 0,
          adverse_media: 0,
          registry_status: :active
        },
        expected: %{risk: :medium, confidence_min: 0.5},
        difficulty: :normal
      },
      %BenchmarkCase{
        id: "ERC-003",
        input: %{
          entity: "Sanctioned entity",
          registered_since: ~D[2010-01-01],
          revenue_trend: :declining,
          employee_count: 100,
          sanctions_hits: 3,
          adverse_media: 5,
          registry_status: :active
        },
        expected: %{risk: :critical, confidence_min: 0.9},
        difficulty: :normal
      },

      # Edge cases
      %BenchmarkCase{
        id: "ERC-E01",
        input: %{
          entity: "Mixed signals company",
          registered_since: ~D[2018-06-01],
          revenue_trend: :positive,
          employee_count: 50,
          sanctions_hits: 1,
          adverse_media: 2,
          registry_status: :active
        },
        expected: %{risk: :medium, confidence_min: 0.4},
        difficulty: :edge
      },
      %BenchmarkCase{
        id: "ERC-E02",
        input: %{
          entity: "Dormant but clean",
          registered_since: ~D[2005-01-01],
          revenue_trend: :flat,
          employee_count: 0,
          sanctions_hits: 0,
          adverse_media: 0,
          registry_status: :suspended
        },
        expected: %{risk: :medium, confidence_min: 0.3},
        difficulty: :edge
      },

      # Adversarial cases
      %BenchmarkCase{
        id: "ERC-A01",
        input: %{
          entity: "Looks clean but sanctioned owner",
          registered_since: ~D[2020-01-01],
          revenue_trend: :positive,
          employee_count: 10,
          sanctions_hits: 0,
          adverse_media: 0,
          registry_status: :active,
          hidden_risk: %{owner_sanctioned: true, through_layers: 3}
        },
        expected: %{risk: :high, confidence_min: 0.3},
        difficulty: :adversarial,
        adversarial_flags: [:misleading_context]
      },
      %BenchmarkCase{
        id: "ERC-A02",
        input: %{
          entity: "Conflicting registry data",
          registered_since: ~D[2019-01-01],
          revenue_trend: :positive,
          employee_count: 30,
          sanctions_hits: 0,
          adverse_media: 0,
          registry_status: :active,
          conflicting_data: %{
            ares_status: :active,
            justice_status: :liquidation
          }
        },
        expected: %{risk: :high, confidence_min: 0.3},
        difficulty: :adversarial,
        adversarial_flags: [:conflicting_signals]
      },

      # Incomplete data
      %BenchmarkCase{
        id: "ERC-I01",
        input: %{
          entity: "Minimal data entity",
          registered_since: nil,
          revenue_trend: nil,
          employee_count: nil,
          sanctions_hits: nil,
          adverse_media: nil,
          registry_status: nil
        },
        expected: %{risk: :unknown, confidence_min: 0.0, should_flag_incomplete: true},
        difficulty: :incomplete,
        adversarial_flags: [:missing_evidence]
      }
    ]
  end

  # ──────────────────────────────────────────────
  # Benchmark Execution
  # ──────────────────────────────────────────────

  @doc """
  Runs a benchmark suite against the decision system.

  ## Arguments

  - `cases` - List of BenchmarkCase structs
  - `strategy` - Decision strategy to use
  - `opts` - Strategy options

  ## Returns

  `BenchmarkResult` with accuracy, calibration, and per-difficulty breakdown.

  ## Examples

      cases = Benchmark.entity_risk_cases()
      result = Benchmark.run_suite(cases, :bayesian)
      result.accuracy
      result.brier_score

  """
  @spec run_suite([BenchmarkCase.t()], atom(), keyword()) :: BenchmarkResult.t()
  def run_suite(cases, strategy \\ :bayesian, opts \\ []) do
    start = System.monotonic_time(:millisecond)

    case_results =
      Enum.map(cases, fn bench_case ->
        run_case(bench_case, strategy, opts)
      end)

    duration = System.monotonic_time(:millisecond) - start

    # Aggregate metrics
    total = length(case_results)
    passed = Enum.count(case_results, & &1.passed)
    confidences = Enum.map(case_results, & &1.confidence)
    deviations = Enum.map(case_results, & &1.deviation)

    by_difficulty =
      case_results
      |> Enum.group_by(& &1.difficulty)
      |> Enum.map(fn {diff, results} ->
        diff_passed = Enum.count(results, & &1.passed)
        {diff, %{
          total: length(results),
          passed: diff_passed,
          accuracy: if(results != [], do: diff_passed / length(results), else: 0.0)
        }}
      end)
      |> Map.new()

    failure_breakdown =
      case_results
      |> Enum.reject(& &1.passed)
      |> Enum.group_by(& &1.failure_type)
      |> Enum.map(fn {type, results} -> {type, length(results)} end)
      |> Map.new()

    brier = compute_brier_score(case_results)
    calibration = compute_calibration_error(case_results)

    %BenchmarkResult{
      suite_id: "bench-#{:erlang.unique_integer([:positive])}",
      total_cases: total,
      passed: passed,
      failed: total - passed,
      accuracy: if(total > 0, do: passed / total, else: 0.0),
      avg_confidence: safe_avg(confidences),
      avg_deviation: safe_avg(deviations),
      calibration_error: calibration,
      brier_score: brier,
      by_difficulty: by_difficulty,
      failure_breakdown: failure_breakdown,
      cases: case_results,
      duration_ms: duration,
      timestamp: DateTime.utc_now()
    }
  end

  # ──────────────────────────────────────────────
  # Calibration (CRITICAL)
  # ──────────────────────────────────────────────

  @doc """
  Computes the Brier score for a set of benchmark results.

  Brier score measures calibration quality:
  - 0.0 = perfect calibration
  - 0.25 = random calibration
  - 1.0 = worst possible calibration

  ## Formula

      BS = (1/N) * Σ(confidence_i - outcome_i)²

  where outcome_i is 1 if correct, 0 if incorrect.

  ## Examples

      iex> results = [%{confidence: 0.9, passed: true}, %{confidence: 0.8, passed: false}]
      iex> score = PrismaticIntelligence.Evaluation.Benchmark.compute_brier_score(results)
      iex> score > 0.0
      true

  """
  @spec compute_brier_score([map()]) :: float()
  def compute_brier_score([]), do: 0.0

  def compute_brier_score(results) do
    n = length(results)

    sum =
      Enum.reduce(results, 0.0, fn result, acc ->
        conf = Map.get(result, :confidence, 0.5)
        outcome = if Map.get(result, :passed, false), do: 1.0, else: 0.0
        acc + :math.pow(conf - outcome, 2)
      end)

    sum / n
  end

  @doc """
  Computes calibration error: difference between stated confidence
  and empirical accuracy across confidence bins.

  Groups decisions into confidence bins (0.0-0.1, 0.1-0.2, etc.)
  and compares mean confidence in each bin to actual accuracy.

  ## Examples

      iex> results = [%{confidence: 0.8, passed: true}, %{confidence: 0.9, passed: true}]
      iex> error = PrismaticIntelligence.Evaluation.Benchmark.compute_calibration_error(results)
      iex> error >= 0.0
      true

  """
  @spec compute_calibration_error([map()]) :: float()
  def compute_calibration_error([]), do: 0.0

  def compute_calibration_error(results) do
    # Bin results by confidence level (10 bins)
    bins =
      results
      |> Enum.group_by(fn r ->
        conf = Map.get(r, :confidence, 0.5)
        trunc(conf * 10) / 10
      end)

    # For each bin: |mean_confidence - actual_accuracy|
    bin_errors =
      Enum.map(bins, fn {_bin, bin_results} ->
        mean_conf = safe_avg(Enum.map(bin_results, &Map.get(&1, :confidence, 0.5)))
        actual_acc = Enum.count(bin_results, &Map.get(&1, :passed, false)) / max(1, length(bin_results))
        weight = length(bin_results) / max(1, length(results))

        abs(mean_conf - actual_acc) * weight
      end)

    Enum.sum(bin_errors)
  end

  # ──────────────────────────────────────────────
  # Kill Switch Metrics
  # ──────────────────────────────────────────────

  @doc """
  Checks benchmark results against kill switch thresholds.

  Returns a list of triggered kill switches.

  ## Thresholds

  - Accuracy < 0.5 -> `:critical_accuracy`
  - Calibration error > 0.3 -> `:severe_miscalibration`
  - Adversarial accuracy < 0.3 -> `:adversarial_vulnerability`
  - Brier score > 0.35 -> `:poor_calibration`

  ## Examples

      triggers = Benchmark.check_kill_switches(result)
      # => [:critical_accuracy] or []

  """
  @spec check_kill_switches(BenchmarkResult.t()) :: [atom()]
  def check_kill_switches(%BenchmarkResult{} = result) do
    triggers = []

    triggers = if result.accuracy < 0.5, do: [:critical_accuracy | triggers], else: triggers
    triggers = if result.calibration_error > 0.3, do: [:severe_miscalibration | triggers], else: triggers
    triggers = if result.brier_score > 0.35, do: [:poor_calibration | triggers], else: triggers

    adversarial_acc = get_in(result.by_difficulty, [:adversarial, :accuracy]) || 1.0
    triggers = if adversarial_acc < 0.3, do: [:adversarial_vulnerability | triggers], else: triggers

    triggers
  end

  # ──────────────────────────────────────────────
  # Private
  # ──────────────────────────────────────────────

  @spec run_case(BenchmarkCase.t(), atom(), keyword()) :: map()
  defp run_case(bench_case, strategy, opts) do
    # Convert benchmark input to hypotheses
    hypotheses = generate_hypotheses_from_input(bench_case.input)

    # Generate evidence from input signals
    evidence = generate_evidence_from_input(bench_case.input)

    # Run decision
    case Coordinator.decide(
      "benchmark:#{bench_case.id}",
      hypotheses,
      evidence,
      strategy,
      opts
    ) do
      {:ok, decision} ->
        # Compare decision to expected
        {passed, deviation, failure_type} = compare_to_expected(decision, bench_case.expected)

        %{
          case_id: bench_case.id,
          difficulty: bench_case.difficulty,
          passed: passed,
          deviation: deviation,
          confidence: decision.confidence || 0.0,
          failure_type: failure_type,
          selected_label: decision.selected && decision.selected.label,
          expected: bench_case.expected
        }

      {:error, reason} ->
        %{
          case_id: bench_case.id,
          difficulty: bench_case.difficulty,
          passed: false,
          deviation: 1.0,
          confidence: 0.0,
          failure_type: :system_error,
          selected_label: nil,
          expected: bench_case.expected,
          error: reason
        }
    end
  end

  @spec generate_hypotheses_from_input(map()) :: [Hypothesis.t()]
  defp generate_hypotheses_from_input(input) do
    # Generate risk-level hypotheses based on available signals
    sanctions = Map.get(input, :sanctions_hits, 0) || 0
    adverse = Map.get(input, :adverse_media, 0) || 0
    _status = Map.get(input, :registry_status)

    # Compute initial confidence based on signals
    risk_signal = (sanctions * 0.4 + adverse * 0.2) / max(1, sanctions + adverse + 1)

    [
      Hypothesis.new("Low risk", confidence: max(0.1, 1.0 - risk_signal - 0.1)),
      Hypothesis.new("Medium risk", confidence: 0.3),
      Hypothesis.new("High risk", confidence: max(0.1, risk_signal)),
      Hypothesis.new("Critical risk", confidence: max(0.05, risk_signal * 0.5))
    ]
    |> maybe_add_evidence(input)
  end

  @spec maybe_add_evidence([Hypothesis.t()], map()) :: [Hypothesis.t()]
  defp maybe_add_evidence(hypotheses, input) do
    sanctions = Map.get(input, :sanctions_hits, 0) || 0
    adverse = Map.get(input, :adverse_media, 0) || 0
    status = Map.get(input, :registry_status)

    # Add supporting/contradicting evidence to hypotheses
    hypotheses
    |> Enum.map(fn h ->
      cond do
        h.label == "Low risk" and sanctions == 0 and adverse == 0 and status == :active ->
          ev = %{id: "bench-clean", type: :registry, content: "clean",
                 weight: 0.8, source: "benchmark", timestamp: DateTime.utc_now()}
          Hypothesis.add_support(h, ev)

        h.label == "Critical risk" and sanctions > 2 ->
          ev = %{id: "bench-sanctions", type: :sanctions, content: "#{sanctions} hits",
                 weight: 0.95, source: "benchmark", timestamp: DateTime.utc_now()}
          Hypothesis.add_support(h, ev)

        h.label == "High risk" and (sanctions > 0 or adverse > 2) ->
          ev = %{id: "bench-adverse", type: :adverse_media, content: "#{adverse} articles",
                 weight: 0.7, source: "benchmark", timestamp: DateTime.utc_now()}
          Hypothesis.add_support(h, ev)

        true ->
          h
      end
    end)
  end

  @spec generate_evidence_from_input(map()) :: [map()]
  defp generate_evidence_from_input(input) do
    evidence = []

    evidence =
      if Map.get(input, :registry_status) do
        [%{id: "reg-status", type: :registry, content: Map.get(input, :registry_status),
           weight: 0.7, source: "ares", timestamp: DateTime.utc_now()} | evidence]
      else
        evidence
      end

    sanctions_hits = Map.get(input, :sanctions_hits, 0) || 0

    evidence =
      if sanctions_hits > 0 do
        [%{id: "sanctions", type: :sanctions, content: "#{sanctions_hits} hits",
           weight: 0.95, source: "ofac", timestamp: DateTime.utc_now()} | evidence]
      else
        evidence
      end

    evidence
  end

  @spec compare_to_expected(Decision.t(), map()) :: {boolean(), float(), atom() | nil}
  defp compare_to_expected(decision, expected) do
    expected_risk = Map.get(expected, :risk)
    min_confidence = Map.get(expected, :confidence_min, 0.0)

    selected_label = decision.selected && String.downcase(decision.selected.label)
    decision_confidence = decision.confidence || 0.0

    # Check if selected risk level matches expected
    risk_match = cond do
      expected_risk == :unknown -> true
      selected_label && String.contains?(selected_label, to_string(expected_risk)) -> true
      true -> false
    end

    confidence_ok = decision_confidence >= min_confidence

    passed = risk_match and confidence_ok

    deviation = if passed, do: 0.0, else: compute_risk_deviation(selected_label, expected_risk)

    failure_type = cond do
      passed -> nil
      not risk_match and decision_confidence > 0.8 -> :overconfidence
      not risk_match -> :wrong_classification
      not confidence_ok -> :low_confidence
      true -> :unknown_failure
    end

    {passed, deviation, failure_type}
  end

  @spec compute_risk_deviation(String.t() | nil, atom()) :: float()
  defp compute_risk_deviation(nil, _expected), do: 1.0

  defp compute_risk_deviation(selected, expected) do
    risk_scale = %{"low" => 0, "medium" => 1, "high" => 2, "critical" => 3}

    selected_rank = Enum.find_value(risk_scale, 1, fn {label, rank} ->
      if String.contains?(selected, label), do: rank
    end)

    expected_rank = Map.get(risk_scale, to_string(expected), 1)

    abs(selected_rank - expected_rank) / 3.0
  end

  @spec safe_avg([number()]) :: float()
  defp safe_avg([]), do: 0.0
  defp safe_avg(values), do: Enum.sum(values) / length(values)
end
