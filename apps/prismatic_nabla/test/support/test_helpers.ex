defmodule PrismaticNabla.TestHelpers do
  @moduledoc """
  Test helpers for NABLA-Infinity cognitive framework testing.

  Provides comprehensive factories for signals, beliefs, hypotheses,
  and complex test scenarios across all 13 + infinity levels.
  """

  alias PrismaticNabla.Hypothesis
  alias PrismaticNabla.Types.EpistemicState

  # ===========================================================================
  # Signal Factories
  # ===========================================================================

  @doc """
  Creates a signal with specified modality and confidence.
  """
  def create_signal(modality \\ :textual, confidence \\ 0.8, opts \\ []) do
    %{
      id: "sig-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}",
      modality: modality,
      confidence: confidence,
      content: Keyword.get(opts, :content, generate_content(modality)),
      source: Keyword.get(opts, :source, :test_source),
      timestamp: Keyword.get(opts, :timestamp, DateTime.utc_now()),
      metadata: Keyword.get(opts, :metadata, %{test_generated: true})
    }
  end

  @doc """
  Creates multi-modal signal set for convergence testing.
  """
  def create_multimodal_signals(count \\ 3) do
    modalities = [:textual, :visual, :auditory, :structured, :temporal]

    1..count
    |> Enum.map(fn i ->
      modality = Enum.at(modalities, rem(i - 1, length(modalities)))
      create_signal(modality, 0.7 + i * 0.1, content: "test_content_#{i}")
    end)
  end

  @doc """
  Creates contradictory signals for conflict testing.
  """
  def create_contradictory_signals do
    base_signal = create_signal(:textual, 0.9, content: "X is positive")
    contradicting_signal = create_signal(:textual, 0.8, content: "X is negative")

    [base_signal, contradicting_signal]
  end

  # ===========================================================================
  # Belief Factories
  # ===========================================================================

  @doc """
  Creates a belief with supporting signals.
  """
  def create_belief(type \\ :factual, confidence \\ 0.7, opts \\ []) do
    supporting_signals = Keyword.get(opts, :signals, create_multimodal_signals(2))

    %{
      id: "bel-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}",
      type: type,
      level: Keyword.get(opts, :level, 1),
      content:
        Keyword.get(opts, :content, %{
          subject: "test_entity",
          predicate: "has_property",
          value: "test_value"
        }),
      confidence: confidence,
      supporting_signals: supporting_signals,
      contradicting_signals: Keyword.get(opts, :contradicting, []),
      derived_from: Enum.map(supporting_signals, & &1.id),
      timestamp: DateTime.utc_now(),
      last_updated: DateTime.utc_now(),
      decay_rate: 0.01,
      metadata: Keyword.get(opts, :metadata, %{test_generated: true})
    }
  end

  @doc """
  Creates a set of beliefs with different types and confidence levels.
  """
  def create_belief_system(count \\ 5) do
    types = [:factual, :goal, :meta, :normative, :hypothetical]

    1..count
    |> Enum.map(fn i ->
      type = Enum.at(types, rem(i - 1, length(types)))
      confidence = 0.5 + i * 0.1

      create_belief(type, confidence,
        content: %{subject: "entity_#{i}", predicate: "has_#{type}", value: i},
        level: min(i, 12)
      )
    end)
  end

  # ===========================================================================
  # Hypothesis Factories
  # ===========================================================================

  @doc """
  Creates a hypothesis with specified type and signals.
  """
  def create_hypothesis(type \\ :existence, opts \\ []) do
    signals = Keyword.get(opts, :signals, create_multimodal_signals(3))
    subject = Keyword.get(opts, :subject, "test_subject")
    assumptions = Keyword.get(opts, :assumptions, [%{premise: "test_assumption"}])

    hypothesis_opts =
      opts
      |> Keyword.put(:assumptions, assumptions)
      |> Keyword.delete(:signals)
      |> Keyword.delete(:subject)

    case Hypothesis.create(type, subject, signals, hypothesis_opts) do
      {:ok, hypothesis} -> hypothesis
      {:error, reason} -> raise "Failed to create test hypothesis: #{inspect(reason)}"
    end
  end

  @doc """
  Creates hypotheses of all 6 types for comprehensive testing.
  """
  def create_all_hypothesis_types do
    types = [:existence, :identity, :relation, :control, :behavior, :risk]

    Enum.map(types, fn type ->
      create_hypothesis(type,
        subject: "#{type}_test_subject",
        statement: "Test #{type} hypothesis"
      )
    end)
  end

  # ===========================================================================
  # Epistemic State Factories
  # ===========================================================================

  @doc """
  Creates an epistemic state with beliefs and consciousness indicators.
  """
  def create_epistemic_state(opts \\ []) do
    beliefs = Keyword.get(opts, :beliefs, create_belief_system(3))

    state = EpistemicState.new()

    # Add beliefs
    state =
      Enum.reduce(beliefs, state, fn belief, acc ->
        EpistemicState.add_belief(acc, belief)
      end)

    # Update consciousness indicators
    consciousness_indicators = %{
      self_reference: 0.7,
      intentionality: 0.6,
      qualia_emergence: 0.5,
      temporal_continuity: 0.8,
      agency_perception: 0.6,
      meta_cognitive_awareness: 0.4
    }

    EpistemicState.update_consciousness_indicators(state, consciousness_indicators)
  end

  # ===========================================================================
  # Level Processing Factories
  # ===========================================================================

  @doc """
  Creates level input with complete dependency chain.
  """
  def create_level_input(target_level, opts \\ []) do
    base_signals = Keyword.get(opts, :signals, create_multimodal_signals(4))

    # Build dependency outputs for levels 0 to target_level - 1
    dependency_outputs =
      0..(target_level - 1)
      |> Enum.into(%{}, fn level ->
        {level, create_level_output(level, signals: base_signals)}
      end)

    %{
      signals: base_signals,
      dependency_outputs: dependency_outputs,
      previous_output:
        if target_level > 0 do
          Map.get(dependency_outputs, target_level - 1, %{})
        else
          %{}
        end,
      context: Keyword.get(opts, :context, %{})
    }
  end

  @doc """
  Creates expected output structure for a given level.
  """
  def create_level_output(level, opts \\ []) do
    signals = Keyword.get(opts, :signals, create_multimodal_signals(2))
    beliefs = Keyword.get(opts, :beliefs, create_belief_system(2))

    base_output = %{
      beliefs: beliefs,
      confidence: 0.75,
      level: level,
      processed_at: DateTime.utc_now(),
      signals_processed: length(signals)
    }

    # Add level-specific outputs
    case level do
      # Raw Perception
      0 ->
        Map.merge(base_output, %{
          signals: signals,
          modalities_detected: [:textual, :visual],
          encoding: %{signal_count: length(signals)}
        })

      # Belief Formation
      1 ->
        Map.merge(base_output, %{
          belief_count: length(beliefs),
          signal_count: length(signals),
          modalities_used: [:textual, :visual]
        })

      # Emotional Modulation
      3 ->
        Map.merge(base_output, %{
          emotional_state: %{dominant_emotion: :neutral, valence: 0.1, arousal: 0.4},
          emotional_intensity: 0.5,
          emotion_differentiation: 0.6,
          mood_state: :neutral
        })

      # Contradiction Detection
      4 ->
        Map.merge(base_output, %{
          contradictions: [],
          contradiction_count: 0,
          consistency_score: 0.9,
          contradiction_types: %{}
        })

      # Social Inference
      5 ->
        Map.merge(base_output, %{
          agents: [%{id: :self, type: :self}],
          goal_attributions: [],
          trait_inferences: [],
          relationships: [],
          self_as_agent: true,
          autonomy_perception: 0.7
        })

      # Recursive Convergence
      :infinity ->
        Map.merge(base_output, %{
          converged: false,
          convergence_score: 0.7,
          attractor_class: :stable,
          consciousness_assessment: %{overall_score: 0.6, emergence_level: :proto_conscious},
          recursion_complete: true
        })

      _ ->
        base_output
    end
  end

  # ===========================================================================
  # Scenario Builders
  # ===========================================================================

  @doc """
  Creates a complex test scenario with full pipeline processing.
  """
  def create_full_pipeline_scenario do
    # Create diverse input signals
    signals = [
      create_signal(:textual, 0.9, content: "User Alice exists in system"),
      create_signal(:structured, 0.8, content: %{user_id: "alice_123", active: true}),
      create_signal(:visual, 0.7, content: "profile_image_data"),
      create_signal(:temporal, 0.85, content: [%{event: "login", timestamp: DateTime.utc_now()}])
    ]

    # Create input for level 0 (starting point)
    level_0_input = %{
      signals: signals,
      context: %{scenario: "user_existence_verification"}
    }

    %{
      name: "Full Pipeline Test",
      description: "Tests complete NABLA pipeline from perception to convergence",
      initial_input: level_0_input,
      expected_levels: Enum.to_list(0..12) ++ [:infinity],
      assertions: %{
        level_0: fn output ->
          length(output.signals) == 4 && :textual in output.modalities_detected
        end,
        level_1: fn output ->
          length(output.beliefs) > 0 && output.confidence > 0.5
        end,
        level_4: fn output ->
          is_number(output.consistency_score) && output.contradiction_count >= 0
        end,
        level_infinity: fn output ->
          is_boolean(output.converged) && output.recursion_complete == true
        end
      }
    }
  end

  @doc """
  Creates a contradiction detection scenario for testing crisis handling.
  """
  def create_contradiction_scenario do
    contradictory_signals = create_contradictory_signals()

    # Add some consistent signals to create mixed situation
    consistent_signals = create_multimodal_signals(2)
    all_signals = contradictory_signals ++ consistent_signals

    %{
      name: "Contradiction Detection Test",
      description: "Tests system response to contradictory evidence",
      initial_input: %{
        signals: all_signals,
        context: %{scenario: "contradiction_handling"}
      },
      expected_contradictions: 1,
      assertions: %{
        level_4: fn output ->
          output.contradiction_count >= 1 &&
            output.consistency_score < 1.0 &&
            length(output.contradictions) > 0
        end,
        level_10: fn output ->
          # Should detect crisis and attempt decomposition
          Map.has_key?(output, :crisis_analysis)
        end
      }
    }
  end

  # ===========================================================================
  # Private Helpers
  # ===========================================================================

  defp generate_content(:textual), do: "Generated text content for testing"
  defp generate_content(:visual), do: <<0xFF, 0xD8, 0xFF, "fake_image_data">>
  defp generate_content(:auditory), do: <<0x52, 0x49, 0x46, 0x46, "fake_audio">>
  defp generate_content(:structured), do: %{key: "value", number: 42, active: true}
  defp generate_content(:temporal), do: [%{timestamp: DateTime.utc_now(), event: "test"}]
  defp generate_content(_), do: "unknown_modality_content"

  @doc """
  Asserts that a level output has required structure and content.
  """
  def assert_valid_level_output(output, level) do
    # Import ExUnit.Assertions for this function
    import ExUnit.Assertions

    # Common assertions for all levels
    assert is_map(output)
    assert Map.has_key?(output, :confidence)
    assert is_number(output.confidence)
    assert output.confidence >= 0.0 and output.confidence <= 1.0

    # Level-specific assertions
    cond do
      level == 0 ->
        assert Map.has_key?(output, :signals)
        assert is_list(output.signals)

      level in 1..13 ->
        # Levels 1-13 may have beliefs or be processed differently
        # Check for either beliefs or valid output structure
        if Map.has_key?(output, :beliefs) do
          assert is_list(output.beliefs)
        else
          # Output might have warning structure for insufficient signals
          assert Map.has_key?(output, :metadata) or Map.has_key?(output, :warning)
        end

      level == :infinity ->
        assert Map.has_key?(output, :converged)
        assert is_boolean(output.converged)
        assert Map.has_key?(output, :recursion_complete)
        assert output.recursion_complete == true

      true ->
        # Unknown level - just ensure it's a valid map
        assert is_map(output)
    end

    output
  end

  @doc """
  Creates a performance benchmark scenario for timing tests.
  """
  def create_benchmark_scenario(signal_count \\ 100) do
    signals =
      1..signal_count
      |> Enum.map(fn i ->
        modality = Enum.at([:textual, :structured, :visual], rem(i, 3))
        create_signal(modality, 0.5 + rem(i, 5) * 0.1)
      end)

    %{
      name: "Performance Benchmark",
      description: "Large signal set for performance testing",
      signal_count: signal_count,
      initial_input: %{
        signals: signals,
        context: %{scenario: "performance_test", timing: true}
      },
      performance_targets: %{
        # ms
        level_0: 100,
        # ms
        level_1: 200,
        # ms
        level_4: 150,
        # ms
        level_infinity: 500
      }
    }
  end
end
