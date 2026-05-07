# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule CrisisTraining.CharacterVoice do
  @moduledoc """
  AI-driven character voice system for realistic scenario interactions.

  Features:
  - Contextual response generation using LLM integration
  - Character personality and emotional state tracking
  - Text-to-speech with emotional modulation
  - Behavioral pattern simulation based on user interaction
  - Dynamic character evolution throughout scenarios

  ## Architecture

  The character voice system maintains:

  1. **Character State** - Personality, emotions, stress levels, cooperation
  2. **Response Generation** - LLM-powered contextual dialogue creation
  3. **Voice Synthesis** - TTS with emotional and personality modulation
  4. **Behavioral Modeling** - Realistic response patterns and evolution
  5. **Memory System** - Conversation history and relationship tracking

  ## Usage

      character = CharacterVoice.initialize_character("marcus_williams", config)

      {:ok, response} = CharacterVoice.generate_character_response(
        character,
        user_input_analysis,
        conversation_context
      )

      {:ok, audio_data} = CharacterVoice.synthesize_speech(
        response.text,
        character.voice_settings
      )
  """

  require Logger

  @type character_config :: %{
          name: String.t(),
          personality: character_personality(),
          voice_settings: voice_settings(),
          response_patterns: [response_pattern()],
          background_context: String.t()
        }

  @type character_personality :: %{
          base_stress_level: float(),
          cooperation_potential: float(),
          emotional_volatility: float(),
          intelligence_level: float(),
          trust_threshold: float(),
          aggression_tendency: float()
        }

  @type voice_settings :: %{
          voice_id: String.t(),
          base_pitch: float(),
          speech_rate: float(),
          emotional_variance: float(),
          accent: String.t() | nil,
          voice_quality: String.t()
        }

  @type response_pattern :: %{
          trigger: String.t(),
          response_type: String.t(),
          probability: float(),
          state_changes: map()
        }

  @type character_state :: %{
          stress_level: float(),
          cooperation_level: float(),
          trust_level: float(),
          emotional_state: String.t(),
          fatigue_level: float(),
          conversation_memory: [map()]
        }

  @type character_response :: %{
          text: String.t(),
          audio: binary() | nil,
          emotional_tone: String.t(),
          character_analysis: map(),
          character_state_update: character_state(),
          coaching_note: String.t() | nil
        }

  # Character Templates

  @doc """
  Initialize a character with predefined configuration.
  """
  def initialize_character(character_id, opts \\ [])

  def initialize_character("marcus_williams", opts) do
    base_config = %{
      name: "Marcus Williams",
      age: 34,
      background:
        "Divorced father of two, recently lost his job, facing eviction. Desperate but not inherently violent.",
      personality: %{
        base_stress_level: 0.8,
        cooperation_potential: 0.6,
        emotional_volatility: 0.7,
        intelligence_level: 0.7,
        trust_threshold: 0.4,
        aggression_tendency: 0.3
      },
      voice_settings: %{
        voice_id: "male_stressed_american",
        # Slightly lower due to stress
        base_pitch: 0.85,
        # Slightly faster when anxious
        speech_rate: 1.1,
        emotional_variance: 0.4,
        accent: "american_midwest",
        voice_quality: "slightly_hoarse"
      },
      response_patterns: [
        %{
          trigger: "empathy_detected",
          response_type: "softening",
          probability: 0.8,
          state_changes: %{stress_level: -0.1, trust_level: 0.05}
        },
        %{
          trigger: "authority_assertion",
          response_type: "defensive",
          probability: 0.7,
          state_changes: %{stress_level: 0.15, cooperation_level: -0.1}
        },
        %{
          trigger: "family_mentioned",
          response_type: "emotional_breakthrough",
          probability: 0.9,
          state_changes: %{emotional_state: "vulnerable", trust_level: 0.1}
        },
        %{
          trigger: "threat_detected",
          response_type: "escalation",
          probability: 0.85,
          state_changes: %{stress_level: 0.3, cooperation_level: -0.2, trust_level: -0.15}
        },
        %{
          trigger: "understanding_shown",
          response_type: "opening_up",
          probability: 0.6,
          state_changes: %{cooperation_level: 0.1, emotional_state: "hopeful"}
        },
        %{
          trigger: "time_pressure",
          response_type: "desperation",
          probability: 0.8,
          state_changes: %{stress_level: 0.2, emotional_volatility: 0.1}
        }
      ],
      initial_state: %{
        stress_level: 0.8,
        cooperation_level: 0.2,
        trust_level: 0.1,
        emotional_state: "defensive_anxious",
        fatigue_level: 0.6,
        conversation_memory: []
      },
      conversation_style: %{
        vocabulary_level: :moderate,
        sentence_complexity: :simple,
        emotional_expression: :direct,
        cultural_background: :american_working_class
      }
    }

    # Merge with any provided customizations
    Map.merge(base_config, Enum.into(opts, %{}))
  end

  def initialize_character("sarah_chen", opts) do
    # Alternative character for different scenarios
    base_config = %{
      name: "Sarah Chen",
      age: 28,
      background:
        "Corporate whistleblower, feels betrayed by the system, highly intelligent but emotionally volatile.",
      personality: %{
        base_stress_level: 0.6,
        cooperation_potential: 0.4,
        emotional_volatility: 0.8,
        intelligence_level: 0.9,
        trust_threshold: 0.6,
        aggression_tendency: 0.4
      },
      voice_settings: %{
        voice_id: "female_professional_asian",
        base_pitch: 1.1,
        # Speaks quickly when agitated
        speech_rate: 1.3,
        emotional_variance: 0.6,
        accent: "american_west_coast",
        voice_quality: "crisp_articulate"
      },
      response_patterns: [
        %{
          trigger: "intellectual_approach",
          response_type: "engagement",
          probability: 0.8,
          state_changes: %{cooperation_level: 0.15, trust_level: 0.05}
        },
        %{
          trigger: "dismissive_attitude",
          response_type: "anger",
          probability: 0.9,
          state_changes: %{stress_level: 0.2, cooperation_level: -0.2}
        },
        %{
          trigger: "justice_mentioned",
          response_type: "passionate_response",
          probability: 0.85,
          state_changes: %{emotional_state: "determined", cooperation_level: 0.1}
        }
      ],
      initial_state: %{
        stress_level: 0.6,
        cooperation_level: 0.3,
        trust_level: 0.2,
        emotional_state: "guarded_analytical",
        fatigue_level: 0.4,
        conversation_memory: []
      },
      conversation_style: %{
        vocabulary_level: :advanced,
        sentence_complexity: :complex,
        emotional_expression: :controlled_intensity,
        cultural_background: :asian_american_professional
      }
    }

    Map.merge(base_config, Enum.into(opts, %{}))
  end

  def initialize_character(character_id, _opts) when is_binary(character_id) do
    Logger.error("Unknown character ID: #{character_id}")
    {:error, :unknown_character}
  end

  @doc """
  Generate contextual character response based on user input and current state.
  """
  def generate_character_response(character_state, user_input_analysis, context) do
    # Analyze user input to determine response triggers
    triggers = analyze_input_triggers(user_input_analysis, character_state)

    # Determine response type based on triggers and character patterns
    response_type = select_response_type(triggers, character_state.response_patterns)

    # Generate response text using LLM with character context
    case generate_response_text(character_state, user_input_analysis, response_type, context) do
      {:ok, response_text} ->
        # Calculate character state changes
        updated_state = apply_state_changes(character_state, triggers, response_type)

        # Generate emotional tone and modulation
        emotional_tone = determine_emotional_tone(updated_state, response_type)

        # Synthesize speech with character voice
        case synthesize_speech(response_text, character_state.voice_settings, emotional_tone) do
          {:ok, audio_data} ->
            character_analysis = %{
              response_type: response_type,
              triggers_activated: triggers,
              emotional_progression: %{
                before: character_state.emotional_state,
                after: updated_state.emotional_state
              },
              state_changes: calculate_state_delta(character_state, updated_state)
            }

            coaching_note =
              generate_coaching_insight(user_input_analysis, response_text, updated_state)

            response = %{
              text: response_text,
              audio: audio_data,
              emotional_tone: emotional_tone,
              character_analysis: character_analysis,
              character_state_update: updated_state,
              coaching_note: coaching_note
            }

            {:ok, response}

          {:error, reason} ->
            Logger.warning("TTS synthesis failed: #{inspect(reason)}")

            # Return response without audio
            response = %{
              text: response_text,
              audio: nil,
              emotional_tone: emotional_tone,
              character_analysis: %{response_type: response_type},
              character_state_update: updated_state,
              coaching_note: nil
            }

            {:ok, response}
        end

      {:error, reason} ->
        Logger.error("Response generation failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Synthesize speech with emotional and personality modulation.
  """
  def synthesize_speech(text, voice_settings, emotional_tone) do
    # In production, this would integrate with TTS service like Azure Cognitive Services,
    # Amazon Polly, or Google Text-to-Speech with SSML for emotional control

    # Validate inputs
    cond do
      is_nil(text) or String.trim(text) == "" ->
        {:error, :empty_text}

      String.length(text) > 5000 ->
        {:error, :text_too_long}

      is_nil(voice_settings) ->
        {:error, :invalid_voice_settings}

      true ->
        # For now, return mock audio data with metadata
        audio_data = generate_mock_audio(text, voice_settings, emotional_tone)
        {:ok, audio_data}
    end
  end

  # Private Implementation Functions

  defp analyze_input_triggers(user_analysis, _character_state) do
    triggers = []

    # Check for empathy indicators
    triggers =
      if user_analysis.language_markers.empathy > 0.6 do
        [:empathy_detected | triggers]
      else
        triggers
      end

    # Check for authority/assertiveness
    triggers =
      if user_analysis.language_markers.assertiveness > 0.8 do
        [:authority_assertion | triggers]
      else
        triggers
      end

    # Check for family/personal references
    triggers =
      if contains_family_references?(user_analysis.transcript) do
        [:family_mentioned | triggers]
      else
        triggers
      end

    # Check for threats or aggressive language
    triggers =
      if contains_threats?(user_analysis.transcript) do
        [:threat_detected | triggers]
      else
        triggers
      end

    # Check for understanding/validation
    triggers =
      if shows_understanding?(user_analysis.transcript) do
        [:understanding_shown | triggers]
      else
        triggers
      end

    # Check stress levels
    triggers =
      if user_analysis.stress_level > 0.7 do
        [:user_stress_detected | triggers]
      else
        triggers
      end

    # Check for time pressure language
    triggers =
      if contains_time_pressure?(user_analysis.transcript) do
        [:time_pressure | triggers]
      else
        triggers
      end

    triggers
  end

  defp select_response_type(triggers, response_patterns) do
    # Find matching patterns for activated triggers
    matching_patterns =
      Enum.filter(response_patterns, fn pattern ->
        pattern.trigger in Enum.map(triggers, &Atom.to_string/1)
      end)

    case matching_patterns do
      [] ->
        :neutral_response

      patterns ->
        # Select based on probability weights
        pattern = select_weighted_pattern(patterns)
        String.to_existing_atom(pattern.response_type)
    end
  end

  defp select_weighted_pattern(patterns) do
    # Simple weighted selection based on probability
    total_weight = Enum.reduce(patterns, 0.0, &(&1.probability + &2))

    if total_weight > 0 do
      random_value = :rand.uniform() * total_weight
      select_by_weight(patterns, random_value, 0.0)
    else
      List.first(patterns)
    end
  end

  defp select_by_weight([pattern | rest], target, current_weight) do
    new_weight = current_weight + pattern.probability

    if target <= new_weight do
      pattern
    else
      select_by_weight(rest, target, new_weight)
    end
  end

  defp select_by_weight([], _target, _current_weight), do: nil

  defp generate_response_text(character_state, user_analysis, response_type, context) do
    # This would integrate with LLM service for contextual response generation
    # For now, use template-based responses with character-specific variations

    # Validate inputs
    cond do
      is_nil(character_state) or is_nil(character_state.name) ->
        {:error, :invalid_character_state}

      is_nil(user_analysis) ->
        {:error, :missing_user_analysis}

      true ->
        response_templates = get_response_templates(character_state.name, response_type)

        # Select appropriate template based on current state
        template = select_template_by_state(response_templates, character_state)

        # Fill template with contextual information
        response_text = fill_response_template(template, character_state, user_analysis, context)

        {:ok, response_text}
    end
  end

  defp get_response_templates("Marcus Williams", response_type) do
    case response_type do
      :softening ->
        [
          "Look, I... I know you're just trying to help. It's just been really hard lately.",
          "I appreciate that you're listening. Not many people do that anymore.",
          "You seem different from the others. Maybe we can figure something out."
        ]

      :defensive ->
        [
          "Don't talk to me like I'm some kind of criminal! I never hurt anyone!",
          "You don't understand what it's like! Nobody does!",
          "I'm not the bad guy here. The system failed me, not the other way around."
        ]

      :emotional_breakthrough ->
        [
          "My kids... they don't deserve this. They shouldn't have to see their dad like this.",
          "I just want my children to be proud of me again. I messed up so bad.",
          "I used to be able to provide for them. Now I can't even keep a roof over their heads."
        ]

      :escalation ->
        [
          "Don't you dare threaten me! I've got nothing left to lose!",
          "You're just like all the rest! Nobody cares until it's too late!",
          "Maybe I should give you something real to worry about!"
        ]

      :opening_up ->
        [
          "I never wanted it to come to this. I just ran out of options.",
          "If I could go back and change things, I would. But I can't.",
          "I'm scared. I don't know how this ends, but I'm scared."
        ]

      :desperation ->
        [
          "Time's running out! They're going to take everything away from me!",
          "You have to understand, I can't wait anymore! I need this to be over!",
          "Every minute that passes, things get worse for my family!"
        ]

      _ ->
        [
          "I'm listening, but I don't know if I can trust you.",
          "What you're saying... I've heard it all before.",
          "I need to think about this. This isn't easy for me."
        ]
    end
  end

  defp get_response_templates("Sarah Chen", response_type) do
    case response_type do
      :engagement ->
        [
          "Finally, someone who might actually understand the complexity of this situation.",
          "Your approach is more thoughtful than I expected. I'm willing to discuss this rationally.",
          "I can respect intellectual honesty. Let's talk through this logically."
        ]

      :anger ->
        [
          "Don't you dare patronize me! I have three advanced degrees and I've seen the corruption firsthand!",
          "This dismissive attitude is exactly what's wrong with the system!",
          "You clearly don't understand the magnitude of what I'm exposing here!"
        ]

      :passionate_response ->
        [
          "This is about justice! About holding powerful people accountable for their crimes!",
          "I've sacrificed everything to bring the truth to light. That has to mean something!",
          "The public deserves to know what these corporations are hiding!"
        ]

      _ ->
        [
          "I'm evaluating your credibility based on your responses so far.",
          "I need to see evidence of good faith before I proceed.",
          "Your move. Show me you're different from the rest of them."
        ]
    end
  end

  defp get_response_templates(_character_name, _response_type) do
    [
      "I hear what you're saying.",
      "Let me think about that for a moment.",
      "This is a difficult situation for everyone."
    ]
  end

  defp select_template_by_state(templates, character_state) do
    # Select template based on current emotional and stress state
    case character_state do
      %{stress_level: stress} when stress > 0.8 ->
        # High stress - pick more intense templates
        Enum.random(templates)

      %{cooperation_level: coop} when coop > 0.6 ->
        # High cooperation - pick more collaborative templates
        List.first(templates) || Enum.random(templates)

      %{trust_level: trust} when trust < 0.3 ->
        # Low trust - pick more guarded templates
        List.last(templates) || Enum.random(templates)

      _ ->
        # Default - random selection
        Enum.random(templates)
    end
  end

  defp fill_response_template(template, character_state, _user_analysis, context) do
    # In production, this would use LLM to intelligently adapt the template
    # For now, apply simple contextual modifications

    modified_template = template

    # Add emotional intensity markers based on state
    modified_template =
      if character_state.stress_level > 0.7 do
        String.replace(modified_template, ".", "!")
      else
        modified_template
      end

    # Add hesitation markers if trust is low
    modified_template =
      if character_state.trust_level < 0.4 do
        case :rand.uniform(3) do
          1 -> "I... " <> modified_template
          2 -> modified_template <> " ...I think."
          _ -> modified_template
        end
      else
        modified_template
      end

    # Add user name if high trust
    modified_template =
      if character_state.trust_level > 0.6 and Map.get(context, :user_name) do
        String.replace(modified_template, ~r/^/, "#{context[:user_name]}, ")
      else
        modified_template
      end

    modified_template
  end

  defp apply_state_changes(current_state, triggers, response_type) do
    # Start with current state
    updated_state = current_state

    # Apply trigger-based changes
    updated_state =
      Enum.reduce(triggers, updated_state, fn trigger, state ->
        pattern =
          Enum.find(current_state.response_patterns, fn p ->
            p.trigger == Atom.to_string(trigger)
          end)

        if pattern && pattern.state_changes do
          apply_state_deltas(state, pattern.state_changes)
        else
          state
        end
      end)

    # Apply response-type specific changes
    response_changes = get_response_type_changes(response_type)
    updated_state = apply_state_deltas(updated_state, response_changes)

    # Natural state evolution over time
    updated_state = apply_natural_evolution(updated_state)

    # Ensure all values stay within bounds [0.0, 1.0]
    normalize_state_values(updated_state)
  end

  defp apply_state_deltas(state, changes) do
    Enum.reduce(changes, state, fn {key, delta}, acc_state ->
      current_value = Map.get(acc_state, key, 0.5)
      new_value = current_value + delta
      Map.put(acc_state, key, new_value)
    end)
  end

  defp get_response_type_changes(response_type) do
    case response_type do
      :softening -> %{cooperation_level: 0.05, stress_level: -0.1}
      :defensive -> %{stress_level: 0.1, trust_level: -0.05}
      :emotional_breakthrough -> %{trust_level: 0.15, emotional_state: "vulnerable"}
      :escalation -> %{stress_level: 0.2, cooperation_level: -0.15, trust_level: -0.1}
      :opening_up -> %{cooperation_level: 0.1, trust_level: 0.05, emotional_state: "hopeful"}
      :desperation -> %{stress_level: 0.15, fatigue_level: 0.1}
      _ -> %{}
    end
  end

  defp apply_natural_evolution(state) do
    # Simulate natural changes over time
    changes = %{}

    # Fatigue increases over time
    changes = Map.put(changes, :fatigue_level, 0.01)

    # High stress naturally decreases slightly (regression to mean)
    changes =
      if state.stress_level > 0.8 do
        Map.put(changes, :stress_level, -0.02)
      else
        changes
      end

    # Trust builds slowly if cooperation is high
    changes =
      if state.cooperation_level > 0.6 do
        Map.put(changes, :trust_level, 0.01)
      else
        changes
      end

    apply_state_deltas(state, changes)
  end

  defp normalize_state_values(state) do
    numeric_keys = [:stress_level, :cooperation_level, :trust_level, :fatigue_level]

    Enum.reduce(numeric_keys, state, fn key, acc_state ->
      case Map.get(acc_state, key) do
        value when is_number(value) ->
          normalized_value = max(0.0, min(1.0, value))
          Map.put(acc_state, key, normalized_value)

        _ ->
          acc_state
      end
    end)
  end

  defp determine_emotional_tone(character_state, response_type) do
    base_tone =
      case response_type do
        :softening -> "gentle_resigned"
        :defensive -> "defensive_angry"
        :emotional_breakthrough -> "vulnerable_emotional"
        :escalation -> "angry_threatening"
        :opening_up -> "sad_hopeful"
        :desperation -> "frantic_desperate"
        _ -> "neutral_guarded"
      end

    # Modify based on current state
    case character_state do
      %{stress_level: stress, fatigue_level: fatigue} when stress > 0.8 and fatigue > 0.7 ->
        "exhausted_" <> base_tone

      %{trust_level: trust} when trust > 0.6 ->
        "trusting_" <> base_tone

      %{cooperation_level: coop} when coop > 0.7 ->
        "cooperative_" <> base_tone

      _ ->
        base_tone
    end
  end

  defp calculate_state_delta(old_state, new_state) do
    numeric_keys = [:stress_level, :cooperation_level, :trust_level, :fatigue_level]

    Enum.reduce(numeric_keys, %{}, fn key, acc ->
      old_val = Map.get(old_state, key, 0.5)
      new_val = Map.get(new_state, key, 0.5)
      delta = new_val - old_val

      # Only record significant changes
      if abs(delta) > 0.01 do
        Map.put(acc, key, delta)
      else
        acc
      end
    end)
  end

  defp generate_coaching_insight(user_analysis, character_response, character_state) do
    cond do
      character_state.trust_level > user_analysis.language_markers.empathy ->
        "Good rapport building! The character is becoming more trusting."

      character_state.stress_level > 0.8 and user_analysis.stress_level > 0.6 ->
        "Both you and the character are highly stressed. Focus on de-escalation techniques."

      character_state.cooperation_level > 0.6 and
          user_analysis.language_markers.assertiveness < 0.4 ->
        "The character is cooperative. You can be more direct about your objectives."

      String.contains?(String.downcase(character_response), ["angry", "frustrated", "mad"]) ->
        "The character is showing anger. Consider adjusting your approach to be more empathetic."

      true ->
        # No specific coaching needed
        nil
    end
  end

  # Helper functions for trigger detection

  defp contains_family_references?(text) do
    family_terms = [
      "child",
      "children",
      "kid",
      "kids",
      "daughter",
      "son",
      "family",
      "wife",
      "husband",
      "father",
      "mother"
    ]

    text_lower = String.downcase(text)

    Enum.any?(family_terms, &String.contains?(text_lower, &1))
  end

  defp contains_threats?(text) do
    threat_terms = [
      "hurt",
      "kill",
      "harm",
      "destroy",
      "violence",
      "weapon",
      "gun",
      "knife",
      "bomb",
      "die"
    ]

    text_lower = String.downcase(text)

    Enum.any?(threat_terms, &String.contains?(text_lower, &1))
  end

  defp shows_understanding?(text) do
    understanding_phrases = [
      "i understand",
      "i see",
      "i get it",
      "that makes sense",
      "i can see why",
      "that must be",
      "i imagine",
      "i realize",
      "you're right",
      "that's difficult"
    ]

    text_lower = String.downcase(text)

    Enum.any?(understanding_phrases, &String.contains?(text_lower, &1))
  end

  defp contains_time_pressure?(text) do
    time_phrases = [
      "time",
      "hurry",
      "quickly",
      "now",
      "immediately",
      "urgent",
      "deadline",
      "running out",
      "can't wait",
      "need this done"
    ]

    text_lower = String.downcase(text)

    Enum.any?(time_phrases, &String.contains?(text_lower, &1))
  end

  # Mock audio generation for development

  defp generate_mock_audio(text, voice_settings, emotional_tone) do
    # Generate mock audio data that would represent TTS output
    # In production, this would be actual audio binary data

    audio_metadata = %{
      text: text,
      voice_id: voice_settings.voice_id,
      emotional_tone: emotional_tone,
      duration_estimate: estimate_speech_duration(text, voice_settings.speech_rate),
      audio_format: "wav",
      sample_rate: 22_050,
      channels: 1,
      bit_depth: 16
    }

    # Return structured data representing audio
    %{
      # Mock binary data
      audio_data: :crypto.strong_rand_bytes(1024),
      metadata: audio_metadata,
      url: generate_mock_audio_url(voice_settings.voice_id, emotional_tone)
    }
  end

  defp estimate_speech_duration(text, speech_rate) do
    # Rough estimation: ~150 words per minute for normal speech
    word_count = text |> String.split() |> length()
    # seconds
    base_duration = word_count / 150.0 * 60.0

    # Adjust for speech rate
    adjusted_duration = base_duration / speech_rate

    # Return in milliseconds
    round(adjusted_duration * 1000)
  end

  defp generate_mock_audio_url(voice_id, emotional_tone) do
    "/audio/character_voices/#{voice_id}/#{emotional_tone}_#{:rand.uniform(1000)}.mp3"
  end
end
