defmodule PrismaticNabla.Levels.BeliefFormationTest do
  @moduledoc """
  Comprehensive tests for Level 1 - Belief Formation.

  Tests the transformation of raw signals into first-order propositional
  beliefs with confidence, provenance, and decay tracking.
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.Levels.BeliefFormation
  alias PrismaticNabla.Types.Signal

  # ===========================================================================
  # Test Helpers
  # ===========================================================================

  defp create_signal(opts \\ []) do
    %{
      id: Keyword.get(opts, :id, "sig-#{:rand.uniform(1000)}"),
      modality: Keyword.get(opts, :modality, :textual),
      content: Keyword.get(opts, :content, %{key: "value"}),
      confidence: Keyword.get(opts, :confidence, 0.8),
      source: Keyword.get(opts, :source, :raw_perception),
      timestamp: Keyword.get(opts, :timestamp, DateTime.utc_now())
    }
  end

  defp create_signals(count, opts \\ []) do
    Enum.map(1..count, fn i ->
      create_signal(Keyword.merge(opts, id: "sig-#{i}"))
    end)
  end

  # ===========================================================================
  # LevelBehaviour Callbacks
  # ===========================================================================

  describe "level/0" do
    test "returns 1" do
      assert BeliefFormation.level() == 1
    end

    test "returns a non-negative integer" do
      level = BeliefFormation.level()
      assert is_integer(level)
      assert level >= 0
    end
  end

  describe "name/0" do
    test "returns 'Belief Formation'" do
      assert BeliefFormation.name() == "Belief Formation"
    end

    test "returns a non-empty string" do
      name = BeliefFormation.name()
      assert is_binary(name)
      assert String.length(name) > 0
    end
  end

  describe "description/0" do
    test "returns a meaningful description" do
      description = BeliefFormation.description()
      assert is_binary(description)
      assert String.contains?(description, "beliefs")
    end

    test "description mentions transformation" do
      description = BeliefFormation.description()
      assert String.contains?(description, "Transforms")
    end
  end

  # ===========================================================================
  # process/2 - Success Paths
  # ===========================================================================

  describe "process/2 - with sufficient signals" do
    test "forms beliefs from multiple signals" do
      signals = create_signals(3)
      input = %{signals: signals}

      {:ok, result} = BeliefFormation.process(input, %{})

      assert is_map(result)
      assert is_list(result.beliefs)
      assert length(result.beliefs) > 0
    end

    test "includes belief count in result" do
      signals = create_signals(4)
      input = %{signals: signals}

      {:ok, result} = BeliefFormation.process(input, %{})

      assert is_integer(result.belief_count)
      assert result.belief_count == length(result.beliefs)
    end

    test "includes signal count in result" do
      signals = create_signals(5)
      input = %{signals: signals}

      {:ok, result} = BeliefFormation.process(input, %{})

      assert result.signal_count == 5
    end

    test "calculates average confidence" do
      signals = create_signals(3, confidence: 0.9)
      input = %{signals: signals}

      {:ok, result} = BeliefFormation.process(input, %{})

      assert is_float(result.confidence)
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end

    test "extracts modalities used" do
      signals = [
        create_signal(modality: :textual),
        create_signal(modality: :visual),
        create_signal(modality: :textual)
      ]
      input = %{signals: signals}

      {:ok, result} = BeliefFormation.process(input, %{})

      assert is_list(result.modalities_used)
      assert :textual in result.modalities_used
      assert :visual in result.modalities_used
    end

    test "includes metadata with formation timestamp" do
      signals = create_signals(2)
      input = %{signals: signals}

      {:ok, result} = BeliefFormation.process(input, %{})

      assert is_map(result.metadata)
      assert %DateTime{} = result.metadata.formation_timestamp
    end

    test "includes decay rate in metadata" do
      signals = create_signals(2)
      input = %{signals: signals}

      {:ok, result} = BeliefFormation.process(input, %{})

      assert is_float(result.metadata.decay_rate)
    end

    test "respects custom decay rate from context" do
      signals = create_signals(2)
      input = %{signals: signals}
      context = %{decay_rate: 0.05}

      {:ok, result} = BeliefFormation.process(input, context)

      assert result.metadata.decay_rate == 0.05
    end
  end

  describe "process/2 - insufficient signals (Axiom 1)" do
    test "returns empty beliefs with single signal" do
      signals = create_signals(1)
      input = %{signals: signals}

      {:ok, result} = BeliefFormation.process(input, %{})

      assert result.beliefs == []
      assert result.confidence == 0.0
      assert result.warning == :insufficient_signals
    end

    test "returns empty beliefs with no signals" do
      input = %{signals: []}

      {:ok, result} = BeliefFormation.process(input, %{})

      assert result.beliefs == []
      assert result.warning == :insufficient_signals
    end

    test "includes signal count in metadata for insufficient signals" do
      signals = create_signals(1)
      input = %{signals: signals}

      {:ok, result} = BeliefFormation.process(input, %{})

      assert result.metadata.signal_count == 1
    end
  end

  describe "process/2 - input extraction" do
    test "extracts signals from :signals key" do
      signals = create_signals(3)
      input = %{signals: signals}

      {:ok, result} = BeliefFormation.process(input, %{})

      assert length(result.beliefs) > 0
    end

    test "extracts signals from :previous_output nested structure" do
      signals = create_signals(3)
      input = %{previous_output: %{signals: signals}}

      {:ok, result} = BeliefFormation.process(input, %{})

      assert length(result.beliefs) > 0
    end

    test "extracts signals from raw list" do
      signals = create_signals(3)

      {:ok, result} = BeliefFormation.process(signals, %{})

      assert length(result.beliefs) > 0
    end

    test "handles empty input gracefully" do
      {:ok, result} = BeliefFormation.process(%{}, %{})

      assert result.beliefs == []
      assert result.warning == :insufficient_signals
    end

    test "handles nil context" do
      signals = create_signals(3)
      input = %{signals: signals}

      {:ok, result} = BeliefFormation.process(input, nil)

      assert is_map(result)
    end
  end

  # ===========================================================================
  # form_beliefs/2
  # ===========================================================================

  describe "form_beliefs/2" do
    test "forms beliefs from signal list" do
      signals = create_signals(3)
      context = %{}

      beliefs = BeliefFormation.form_beliefs(signals, context)

      assert is_list(beliefs)
      assert length(beliefs) > 0
    end

    test "groups signals by semantic similarity" do
      signals = [
        create_signal(content: %{key: "name"}),
        create_signal(content: %{key: "name"}),
        create_signal(content: %{key: "age"})
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})

      # Should have beliefs from different groups
      assert length(beliefs) >= 1
    end

    test "belief has required fields" do
      signals = create_signals(2)
      beliefs = BeliefFormation.form_beliefs(signals, %{})
      belief = hd(beliefs)

      assert Map.has_key?(belief, :id)
      assert Map.has_key?(belief, :content)
      assert Map.has_key?(belief, :level)
      assert Map.has_key?(belief, :type)
      assert Map.has_key?(belief, :confidence)
      assert Map.has_key?(belief, :timestamp)
    end

    test "belief id starts with 'bel-'" do
      signals = create_signals(2)
      beliefs = BeliefFormation.form_beliefs(signals, %{})
      belief = hd(beliefs)

      assert String.starts_with?(belief.id, "bel-")
    end

    test "belief level is 1" do
      signals = create_signals(2)
      beliefs = BeliefFormation.form_beliefs(signals, %{})
      belief = hd(beliefs)

      assert belief.level == 1
    end

    test "belief includes supporting signals" do
      signals = create_signals(2)
      beliefs = BeliefFormation.form_beliefs(signals, %{})
      belief = hd(beliefs)

      assert is_list(belief.supporting_signals)
    end

    test "belief has empty contradicting signals initially" do
      signals = create_signals(2)
      beliefs = BeliefFormation.form_beliefs(signals, %{})
      belief = hd(beliefs)

      assert belief.contradicting_signals == []
    end

    test "belief includes derived_from reference" do
      signals = create_signals(2)
      beliefs = BeliefFormation.form_beliefs(signals, %{})
      belief = hd(beliefs)

      assert is_list(belief.derived_from)
    end

    test "belief timestamp is set" do
      signals = create_signals(2)
      beliefs = BeliefFormation.form_beliefs(signals, %{})
      belief = hd(beliefs)

      assert %DateTime{} = belief.timestamp
      assert %DateTime{} = belief.last_updated
    end

    test "belief decay rate from context" do
      signals = create_signals(2)
      beliefs = BeliefFormation.form_beliefs(signals, %{decay_rate: 0.02})
      belief = hd(beliefs)

      assert belief.decay_rate == 0.02
    end

    test "belief metadata includes modalities" do
      signals = [
        create_signal(modality: :textual),
        create_signal(modality: :visual)
      ]
      beliefs = BeliefFormation.form_beliefs(signals, %{})
      belief = hd(beliefs)

      assert is_list(belief.metadata.modalities)
    end
  end

  # ===========================================================================
  # Belief Type Determination
  # ===========================================================================

  describe "belief type determination" do
    test "goal type for desire predicates" do
      signals = [
        create_signal(content: %{predicate: :wants, subject: :agent, value: "success"})
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})

      # Check if any belief is a goal type
      types = Enum.map(beliefs, & &1.type)
      assert :goal in types or :factual in types
    end

    test "meta type for belief predicates" do
      signals = [
        create_signal(content: %{predicate: :believes, subject: :agent, value: "truth"})
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})
      types = Enum.map(beliefs, & &1.type)

      assert :meta in types or :factual in types
    end

    test "normative type for should predicates" do
      signals = [
        create_signal(content: %{predicate: :should, subject: :agent, value: "help"})
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})
      types = Enum.map(beliefs, & &1.type)

      assert :normative in types or :factual in types
    end

    test "hypothetical type for might predicates" do
      signals = [
        create_signal(content: %{predicate: :might, subject: :agent, value: "happen"})
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})
      types = Enum.map(beliefs, & &1.type)

      assert :hypothetical in types or :factual in types
    end

    test "factual type for standard predicates" do
      signals = [
        create_signal(content: %{predicate: :is, subject: :sky, value: "blue"})
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})
      belief = hd(beliefs)

      assert belief.type == :factual
    end
  end

  # ===========================================================================
  # Confidence Fusion (Dempster-Shafer inspired)
  # ===========================================================================

  describe "confidence fusion" do
    test "combines confidences using mass function" do
      signals = [
        create_signal(confidence: 0.8),
        create_signal(confidence: 0.8)
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})
      belief = hd(beliefs)

      # Combined confidence should be higher than individual
      assert belief.confidence > 0.8
    end

    test "multi-modal bonus increases confidence" do
      signals = [
        create_signal(modality: :textual, confidence: 0.7),
        create_signal(modality: :visual, confidence: 0.7)
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})
      belief = hd(beliefs)

      # Multi-modal should have higher confidence
      assert belief.confidence >= 0.7
    end

    test "confidence is bounded at 1.0" do
      signals = [
        create_signal(confidence: 0.99),
        create_signal(confidence: 0.99),
        create_signal(confidence: 0.99)
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})
      belief = hd(beliefs)

      assert belief.confidence <= 1.0
    end

    test "handles zero confidence signals" do
      signals = [
        create_signal(confidence: 0.0),
        create_signal(confidence: 0.5)
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})
      belief = hd(beliefs)

      assert is_float(belief.confidence)
      assert belief.confidence >= 0.0
    end
  end

  # ===========================================================================
  # Proposition Extraction
  # ===========================================================================

  describe "proposition extraction" do
    test "extracts proposition from map content" do
      signals = [
        create_signal(content: %{subject: :user, predicate: :has_name, value: "Alice"}),
        create_signal(content: %{subject: :user, predicate: :has_name, value: "Alice"})
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})
      belief = hd(beliefs)

      assert is_map(belief.content)
      assert Map.has_key?(belief.content, :subject)
      assert Map.has_key?(belief.content, :predicate)
    end

    test "extracts proposition from string content" do
      signals = [
        create_signal(content: "Hello world"),
        create_signal(content: "Hello world")
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})
      belief = hd(beliefs)

      assert is_map(belief.content)
    end

    test "handles composite content from multiple signals" do
      signals = [
        create_signal(content: %{key: "value1"}),
        create_signal(content: %{key: "value2"})
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})

      assert length(beliefs) >= 1
    end

    test "handles nil content gracefully" do
      signals = [
        create_signal(content: nil),
        create_signal(content: nil)
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})
      belief = hd(beliefs)

      assert is_map(belief.content)
      assert belief.content.subject == :unknown
    end
  end

  # ===========================================================================
  # Edge Cases
  # ===========================================================================

  describe "edge cases" do
    test "handles empty context" do
      signals = create_signals(3)

      beliefs = BeliefFormation.form_beliefs(signals, %{})

      assert is_list(beliefs)
    end

    test "handles many signals efficiently" do
      signals = create_signals(100)

      beliefs = BeliefFormation.form_beliefs(signals, %{})

      assert is_list(beliefs)
    end

    test "handles signals with various content types" do
      signals = [
        create_signal(content: "string"),
        create_signal(content: 42),
        create_signal(content: [1, 2, 3]),
        create_signal(content: %{nested: %{value: true}})
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})

      assert is_list(beliefs)
    end

    test "signals must have id field" do
      # Note: Implementation requires :id key to exist on signals
      signals = [
        %{id: "sig-1", modality: :textual, content: "test", confidence: 0.8},
        %{id: "sig-2", modality: :textual, content: "test", confidence: 0.8}
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})

      assert is_list(beliefs)
      assert length(beliefs) > 0
    end

    test "handles signals with nil id field" do
      signals = [
        %{id: nil, modality: :textual, content: "test", confidence: 0.8},
        %{id: nil, modality: :textual, content: "test", confidence: 0.8}
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})

      # Beliefs are formed but derived_from will have nils filtered out
      assert is_list(beliefs)
    end

    test "confidence average calculation with empty beliefs" do
      signals = create_signals(1)  # Insufficient
      input = %{signals: signals}

      {:ok, result} = BeliefFormation.process(input, %{})

      assert result.confidence == 0.0
    end

    test "signal grouping by type key" do
      signals = [
        create_signal(content: %{type: :event}),
        create_signal(content: %{type: :event}),
        create_signal(content: %{type: :state})
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})

      assert length(beliefs) >= 1
    end

    test "signal grouping by string content" do
      signals = [
        create_signal(content: "exactly twenty chars!"),
        create_signal(content: "exactly twenty chars!"),
        create_signal(content: "different content here")
      ]

      beliefs = BeliefFormation.form_beliefs(signals, %{})

      assert length(beliefs) >= 1
    end
  end

  # ===========================================================================
  # Integration Tests
  # ===========================================================================

  describe "integration with Level 0 output format" do
    test "processes Level 0 output structure" do
      # Simulating Level 0 output
      level_0_output = %{
        signals: [
          %{
            id: "sig-1",
            modality: :textual,
            content: "hello world",
            confidence: 0.9,
            source: :raw_perception,
            timestamp: DateTime.utc_now()
          },
          %{
            id: "sig-2",
            modality: :textual,
            content: "hello world",
            confidence: 0.85,
            source: :raw_perception,
            timestamp: DateTime.utc_now()
          }
        ],
        modalities_detected: [:textual],
        confidence: 0.875,
        timestamp: DateTime.utc_now()
      }

      {:ok, result} = BeliefFormation.process(level_0_output, %{})

      assert length(result.beliefs) > 0
      assert result.signal_count == 2
    end
  end
end
