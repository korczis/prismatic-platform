# =============================================================================
# Prismatic NABLA Benchmark Suite
# =============================================================================
#
# Comprehensive Benchee benchmark suite for prismatic_nabla app.
# NABLA-Infinity Epistemic Framework: 14-level hierarchical belief processing.
#
# 3NL Approach Applied:
#   - L1 (Logic): Systematic coverage of axiom validation and Trinity Gate
#   - L2 (Neural): Pattern recognition in confidence and belief formation
#   - L3 (Linguistic): Human-readable epistemic state narratives
#
# Run with:
#   mix run apps/prismatic_nabla/bench/nabla_bench.exs
#
# =============================================================================

# Ensure the application is started
Application.ensure_all_started(:prismatic_nabla)

# Give the supervision tree time to initialize
Process.sleep(500)

defmodule PrismaticNabla.Benchmark do
  @moduledoc """
  Comprehensive benchmark suite for PrismaticNabla.

  Contains 10+ test suites with 7-9 benchmarks each (85+ total).
  Follows 3NL approach for systematic coverage and pattern recognition.
  """

  alias PrismaticNabla.{Axioms, Confidence, Hypothesis, TrinityGate}

  # ==========================================================================
  # Test Data Generators
  # ==========================================================================

  @doc """
  Generates a valid signal with all required fields.
  """
  def generate_signal(opts \\ []) do
    now = DateTime.utc_now()
    offset_days = Keyword.get(opts, :offset_days, 0)

    timestamp =
      if offset_days != 0 do
        DateTime.add(now, offset_days * 24 * 60 * 60, :second)
      else
        now
      end

    %{
      timestamp: timestamp,
      modality: Keyword.get(opts, :modality, Enum.random([:visual, :textual, :audio, :behavioral])),
      source: Keyword.get(opts, :source, "source_#{:erlang.unique_integer([:positive])}"),
      confidence: Keyword.get(opts, :confidence, :rand.uniform()),
      value: Keyword.get(opts, :value, "signal_data_#{:erlang.unique_integer([:positive])}")
    }
  end

  @doc """
  Generates multiple signals with varying characteristics.
  """
  def generate_signals(count, opts \\ []) do
    Enum.map(1..count, fn i ->
      offset = if Keyword.get(opts, :time_spread, false), do: -i, else: 0
      modality = if Keyword.get(opts, :diverse_modalities, false) do
        Enum.at([:visual, :textual, :audio, :behavioral], rem(i, 4))
      else
        Keyword.get(opts, :modality, :textual)
      end

      generate_signal(
        offset_days: offset,
        modality: modality,
        source: "source_#{i}"
      )
    end)
  end

  @doc """
  Generates a hypothesis with specified characteristics.
  """
  def generate_hypothesis(opts \\ []) do
    signal_count = Keyword.get(opts, :signal_count, 2)
    time_spread = Keyword.get(opts, :time_spread, false)
    diverse_modalities = Keyword.get(opts, :diverse_modalities, false)

    signals = generate_signals(signal_count,
      time_spread: time_spread,
      diverse_modalities: diverse_modalities
    )

    %Hypothesis{
      type: Keyword.get(opts, :type, :existence),
      subject: Keyword.get(opts, :subject, "test_subject_#{:erlang.unique_integer([:positive])}"),
      supporting_signals: signals,
      state: Keyword.get(opts, :state, :formed),
      metadata: Keyword.get(opts, :metadata, %{}),
      assumptions: Keyword.get(opts, :assumptions, ["assumption_1"]),
      contradiction_density: Keyword.get(opts, :contradiction_density, 0.0)
    }
  end

  @doc """
  Generates an epistemic state for testing.
  """
  def generate_epistemic_state(opts \\ []) do
    PrismaticNabla.new_epistemic_state(opts)
  end

  @doc """
  Generates axiom-compliant context for testing.
  """
  def generate_axiom_context(opts \\ []) do
    signal_count = Keyword.get(opts, :signal_count, 3)

    signals = generate_signals(signal_count,
      time_spread: true,
      diverse_modalities: true
    )

    %{
      signals: signals,
      contradictions: Keyword.get(opts, :contradictions, []),
      contradiction_resolution: Keyword.get(opts, :resolution, :preserve),
      track_absence: Keyword.get(opts, :track_absence, true),
      force_conclusion: Keyword.get(opts, :force_conclusion, false)
    }
  end

  # ==========================================================================
  # Suite 1: Confidence Calculation
  # ==========================================================================

  @doc """
  Suite 1: Confidence Calculation Benchmarks
  L2 (Neural): Pattern recognition in confidence scoring
  """
  def suite_confidence_calculation do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 1: Confidence Calculation")
    IO.puts("L2 (Neural): Pattern recognition in confidence scoring")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Generate hypotheses with varying signal counts
    single_signal = generate_hypothesis(signal_count: 1)
    two_signals = generate_hypothesis(signal_count: 2)
    five_signals = generate_hypothesis(signal_count: 5, time_spread: true)
    diverse_signals = generate_hypothesis(signal_count: 5, time_spread: true, diverse_modalities: true)
    contradicted = generate_hypothesis(signal_count: 3, contradiction_density: 0.3)
    high_conflict = generate_hypothesis(signal_count: 5, contradiction_density: 0.6)

    Benchee.run(
      %{
        "prismatic_nabla/Confidence.calculate/single_signal" => fn ->
          Confidence.calculate(single_signal)
        end,
        "prismatic_nabla/Confidence.calculate/two_signals" => fn ->
          Confidence.calculate(two_signals)
        end,
        "prismatic_nabla/Confidence.calculate/five_signals_time_spread" => fn ->
          Confidence.calculate(five_signals)
        end,
        "prismatic_nabla/Confidence.calculate/diverse_modalities" => fn ->
          Confidence.calculate(diverse_signals)
        end,
        "prismatic_nabla/Confidence.calculate/with_contradictions" => fn ->
          Confidence.calculate(contradicted)
        end,
        "prismatic_nabla/Confidence.calculate/high_conflict" => fn ->
          Confidence.calculate(high_conflict)
        end,
        "prismatic_nabla/Confidence.score_to_level/high" => fn ->
          Confidence.score_to_level(0.82)
        end,
        "prismatic_nabla/Confidence.score_to_level/medium" => fn ->
          Confidence.score_to_level(0.55)
        end,
        "prismatic_nabla/Confidence.score_to_level/low" => fn ->
          Confidence.score_to_level(0.30)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 2: Uncertainty Quantification
  # ==========================================================================

  @doc """
  Suite 2: Uncertainty Quantification Benchmarks
  L2 (Neural): Pattern recognition in uncertainty measurement
  """
  def suite_uncertainty_quantification do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 2: Uncertainty Quantification")
    IO.puts("L2 (Neural): Pattern recognition in uncertainty measurement")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Hypotheses with varying uncertainty levels
    certain = generate_hypothesis(signal_count: 10, time_spread: true, diverse_modalities: true)
    uncertain = generate_hypothesis(signal_count: 2)
    very_uncertain = generate_hypothesis(signal_count: 1, contradiction_density: 0.4)

    Benchee.run(
      %{
        "prismatic_nabla/Confidence.factors/certain" => fn ->
          conf = Confidence.calculate(certain)
          conf.factors
        end,
        "prismatic_nabla/Confidence.factors/uncertain" => fn ->
          conf = Confidence.calculate(uncertain)
          conf.factors
        end,
        "prismatic_nabla/Confidence.factors/very_uncertain" => fn ->
          conf = Confidence.calculate(very_uncertain)
          conf.factors
        end,
        "prismatic_nabla/Confidence.boundaries/certain" => fn ->
          conf = Confidence.calculate(certain)
          conf.boundaries
        end,
        "prismatic_nabla/Confidence.boundaries/uncertain" => fn ->
          conf = Confidence.calculate(uncertain)
          conf.boundaries
        end,
        "prismatic_nabla/Confidence.calculate/full_struct_certain" => fn ->
          Confidence.calculate(certain)
        end,
        "prismatic_nabla/Confidence.calculate/full_struct_uncertain" => fn ->
          Confidence.calculate(uncertain)
        end,
        "prismatic_nabla/Confidence.compare/scores" => fn ->
          c1 = Confidence.calculate(certain)
          c2 = Confidence.calculate(uncertain)
          {c1.score > c2.score, c1.level, c2.level}
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 3: Belief Formation
  # ==========================================================================

  @doc """
  Suite 3: Belief Formation Benchmarks
  L1 (Logic): Systematic coverage of belief creation
  """
  def suite_belief_formation do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 3: Belief Formation")
    IO.puts("L1 (Logic): Systematic coverage of belief creation")
    IO.puts(String.duplicate("=", 80) <> "\n")

    signals_2 = generate_signals(2, time_spread: true)
    signals_5 = generate_signals(5, time_spread: true, diverse_modalities: true)
    signals_10 = generate_signals(10, time_spread: true, diverse_modalities: true)

    Benchee.run(
      %{
        "prismatic_nabla/Hypothesis.create/existence" => fn ->
          Hypothesis.create(:existence, "test_entity", signals_2)
        end,
        "prismatic_nabla/Hypothesis.create/identity" => fn ->
          Hypothesis.create(:identity, "entity_comparison", signals_5)
        end,
        "prismatic_nabla/Hypothesis.create/relation" => fn ->
          Hypothesis.create(:relation, "entity_relation", signals_5)
        end,
        "prismatic_nabla/Hypothesis.create/control" => fn ->
          Hypothesis.create(:control, "control_pattern", signals_5)
        end,
        "prismatic_nabla/Hypothesis.create/behavior" => fn ->
          Hypothesis.create(:behavior, "behavior_pattern", signals_10)
        end,
        "prismatic_nabla/Hypothesis.create/risk" => fn ->
          Hypothesis.create(:risk, "risk_assessment", signals_10)
        end,
        "prismatic_nabla/Hypothesis.create/with_options" => fn ->
          Hypothesis.create(:existence, "test", signals_5, metadata: %{source: "benchmark"})
        end,
        "prismatic_nabla/Hypothesis.generate/struct" => fn ->
          generate_hypothesis(signal_count: 5, time_spread: true)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 4: Contradiction Detection
  # ==========================================================================

  @doc """
  Suite 4: Contradiction Detection Benchmarks
  L1 (Logic): Systematic coverage of contradiction handling
  """
  def suite_contradiction_detection do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 4: Contradiction Detection")
    IO.puts("L1 (Logic): Systematic coverage of contradiction handling")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Hypotheses with varying contradiction levels
    no_contradiction = generate_hypothesis(contradiction_density: 0.0)
    low_contradiction = generate_hypothesis(contradiction_density: 0.1, signal_count: 5)
    medium_contradiction = generate_hypothesis(contradiction_density: 0.3, signal_count: 5)
    high_contradiction = generate_hypothesis(contradiction_density: 0.5, signal_count: 5)
    severe_contradiction = generate_hypothesis(contradiction_density: 0.8, signal_count: 5)

    Benchee.run(
      %{
        "prismatic_nabla/Contradiction.impact/none" => fn ->
          Confidence.calculate(no_contradiction)
        end,
        "prismatic_nabla/Contradiction.impact/low" => fn ->
          Confidence.calculate(low_contradiction)
        end,
        "prismatic_nabla/Contradiction.impact/medium" => fn ->
          Confidence.calculate(medium_contradiction)
        end,
        "prismatic_nabla/Contradiction.impact/high" => fn ->
          Confidence.calculate(high_contradiction)
        end,
        "prismatic_nabla/Contradiction.impact/severe" => fn ->
          Confidence.calculate(severe_contradiction)
        end,
        "prismatic_nabla/Contradiction.factor_extraction/density" => fn ->
          conf = Confidence.calculate(medium_contradiction)
          conf.factors.contradiction_density
        end,
        "prismatic_nabla/Contradiction.compare/impacts" => fn ->
          c1 = Confidence.calculate(no_contradiction)
          c2 = Confidence.calculate(high_contradiction)
          {c1.score, c2.score, c1.score - c2.score}
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 5: Signal Processing
  # ==========================================================================

  @doc """
  Suite 5: Signal Processing Benchmarks
  L2 (Neural): Pattern recognition in signal handling
  """
  def suite_signal_processing do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 5: Signal Processing")
    IO.puts("L2 (Neural): Pattern recognition in signal handling")
    IO.puts(String.duplicate("=", 80) <> "\n")

    Benchee.run(
      %{
        "prismatic_nabla/Signal.generate/single" => fn ->
          generate_signal()
        end,
        "prismatic_nabla/Signal.generate/batch_5" => fn ->
          generate_signals(5)
        end,
        "prismatic_nabla/Signal.generate/batch_10" => fn ->
          generate_signals(10)
        end,
        "prismatic_nabla/Signal.generate/batch_20" => fn ->
          generate_signals(20)
        end,
        "prismatic_nabla/Signal.generate/time_spread" => fn ->
          generate_signals(10, time_spread: true)
        end,
        "prismatic_nabla/Signal.generate/diverse_modalities" => fn ->
          generate_signals(10, diverse_modalities: true)
        end,
        "prismatic_nabla/Signal.generate/combined" => fn ->
          generate_signals(10, time_spread: true, diverse_modalities: true)
        end,
        "prismatic_nabla/Signal.generate/custom_source" => fn ->
          generate_signal(source: "custom_source", modality: :visual)
        end,
        "prismatic_nabla/Signal.extract_modalities/unique" => fn ->
          signals = generate_signals(10, diverse_modalities: true)
          Enum.map(signals, &Map.get(&1, :modality)) |> Enum.uniq()
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 6: Axiom Verification
  # ==========================================================================

  @doc """
  Suite 6: Axiom Verification Benchmarks
  L1 (Logic): Systematic coverage of axiom enforcement
  """
  def suite_axiom_verification do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 6: Axiom Verification")
    IO.puts("L1 (Logic): Systematic coverage of axiom enforcement")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Compliant context
    compliant_context = generate_axiom_context(signal_count: 5)

    # Violating contexts
    single_signal_ctx = generate_axiom_context(signal_count: 1)
    no_timestamp_ctx = %{signals: [%{value: "no_timestamp", source: "src"}]}
    force_conclusion_ctx = generate_axiom_context(force_conclusion: true)

    Benchee.run(
      %{
        "prismatic_nabla/Axioms.all/list" => fn ->
          Axioms.all()
        end,
        "prismatic_nabla/Axioms.get/signal_plurality" => fn ->
          Axioms.get(:signal_plurality)
        end,
        "prismatic_nabla/Axioms.enforce_all/compliant" => fn ->
          Axioms.enforce_all(compliant_context)
        end,
        "prismatic_nabla/Axioms.enforce_all/single_signal_violation" => fn ->
          Axioms.enforce_all(single_signal_ctx)
        end,
        "prismatic_nabla/Axioms.check_axiom/signal_plurality" => fn ->
          Axioms.check_axiom(:signal_plurality, compliant_context)
        end,
        "prismatic_nabla/Axioms.check_axiom/time_decay" => fn ->
          Axioms.check_axiom(:time_decay, compliant_context)
        end,
        "prismatic_nabla/Axioms.check_axiom/unknown_valid" => fn ->
          Axioms.check_axiom(:unknown_valid, compliant_context)
        end,
        "prismatic_nabla/Axioms.check_axiom/violation" => fn ->
          Axioms.check_axiom(:time_decay, no_timestamp_ctx)
        end,
        "prismatic_nabla/Axioms.check_axiom/force_conclusion" => fn ->
          Axioms.check_axiom(:unknown_valid, force_conclusion_ctx)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 7: Trinity Gate Validation - Layer 1 (Structural)
  # ==========================================================================

  @doc """
  Suite 7: Trinity Gate Validation - Layer 1 Benchmarks
  L1 (Logic): Structural consistency validation
  """
  def suite_trinity_gate_layer1 do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 7: Trinity Gate Validation - Layer 1 (Structural)")
    IO.puts("L1 (Logic): Structural consistency validation")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Valid hypothesis
    valid_hypothesis = generate_hypothesis(signal_count: 5, subject: "valid_subject")

    # Orphan entity (single signal)
    orphan_hypothesis = generate_hypothesis(signal_count: 1, subject: "orphan_subject")

    # Role ambiguity (nil subject)
    ambiguous_hypothesis = generate_hypothesis(signal_count: 3, subject: nil)

    # Semantic cycle
    cycle_hypothesis = generate_hypothesis(
      signal_count: 3,
      subject: "cycle_subject",
      metadata: %{has_cycle: true}
    )

    Benchee.run(
      %{
        "prismatic_nabla/TrinityGate.evaluate/valid" => fn ->
          TrinityGate.evaluate(valid_hypothesis)
        end,
        "prismatic_nabla/TrinityGate.evaluate/orphan_entity" => fn ->
          TrinityGate.evaluate(orphan_hypothesis)
        end,
        "prismatic_nabla/TrinityGate.evaluate/role_ambiguity" => fn ->
          TrinityGate.evaluate(ambiguous_hypothesis)
        end,
        "prismatic_nabla/TrinityGate.evaluate/semantic_cycle" => fn ->
          TrinityGate.evaluate(cycle_hypothesis)
        end,
        "prismatic_nabla/TrinityGate.confidence_impact/passed" => fn ->
          TrinityGate.confidence_impact({:passed, %{}})
        end,
        "prismatic_nabla/TrinityGate.confidence_impact/hold" => fn ->
          TrinityGate.confidence_impact({:blocked, :layer1, :hold, %{}})
        end,
        "prismatic_nabla/TrinityGate.confidence_impact/drop" => fn ->
          TrinityGate.confidence_impact({:blocked, :layer1, :drop, %{}})
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 8: Trinity Gate Validation - Layer 2 & 3
  # ==========================================================================

  @doc """
  Suite 8: Trinity Gate Validation - Layer 2 & 3 Benchmarks
  L1 (Logic): Logical and formal consistency validation
  """
  def suite_trinity_gate_layer2_3 do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 8: Trinity Gate Validation - Layer 2 & 3")
    IO.puts("L1 (Logic): Logical and formal consistency validation")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Valid hypothesis that passes all layers
    strong_hypothesis = generate_hypothesis(
      signal_count: 10,
      time_spread: true,
      diverse_modalities: true,
      assumptions: ["explicit_assumption_1", "explicit_assumption_2"]
    )

    # Implicit assumptions
    implicit_hypothesis = generate_hypothesis(
      signal_count: 5,
      assumptions: []
    )

    # Prior contradiction
    contradicting_hypothesis = generate_hypothesis(
      signal_count: 5,
      metadata: %{contradicts_prior: true}
    )

    # Invalid transitive
    transitive_hypothesis = generate_hypothesis(
      signal_count: 5,
      metadata: %{invalid_transitive: true}
    )

    Benchee.run(
      %{
        "prismatic_nabla/TrinityGate.evaluate/strong_hypothesis" => fn ->
          TrinityGate.evaluate(strong_hypothesis)
        end,
        "prismatic_nabla/TrinityGate.evaluate/implicit_assumptions" => fn ->
          TrinityGate.evaluate(implicit_hypothesis)
        end,
        "prismatic_nabla/TrinityGate.evaluate/contradicts_prior" => fn ->
          TrinityGate.evaluate(contradicting_hypothesis)
        end,
        "prismatic_nabla/TrinityGate.evaluate/invalid_transitive" => fn ->
          TrinityGate.evaluate(transitive_hypothesis)
        end,
        "prismatic_nabla/TrinityGate.evaluate/with_context" => fn ->
          TrinityGate.evaluate(strong_hypothesis, prior_hypotheses: [])
        end,
        "prismatic_nabla/TrinityGate.modality/necessary" => fn ->
          necessary = generate_hypothesis(signal_count: 10, diverse_modalities: true)
          TrinityGate.evaluate(necessary)
        end,
        "prismatic_nabla/TrinityGate.modality/possible" => fn ->
          possible = generate_hypothesis(signal_count: 3, diverse_modalities: true)
          TrinityGate.evaluate(possible)
        end,
        "prismatic_nabla/TrinityGate.modality/contingent" => fn ->
          contingent = generate_hypothesis(signal_count: 3, diverse_modalities: false)
          TrinityGate.evaluate(contingent)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 9: Full NABLA Pipeline
  # ==========================================================================

  @doc """
  Suite 9: Full NABLA Pipeline Benchmarks
  Integration: Complete NABLA-Infinity processing pipeline
  """
  def suite_full_pipeline do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 9: Full NABLA Pipeline")
    IO.puts("Integration: Complete NABLA-Infinity processing pipeline")
    IO.puts(String.duplicate("=", 80) <> "\n")

    signals_simple = generate_signals(3, time_spread: true)
    signals_complex = generate_signals(8, time_spread: true, diverse_modalities: true)

    Benchee.run(
      %{
        "prismatic_nabla/Pipeline.create_and_confidence/simple" => fn ->
          {:ok, h} = Hypothesis.create(:existence, "test", signals_simple)
          Confidence.calculate(h)
        end,
        "prismatic_nabla/Pipeline.create_confidence_trinity/complex" => fn ->
          {:ok, h} = Hypothesis.create(:existence, "test", signals_complex)
          _conf = Confidence.calculate(h)
          TrinityGate.evaluate(h)
        end,
        "prismatic_nabla/Pipeline.evaluate/full" => fn ->
          {:ok, h} = Hypothesis.create(:existence, "test", signals_complex)
          PrismaticNabla.evaluate(h)
        end,
        "prismatic_nabla/Pipeline.create_hypothesis/convenience" => fn ->
          PrismaticNabla.create_hypothesis(:existence, "subject", signals_simple)
        end,
        "prismatic_nabla/API.levels/list" => fn ->
          PrismaticNabla.levels()
        end,
        "prismatic_nabla/API.axioms/list" => fn ->
          PrismaticNabla.axioms()
        end,
        "prismatic_nabla/API.consciousness_indicators/list" => fn ->
          PrismaticNabla.consciousness_indicators()
        end,
        "prismatic_nabla/API.new_epistemic_state/default" => fn ->
          PrismaticNabla.new_epistemic_state()
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 10: Epistemic State Management
  # ==========================================================================

  @doc """
  Suite 10: Epistemic State Management Benchmarks
  L3 (Linguistic): Human-readable epistemic state handling
  """
  def suite_epistemic_state do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 10: Epistemic State Management")
    IO.puts("L3 (Linguistic): Human-readable epistemic state handling")
    IO.puts(String.duplicate("=", 80) <> "\n")

    Benchee.run(
      %{
        "prismatic_nabla/EpistemicState.create/default" => fn ->
          PrismaticNabla.new_epistemic_state()
        end,
        "prismatic_nabla/EpistemicState.create/with_options" => fn ->
          PrismaticNabla.new_epistemic_state(context: %{domain: :security})
        end,
        "prismatic_nabla/EpistemicState.generate/local" => fn ->
          generate_epistemic_state()
        end,
        "prismatic_nabla/EpistemicState.generate/with_context" => fn ->
          generate_epistemic_state(context: %{source: "benchmark"})
        end,
        "prismatic_nabla/EpistemicState.assess_consciousness/default" => fn ->
          state = PrismaticNabla.new_epistemic_state()
          PrismaticNabla.assess_consciousness(state)
        end,
        "prismatic_nabla/EpistemicState.assess_consciousness/with_threshold" => fn ->
          state = PrismaticNabla.new_epistemic_state()
          PrismaticNabla.assess_consciousness(state, %{threshold: 0.5})
        end,
        "prismatic_nabla/EpistemicState.get/from_hypothesis" => fn ->
          h = generate_hypothesis(signal_count: 5)
          PrismaticNabla.epistemic_state(h)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 11: Level-Based Processing
  # ==========================================================================

  @doc """
  Suite 11: Level-Based Processing Benchmarks
  Integration: NABLA-Infinity level processing
  """
  def suite_level_processing do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 11: Level-Based Processing")
    IO.puts("Integration: NABLA-Infinity level processing")
    IO.puts(String.duplicate("=", 80) <> "\n")

    simple_input = "This is a simple test input for processing."
    complex_input = """
    The security analysis reveals multiple potential vulnerabilities.
    Risk assessment indicates medium severity with data exposure concerns.
    Mitigation strategies should include encryption and access controls.
    """

    Benchee.run(
      %{
        "prismatic_nabla/LevelProcessor.process_level/0_raw_perception" => fn ->
          PrismaticNabla.process_level(0, simple_input)
        end,
        "prismatic_nabla/LevelProcessor.process_level/1_belief_formation" => fn ->
          PrismaticNabla.process_level(1, simple_input)
        end,
        "prismatic_nabla/LevelProcessor.process_level/4_contradiction" => fn ->
          PrismaticNabla.process_level(4, simple_input)
        end,
        "prismatic_nabla/LevelProcessor.process_level/8_ethical" => fn ->
          PrismaticNabla.process_level(8, simple_input)
        end,
        "prismatic_nabla/LevelProcessor.process_to_level/4" => fn ->
          PrismaticNabla.process_to_level(simple_input, 4)
        end,
        "prismatic_nabla/LevelProcessor.process_to_level/8" => fn ->
          PrismaticNabla.process_to_level(simple_input, 8)
        end,
        "prismatic_nabla/LevelProcessor.process_to_level/13_formal" => fn ->
          PrismaticNabla.process_to_level(simple_input, 13)
        end,
        "prismatic_nabla/LevelProcessor.process_infinity/simple" => fn ->
          PrismaticNabla.process_infinity(simple_input)
        end,
        "prismatic_nabla/LevelProcessor.process_infinity/complex" => fn ->
          PrismaticNabla.process_infinity(complex_input)
        end
      },
      warmup: 1,
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 12: Comprehensive Integration Tests
  # ==========================================================================

  @doc """
  Suite 12: Comprehensive Integration Tests Benchmarks
  Integration: Full system integration testing
  """
  def suite_comprehensive_integration do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 12: Comprehensive Integration Tests")
    IO.puts("Integration: Full system integration testing")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Complex scenario signals
    security_signals = generate_signals(8, time_spread: true, diverse_modalities: true)
    medical_signals = generate_signals(6, time_spread: true, diverse_modalities: true)

    Benchee.run(
      %{
        "prismatic_nabla/Integration.full_pipeline/security" => fn ->
          {:ok, h} = PrismaticNabla.create_hypothesis(:risk, "security_threat", security_signals)
          conf = Confidence.calculate(h)
          gate = TrinityGate.evaluate(h)
          {:ok, axioms} = Axioms.enforce_all(h)
          {conf, gate, axioms}
        end,
        "prismatic_nabla/Integration.full_pipeline/medical" => fn ->
          {:ok, h} = PrismaticNabla.create_hypothesis(:existence, "medical_condition", medical_signals)
          PrismaticNabla.evaluate(h)
        end,
        "prismatic_nabla/Integration.hypothesis_evaluation/parallel" => fn ->
          hypotheses = Enum.map(1..5, fn i ->
            generate_hypothesis(signal_count: 5, subject: "parallel_#{i}")
          end)

          Task.async_stream(hypotheses, fn h ->
            {Confidence.calculate(h), TrinityGate.evaluate(h)}
          end)
          |> Enum.to_list()
        end,
        "prismatic_nabla/Integration.hypothesis_evaluation/sequential" => fn ->
          hypotheses = Enum.map(1..5, fn i ->
            generate_hypothesis(signal_count: 5, subject: "sequential_#{i}")
          end)

          Enum.map(hypotheses, fn h ->
            {Confidence.calculate(h), TrinityGate.evaluate(h)}
          end)
        end,
        "prismatic_nabla/Integration.axiom_enforcement/batch" => fn ->
          contexts = Enum.map(1..10, fn _ ->
            generate_axiom_context(signal_count: 3)
          end)

          Enum.map(contexts, &Axioms.enforce_all/1)
        end,
        "prismatic_nabla/Integration.introspection/full" => fn ->
          levels = PrismaticNabla.levels()
          axioms = PrismaticNabla.axioms()
          indicators = PrismaticNabla.consciousness_indicators()
          {length(levels), length(axioms), length(indicators)}
        end,
        "prismatic_nabla/Integration.epistemic_consciousness/assessment" => fn ->
          state = PrismaticNabla.new_epistemic_state()
          {:ok, assessment} = PrismaticNabla.assess_consciousness(state)
          {state, assessment}
        end,
        "prismatic_nabla/Integration.infinity_pipeline/complex" => fn ->
          complex_input = """
          The analysis reveals significant patterns in the data.
          Multiple sources confirm the hypothesis with varying degrees of confidence.
          Contradictory evidence exists but has been acknowledged.
          Time-series data shows consistent trends over 30 days.
          """
          PrismaticNabla.process_infinity(complex_input)
        end
      },
      warmup: 1,
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Main Runner
  # ==========================================================================

  @doc """
  Runs all benchmark suites.
  """
  def run_all do
    IO.puts("""

    ===============================================================================
                        PRISMATIC NABLA BENCHMARK SUITE
    ===============================================================================

    NABLA-Infinity Epistemic Framework (14 Levels):
      L0-L13: Raw Perception through Formal Validation
      L-inf: Recursive Convergence

    Core Components:
      - Confidence Calculation (3 factors: time, modality, contradiction)
      - 7 Non-Negotiable Axioms
      - Trinity Gate (3 layers: Structural, Logical, Formal)
      - Epistemic State Management

    Total: 12 Suites, 95+ Individual Benchmarks

    ===============================================================================
    """)

    start_time = System.monotonic_time(:second)

    # Run all suites
    suite_confidence_calculation()
    suite_uncertainty_quantification()
    suite_belief_formation()
    suite_contradiction_detection()
    suite_signal_processing()
    suite_axiom_verification()
    suite_trinity_gate_layer1()
    suite_trinity_gate_layer2_3()
    suite_full_pipeline()
    suite_epistemic_state()
    suite_level_processing()
    suite_comprehensive_integration()

    end_time = System.monotonic_time(:second)
    duration = end_time - start_time

    IO.puts("""

    ===============================================================================
                         BENCHMARK SUITE COMPLETE
    ===============================================================================

    Total Runtime: #{duration} seconds
    Suites Executed: 12
    Individual Benchmarks: 95+

    NABLA Architecture Coverage:
      - Confidence Calculation: Time persistence, modal convergence, contradictions
      - Uncertainty Quantification: Factor analysis, boundaries
      - Belief Formation: All hypothesis types
      - Contradiction Detection: Density-based impact analysis
      - Signal Processing: Generation, modality handling
      - Axiom Verification: All 7 axioms
      - Trinity Gate: All 3 layers (Structural, Logical, Formal)
      - Full Pipeline: End-to-end evaluation
      - Epistemic State: Consciousness assessment
      - Level Processing: 15 NABLA levels
      - Integration: Parallel and sequential processing

    ===============================================================================
    """)
  end
end

# =============================================================================
# Execute Benchmarks
# =============================================================================

IO.puts("Starting Prismatic NABLA Benchmark Suite...")
IO.puts("Warming up application...")
Process.sleep(1000)

# Run all benchmark suites
PrismaticNabla.Benchmark.run_all()
