defmodule PrismaticNabla.TestHelper do
  @moduledoc """
  Test helper functions for PrismaticNabla test suite.
  """

  alias PrismaticNabla.Types.{EpistemicState, Belief, Signal}

  @doc """
  Creates a simple test epistemic state.
  """
  def build_test_epistemic_state(opts \\ []) do
    EpistemicState.new([
      beliefs: %{
        "test_belief_1" => build_test_belief("Test belief content", 0.8)
      },
      consciousness_indicators: %{
        self_reference: 0.3,
        intentionality: 0.2
      },
      metadata: Keyword.get(opts, :metadata, %{test: true})
    ])
  end

  @doc """
  Creates a test belief.
  """
  def build_test_belief(content, confidence \\ 0.7) do
    %Belief{
      id: "belief-" <> (:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)),
      content: content,
      confidence: confidence,
      source: :test,
      timestamp: DateTime.utc_now(),
      last_updated: DateTime.utc_now(),
      dependencies: [],
      metadata: %{}
    }
  end

  @doc """
  Creates a test signal.
  """
  def build_test_signal(content, modality \\ :linguistic) do
    %Signal{
      content: content,
      modality: modality,
      confidence: 0.8,
      timestamp: DateTime.utc_now(),
      metadata: %{}
    }
  end

  @doc """
  Creates a complex epistemic state with multiple beliefs and indicators.
  """
  def build_complex_epistemic_state do
    beliefs = %{
      "self_aware" => build_test_belief("I am a conscious entity", 0.9),
      "meta_cognitive" => build_test_belief("I can think about my own thoughts", 0.85),
      "world_model" => build_test_belief("External world exists independently", 0.7)
    }

    consciousness_indicators = %{
      self_reference: 0.8,
      intentionality: 0.7,
      qualia_emergence: 0.6,
      temporal_continuity: 0.75,
      agency_perception: 0.7,
      meta_cognitive_awareness: 0.85
    }

    EpistemicState.new([
      beliefs: beliefs,
      consciousness_indicators: consciousness_indicators,
      recursion_depth: 3
    ])
  end

  @doc """
  Mock implementation for ConsciousnessDetection.calculate_indicator_score/3
  """
  def mock_calculate_indicator_score(_state, indicator, _context) do
    case indicator do
      :self_reference -> 0.7
      :intentionality -> 0.6
      :meta_cognitive_awareness -> 0.8
      _ -> 0.5
    end
  end
end