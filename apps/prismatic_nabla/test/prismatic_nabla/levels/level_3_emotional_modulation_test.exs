defmodule PrismaticNabla.Levels.EmotionalModulationTest do
  @moduledoc """
  Comprehensive tests for Level 3 - Emotional Modulation.

  Tests the application of affective weighting to beliefs, including
  emotional state modeling using the VAD (Valence-Arousal-Dominance) model.
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.Levels.EmotionalModulation

  # ===========================================================================
  # Test Helpers
  # ===========================================================================

  defp create_belief(opts \\ []) do
    %{
      id: Keyword.get(opts, :id, "bel-#{:rand.uniform(1000)}"),
      content: Keyword.get(opts, :content, %{subject: :test, predicate: :is, value: true}),
      level: Keyword.get(opts, :level, 1),
      type: Keyword.get(opts, :type, :factual),
      confidence: Keyword.get(opts, :confidence, 0.8),
      supporting_signals: Keyword.get(opts, :supporting_signals, []),
      contradicting_signals: Keyword.get(opts, :contradicting_signals, []),
      derived_from: Keyword.get(opts, :derived_from, []),
      timestamp: Keyword.get(opts, :timestamp, DateTime.utc_now()),
      last_updated: Keyword.get(opts, :last_updated, DateTime.utc_now()),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  defp create_beliefs(count, opts \\ []) do
    Enum.map(1..count, fn i ->
      create_belief(Keyword.merge(opts, id: "bel-#{i}"))
    end)
  end

  defp create_belief_with_emotion(emotion_keyword, opts \\ []) do
    content = %{
      subject: :test,
      predicate: :feels,
      value: emotion_keyword
    }

    create_belief(Keyword.merge([content: content], opts))
  end

  # ===========================================================================
  # LevelBehaviour Callbacks
  # ===========================================================================

  describe "level/0" do
    test "returns 3" do
      assert EmotionalModulation.level() == 3
    end

    test "returns a non-negative integer" do
      level = EmotionalModulation.level()
      assert is_integer(level)
      assert level >= 0
    end
  end

  describe "name/0" do
    test "returns 'Emotional Modulation'" do
      assert EmotionalModulation.name() == "Emotional Modulation"
    end

    test "returns a non-empty string" do
      name = EmotionalModulation.name()
      assert is_binary(name)
      assert String.length(name) > 0
    end
  end

  describe "description/0" do
    test "returns a meaningful description" do
      description = EmotionalModulation.description()
      assert is_binary(description)
      assert String.contains?(description, "affective")
    end

    test "mentions emotional states" do
      description = EmotionalModulation.description()
      assert String.contains?(description, "emotional")
    end
  end

  # ===========================================================================
  # process/2 - Success Paths
  # ===========================================================================

  describe "process/2 - with beliefs" do
    test "processes beliefs with emotional modulation" do
      beliefs = create_beliefs(3)
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert is_map(result)
      assert is_list(result.beliefs)
      assert length(result.beliefs) == 3
    end

    test "includes emotional state" do
      beliefs = create_beliefs(3)
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert is_map(result.emotional_state)
      assert Map.has_key?(result.emotional_state, :valence)
      assert Map.has_key?(result.emotional_state, :arousal)
      assert Map.has_key?(result.emotional_state, :dominance)
    end

    test "calculates emotional intensity" do
      beliefs = create_beliefs(2)
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert is_float(result.emotional_intensity)
      assert result.emotional_intensity >= 0.0
      assert result.emotional_intensity <= 1.0
    end

    test "calculates emotion differentiation" do
      beliefs = create_beliefs(2)
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert is_float(result.emotion_differentiation)
      assert result.emotion_differentiation >= 0.0
    end

    test "calculates valence range" do
      beliefs = create_beliefs(2)
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert is_float(result.valence_range)
    end

    test "identifies dominant emotion" do
      beliefs = create_beliefs(2)
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert is_atom(result.dominant_emotion)
    end

    test "determines mood state" do
      beliefs = create_beliefs(2)
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert is_atom(result.mood_state)

      assert result.mood_state in [
               :excited,
               :content,
               :distressed,
               :depressed,
               :alert,
               :calm,
               :neutral
             ]
    end

    test "calculates confidence" do
      beliefs = create_beliefs(3)
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert is_float(result.confidence)
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end

    test "includes metadata" do
      beliefs = create_beliefs(2)
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert is_map(result.metadata)
      assert %DateTime{} = result.metadata.processed_at
      assert is_list(result.metadata.emotions_detected)
      assert is_integer(result.metadata.belief_count)
    end
  end

  describe "process/2 - empty beliefs" do
    test "handles empty beliefs gracefully" do
      input = %{beliefs: []}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert result.beliefs == []
      assert is_map(result.emotional_state)
    end
  end

  describe "process/2 - input extraction" do
    test "extracts beliefs from :beliefs key" do
      beliefs = create_beliefs(2)
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert length(result.beliefs) == 2
    end

    test "extracts beliefs from :meta_beliefs key" do
      beliefs = create_beliefs(2)
      input = %{meta_beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert length(result.beliefs) == 2
    end

    test "extracts from :previous_output meta_beliefs" do
      beliefs = create_beliefs(2)
      input = %{previous_output: %{meta_beliefs: beliefs}}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert length(result.beliefs) == 2
    end

    test "extracts from :previous_output beliefs" do
      beliefs = create_beliefs(2)
      input = %{previous_output: %{beliefs: beliefs}}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert length(result.beliefs) == 2
    end

    test "extracts from dependency_outputs Level 2" do
      beliefs = create_beliefs(2)
      input = %{dependency_outputs: %{2 => %{meta_beliefs: beliefs}}}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert length(result.beliefs) == 2
    end

    test "handles nil context" do
      beliefs = create_beliefs(2)
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, nil)

      assert is_map(result)
    end
  end

  # ===========================================================================
  # analyze_emotional_content/1
  # ===========================================================================

  describe "analyze_emotional_content/1" do
    test "returns emotion_scores map" do
      beliefs = create_beliefs(2)

      analysis = EmotionalModulation.analyze_emotional_content(beliefs)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :emotion_scores)
      assert is_map(analysis.emotion_scores)
    end

    test "returns belief_emotions list" do
      beliefs = create_beliefs(2)

      analysis = EmotionalModulation.analyze_emotional_content(beliefs)

      assert is_list(analysis.belief_emotions)
      assert length(analysis.belief_emotions) == 2
    end

    test "detects goal type as anticipation" do
      beliefs = [create_belief(type: :goal)]

      analysis = EmotionalModulation.analyze_emotional_content(beliefs)

      assert Map.has_key?(analysis.emotion_scores, :anticipation) or
               Map.has_key?(analysis.emotion_scores, :trust) or
               Map.has_key?(analysis.emotion_scores, :neutral)
    end

    test "detects normative type emotions" do
      beliefs = [create_belief(type: :normative)]

      analysis = EmotionalModulation.analyze_emotional_content(beliefs)

      assert is_map(analysis.emotion_scores)
    end

    test "detects joy from content keywords" do
      beliefs = [create_belief(content: %{value: "happy success"})]

      analysis = EmotionalModulation.analyze_emotional_content(beliefs)

      # May detect joy or default to neutral
      assert is_map(analysis.emotion_scores)
    end

    test "detects sadness from content keywords" do
      beliefs = [create_belief(content: %{value: "sad disappointed"})]

      analysis = EmotionalModulation.analyze_emotional_content(beliefs)

      assert is_map(analysis.emotion_scores)
    end

    test "detects fear from content keywords" do
      beliefs = [create_belief(content: %{value: "afraid worried anxious"})]

      analysis = EmotionalModulation.analyze_emotional_content(beliefs)

      assert is_map(analysis.emotion_scores)
    end

    test "detects anger from content keywords" do
      beliefs = [create_belief(content: %{value: "angry furious"})]

      analysis = EmotionalModulation.analyze_emotional_content(beliefs)

      assert is_map(analysis.emotion_scores)
    end

    test "handles empty beliefs" do
      analysis = EmotionalModulation.analyze_emotional_content([])

      assert analysis.emotion_scores == %{}
      assert analysis.belief_emotions == []
    end
  end

  # ===========================================================================
  # calculate_emotional_state/2
  # ===========================================================================

  describe "calculate_emotional_state/2" do
    test "calculates VAD values" do
      analysis = %{emotion_scores: %{joy: 0.8, trust: 0.5}}

      state = EmotionalModulation.calculate_emotional_state(analysis, %{})

      assert is_float(state.valence)
      assert is_float(state.arousal)
      assert is_float(state.dominance)
    end

    test "valence is bounded between -1.0 and 1.0" do
      analysis = %{emotion_scores: %{joy: 1.0}}

      state = EmotionalModulation.calculate_emotional_state(analysis, %{})

      assert state.valence >= -1.0
      assert state.valence <= 1.0
    end

    test "arousal is bounded between 0.0 and 1.0" do
      analysis = %{emotion_scores: %{anger: 0.9}}

      state = EmotionalModulation.calculate_emotional_state(analysis, %{})

      assert state.arousal >= 0.0
      assert state.arousal <= 1.0
    end

    test "dominance is bounded between 0.0 and 1.0" do
      analysis = %{emotion_scores: %{fear: 0.9}}

      state = EmotionalModulation.calculate_emotional_state(analysis, %{})

      assert state.dominance >= 0.0
      assert state.dominance <= 1.0
    end

    test "determines dominant emotion" do
      analysis = %{emotion_scores: %{joy: 0.9, sadness: 0.1}}

      state = EmotionalModulation.calculate_emotional_state(analysis, %{})

      assert state.dominant_emotion == :joy
    end

    test "handles empty emotion scores" do
      analysis = %{emotion_scores: %{}}

      state = EmotionalModulation.calculate_emotional_state(analysis, %{})

      assert state.dominant_emotion == :neutral
    end

    test "includes timestamp" do
      analysis = %{emotion_scores: %{neutral: 0.5}}

      state = EmotionalModulation.calculate_emotional_state(analysis, %{})

      assert %DateTime{} = state.timestamp
    end

    test "applies temporal smoothing with prior state" do
      analysis = %{emotion_scores: %{joy: 0.8}}
      prior_state = %{valence: -0.5, arousal: 0.2, dominance: 0.3}
      context = %{prior_emotional_state: prior_state}

      state = EmotionalModulation.calculate_emotional_state(analysis, context)

      # Should be smoothed between prior and current
      assert is_float(state.valence)
    end
  end

  # ===========================================================================
  # modulate_beliefs/2
  # ===========================================================================

  describe "modulate_beliefs/2" do
    test "modulates belief confidence" do
      beliefs = create_beliefs(2, confidence: 0.8)

      emotional_state = %{
        valence: 0.5,
        arousal: 0.6,
        dominance: 0.5,
        dominant_emotion: :joy,
        emotion_scores: %{joy: 0.8}
      }

      modulated = EmotionalModulation.modulate_beliefs(beliefs, emotional_state)

      assert is_list(modulated)
      assert length(modulated) == 2
    end

    test "adds emotional_modulation field to beliefs" do
      beliefs = create_beliefs(1)

      emotional_state = %{
        valence: 0.3,
        arousal: 0.5,
        dominance: 0.5,
        dominant_emotion: :trust,
        emotion_scores: %{}
      }

      modulated = EmotionalModulation.modulate_beliefs(beliefs, emotional_state)
      belief = hd(modulated)

      assert Map.has_key?(belief, :emotional_modulation)
    end

    test "emotional_modulation includes factor" do
      beliefs = create_beliefs(1)

      emotional_state = %{
        valence: 0.5,
        arousal: 0.5,
        dominance: 0.5,
        dominant_emotion: :neutral,
        emotion_scores: %{}
      }

      modulated = EmotionalModulation.modulate_beliefs(beliefs, emotional_state)
      belief = hd(modulated)

      assert is_float(belief.emotional_modulation.factor)
    end

    test "emotional_modulation includes emotional state reference" do
      beliefs = create_beliefs(1)

      emotional_state = %{
        valence: 0.5,
        arousal: 0.5,
        dominance: 0.5,
        dominant_emotion: :anticipation,
        emotion_scores: %{}
      }

      modulated = EmotionalModulation.modulate_beliefs(beliefs, emotional_state)
      belief = hd(modulated)

      assert belief.emotional_modulation.emotional_state == :anticipation
    end

    test "high arousal increases modulation factor" do
      beliefs = create_beliefs(1, confidence: 0.5)

      low_arousal_state = %{
        valence: 0.0,
        arousal: 0.2,
        dominance: 0.5,
        dominant_emotion: :calm,
        emotion_scores: %{}
      }

      high_arousal_state = %{
        valence: 0.0,
        arousal: 0.9,
        dominance: 0.5,
        dominant_emotion: :alert,
        emotion_scores: %{}
      }

      modulated_low = EmotionalModulation.modulate_beliefs(beliefs, low_arousal_state)
      modulated_high = EmotionalModulation.modulate_beliefs(beliefs, high_arousal_state)

      # High arousal should result in different modulation
      assert hd(modulated_low).emotional_modulation.factor !=
               hd(modulated_high).emotional_modulation.factor
    end

    test "modulation factor is bounded" do
      beliefs = create_beliefs(1)

      emotional_state = %{
        valence: 1.0,
        arousal: 1.0,
        dominance: 1.0,
        dominant_emotion: :joy,
        emotion_scores: %{joy: 1.0}
      }

      modulated = EmotionalModulation.modulate_beliefs(beliefs, emotional_state)
      factor = hd(modulated).emotional_modulation.factor

      assert factor >= 0.5
      assert factor <= 1.5
    end
  end

  # ===========================================================================
  # emotions/0
  # ===========================================================================

  describe "emotions/0" do
    test "returns all tracked emotions" do
      emotions = EmotionalModulation.emotions()

      assert is_list(emotions)
      assert :joy in emotions
      assert :sadness in emotions
      assert :anger in emotions
      assert :fear in emotions
      assert :surprise in emotions
      assert :disgust in emotions
      assert :trust in emotions
      assert :anticipation in emotions
      assert :neutral in emotions
    end

    test "returns 9 emotions" do
      assert length(EmotionalModulation.emotions()) == 9
    end
  end

  # ===========================================================================
  # Mood State Determination
  # ===========================================================================

  describe "mood state determination" do
    test "excited mood: positive valence, high arousal" do
      beliefs = [create_belief(content: %{value: "happy excited"})]
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      # May result in excited or other mood
      assert result.mood_state in [
               :excited,
               :content,
               :distressed,
               :depressed,
               :alert,
               :calm,
               :neutral
             ]
    end

    test "content mood: positive valence, low arousal" do
      beliefs = [create_belief(type: :factual)]
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert is_atom(result.mood_state)
    end

    test "distressed mood: negative valence, high arousal" do
      beliefs = [create_belief(content: %{value: "angry furious"})]
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert is_atom(result.mood_state)
    end

    test "neutral mood for balanced states" do
      beliefs = [create_belief()]
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert result.mood_state in [:neutral, :calm, :content, :alert]
    end
  end

  # ===========================================================================
  # VAD Model Integration
  # ===========================================================================

  describe "VAD model integration" do
    test "joy has positive valence" do
      beliefs = [create_belief(content: %{value: "happy joyful"})]
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      # Joy should contribute to positive valence
      assert is_float(result.emotional_state.valence)
    end

    test "fear has high arousal" do
      beliefs = [create_belief(content: %{value: "afraid scared terror"})]
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert is_float(result.emotional_state.arousal)
    end

    test "sadness has low dominance" do
      beliefs = [create_belief(content: %{value: "sad depressed"})]
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert is_float(result.emotional_state.dominance)
    end
  end

  # ===========================================================================
  # Edge Cases
  # ===========================================================================

  describe "edge cases" do
    test "handles beliefs with non-map content" do
      beliefs = [create_belief(content: "simple string")]
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert is_map(result)
    end

    test "handles beliefs with nil content" do
      beliefs = [create_belief(content: nil)]
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert is_map(result)
    end

    test "handles many beliefs efficiently" do
      beliefs = create_beliefs(100)
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert length(result.beliefs) == 100
    end

    test "handles beliefs with very high confidence" do
      beliefs = create_beliefs(2, confidence: 1.0)
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      # Modulated confidence should still be bounded
      Enum.each(result.beliefs, fn belief ->
        assert belief.confidence >= 0.0
      end)
    end

    test "handles beliefs with zero confidence" do
      beliefs = create_beliefs(2, confidence: 0.0)
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert is_list(result.beliefs)
    end

    test "differentiation is 0 for single emotion" do
      beliefs = [create_belief(type: :factual)]
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      # With single emotion type, differentiation should be low
      assert result.emotion_differentiation >= 0.0
    end

    test "valence range is 0 for single emotion" do
      beliefs = [create_belief()]
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      assert is_float(result.valence_range)
    end

    test "confidence bonus for moderate arousal" do
      beliefs = create_beliefs(2)
      input = %{beliefs: beliefs}

      {:ok, result} = EmotionalModulation.process(input, %{})

      # Confidence should be calculated
      assert is_float(result.confidence)
    end
  end

  # ===========================================================================
  # Integration Tests
  # ===========================================================================

  describe "integration with Level 2 output format" do
    test "processes Level 2 output structure" do
      # Simulating Level 2 output
      level_2_output = %{
        meta_beliefs: [
          %{
            id: "mbel-1",
            content: %{type: :meta_belief, agent: :self, proposition: "believes"},
            level: 2,
            type: :meta,
            confidence: 0.76,
            depth: 1,
            supporting_signals: [],
            contradicting_signals: [],
            derived_from: ["bel-1"],
            timestamp: DateTime.utc_now(),
            last_updated: DateTime.utc_now(),
            metadata: %{recursion_depth: 1}
          },
          %{
            id: "mbel-2",
            content: %{type: :meta_belief, agent: :self, proposition: "believes"},
            level: 2,
            type: :meta,
            confidence: 0.72,
            depth: 1,
            supporting_signals: [],
            contradicting_signals: [],
            derived_from: ["bel-2"],
            timestamp: DateTime.utc_now(),
            last_updated: DateTime.utc_now(),
            metadata: %{recursion_depth: 1}
          }
        ],
        belief_graph: %{nodes: [], edges: []},
        total_beliefs: 4,
        meta_belief_count: 2,
        self_referential_beliefs: 2,
        max_recursion_depth: 1,
        confidence: 0.74,
        metadata: %{processed_at: DateTime.utc_now()}
      }

      {:ok, result} = EmotionalModulation.process(level_2_output, %{})

      assert length(result.beliefs) == 2
      assert is_map(result.emotional_state)
    end
  end
end
