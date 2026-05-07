defmodule CrisisTraining.VoiceNegotiation do
  @moduledoc """
  Voice-based negotiation training with real-time analysis and AI-powered character interactions.

  Features:
  - Text-to-speech for AI scenario characters
  - Speech-to-text for trainee responses
  - Real-time conversation analysis and coaching
  - Voice stress analysis and communication effectiveness scoring
  - Integration with Academy progress tracking

  ## Architecture

  The voice negotiation system consists of several cooperating components:

  1. **Speech Processing Pipeline** - Handles audio input/output and analysis
  2. **Character AI System** - Generates contextual responses using LLM
  3. **Coaching Engine** - Provides real-time feedback and improvement suggestions
  4. **Performance Analytics** - Tracks communication effectiveness metrics

  ## Usage

      {:ok, engine} = VoiceNegotiation.start_link("user123")

      # Start a negotiation scenario
      {:ok, session} = VoiceNegotiation.start_session(engine, "hostage_negotiation_basic")

      # Process user speech input
      {:ok, analysis} = VoiceNegotiation.process_speech(engine, audio_data)

      # Get AI character response
      {:ok, response} = VoiceNegotiation.get_character_response(engine)
  """
  use GenServer

  require Logger

  alias CrisisTraining.{SpeechProcessor, CharacterVoice, CoachingSystem}

  @type negotiation_state :: %{
          user_id: String.t(),
          session_id: String.t(),
          scenario_config: map(),
          character_state: character_state(),
          conversation_history: [conversation_turn()],
          performance_metrics: performance_metrics(),
          coaching_active: boolean(),
          session_start_time: DateTime.t()
        }

  @type character_state :: %{
          name: String.t(),
          personality: map(),
          emotional_state: String.t(),
          stress_level: float(),
          cooperation_level: float(),
          trust_level: float(),
          response_patterns: [map()]
        }

  @type conversation_turn :: %{
          id: String.t(),
          speaker: :user | :character,
          timestamp: DateTime.t(),
          audio_data: binary() | nil,
          transcript: String.t(),
          analysis: map(),
          response_time: integer() | nil
        }

  @type performance_metrics :: %{
          communication_effectiveness: float(),
          empathy_score: float(),
          assertiveness_level: float(),
          stress_management: float(),
          de_escalation_success: float(),
          trust_building: float(),
          information_extraction: float()
        }

  # Client API

  def start_link(user_id) do
    GenServer.start_link(__MODULE__, user_id, name: via_tuple(user_id))
  end

  @doc "Start a voice negotiation session with specified scenario"
  def start_session(user_id, scenario_id, opts \\ []) do
    GenServer.call(via_tuple(user_id), {:start_session, scenario_id, opts}, 5_000)
  end

  @doc "Process user speech input and return analysis"
  def process_speech(user_id, audio_data, context \\ %{}) do
    GenServer.call(via_tuple(user_id), {:process_speech, audio_data, context}, 5_000)
  end

  @doc "Get AI character response to user input"
  def get_character_response(user_id, opts \\ []) do
    GenServer.call(via_tuple(user_id), {:get_character_response, opts}, 5_000)
  end

  @doc "Update character emotional state based on interaction"
  def update_character_state(user_id, state_changes) do
    GenServer.cast(via_tuple(user_id), {:update_character_state, state_changes})
  end

  @doc "Get current negotiation session state"
  def get_session_state(user_id) do
    GenServer.call(via_tuple(user_id), :get_session_state, 5_000)
  end

  @doc "Get real-time coaching recommendations"
  def get_coaching(user_id) do
    GenServer.call(via_tuple(user_id), :get_coaching, 5_000)
  end

  @doc "Complete the negotiation session and generate assessment"
  def complete_session(user_id) do
    GenServer.call(via_tuple(user_id), :complete_session, 5_000)
  end

  @doc "Record negotiation event for analytics"
  def record_event(user_id, event_type, event_data) do
    GenServer.cast(via_tuple(user_id), {:record_event, event_type, event_data})
  end

  # Server Callbacks

  @impl true
  def init(user_id) do
    state = %{
      user_id: user_id,
      session_id: nil,
      scenario_config: %{},
      character_state: %{},
      conversation_history: [],
      performance_metrics: initialize_performance_metrics(),
      coaching_active: true,
      session_start_time: DateTime.utc_now(),
      events: []
    }

    # Subscribe to voice negotiation events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "voice_negotiation:#{user_id}")

    Logger.info("Voice negotiation engine started for user: #{user_id}")

    {:ok, state}
  end

  @impl true
  def handle_call({:start_session, scenario_id, opts}, _from, state) do
    case load_scenario_config(scenario_id) do
      {:ok, scenario_config} ->
        session_id = generate_session_id()
        character_state = initialize_character(scenario_config.character_config)

        new_state = %{
          state
          | session_id: session_id,
            scenario_config: scenario_config,
            character_state: character_state,
            conversation_history: [],
            session_start_time: DateTime.utc_now(),
            coaching_active: Keyword.get(opts, :coaching, true)
        }

        # Broadcast session start
        broadcast_event(state.user_id, "session_started", %{
          session_id: session_id,
          scenario_id: scenario_id,
          character: character_state.name
        })

        # Generate initial character message
        initial_message = generate_initial_character_message(character_state, scenario_config)

        {:reply, {:ok, %{session_id: session_id, initial_message: initial_message}}, new_state}

      {:error, reason} ->
        Logger.error("Failed to start negotiation session: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:process_speech, audio_data, context}, _from, state) do
    start_time = DateTime.utc_now()

    case SpeechProcessor.analyze_speech(audio_data, context) do
      {:ok, analysis} ->
        # Create conversation turn
        turn_id = generate_turn_id()

        conversation_turn = %{
          id: turn_id,
          speaker: :user,
          timestamp: start_time,
          audio_data: audio_data,
          transcript: analysis.transcript,
          analysis: analysis,
          # User input doesn't have response time
          response_time: nil
        }

        # Update performance metrics based on speech analysis
        updated_metrics =
          update_performance_metrics(
            state.performance_metrics,
            analysis,
            state.character_state
          )

        # Update character state based on user input
        updated_character =
          update_character_from_input(
            state.character_state,
            analysis
          )

        new_state = %{
          state
          | conversation_history: [conversation_turn | state.conversation_history],
            performance_metrics: updated_metrics,
            character_state: updated_character
        }

        # Generate coaching if enabled
        coaching =
          if state.coaching_active do
            CoachingSystem.generate_real_time_feedback(analysis, %{
              character_state: updated_character,
              conversation_context: state.conversation_history
            })
          else
            nil
          end

        # Broadcast speech processed event
        broadcast_event(state.user_id, "speech_processed", %{
          turn_id: turn_id,
          analysis: analysis,
          coaching: coaching,
          performance_update: updated_metrics
        })

        response = %{
          turn_id: turn_id,
          analysis: analysis,
          coaching: coaching,
          character_response_ready: true
        }

        {:reply, {:ok, response}, new_state}

      {:error, reason} ->
        Logger.error("Speech processing failed: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_character_response, opts}, _from, state) do
    case generate_character_response(state) do
      {:ok, character_response} ->
        response_time = calculate_character_response_time(opts)

        # Create character conversation turn
        turn_id = generate_turn_id()

        conversation_turn = %{
          id: turn_id,
          speaker: :character,
          timestamp: DateTime.utc_now(),
          audio_data: character_response.audio,
          transcript: character_response.text,
          analysis: character_response.character_analysis,
          response_time: response_time
        }

        # Update character state from response
        updated_character = character_response.character_state_update || state.character_state

        new_state = %{
          state
          | conversation_history: [conversation_turn | state.conversation_history],
            character_state: updated_character
        }

        # Broadcast character response
        broadcast_event(state.user_id, "character_response", %{
          turn_id: turn_id,
          response: character_response,
          character_state: updated_character
        })

        {:reply, {:ok, character_response}, new_state}

      {:error, reason} ->
        Logger.error("Character response generation failed: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_session_state, _from, state) do
    session_state = %{
      session_id: state.session_id,
      scenario_id: state.scenario_config[:id],
      character_state: state.character_state,
      conversation_turns: length(state.conversation_history),
      performance_metrics: state.performance_metrics,
      session_duration: DateTime.diff(DateTime.utc_now(), state.session_start_time, :second),
      coaching_active: state.coaching_active
    }

    {:reply, session_state, state}
  end

  @impl true
  def handle_call(:get_coaching, _from, state) do
    coaching_recommendations =
      CoachingSystem.generate_recommendations(
        state.performance_metrics,
        state.conversation_history
      )

    {:reply, {:ok, coaching_recommendations}, state}
  end

  @impl true
  def handle_call(:complete_session, _from, state) do
    final_assessment = generate_final_assessment(state)

    # Record completion in Academy system
    record_academy_evidence(state.user_id, final_assessment)

    # Broadcast completion
    broadcast_event(state.user_id, "session_completed", %{
      assessment: final_assessment,
      session_duration: DateTime.diff(DateTime.utc_now(), state.session_start_time, :second)
    })

    {:reply, {:ok, final_assessment}, state}
  end

  @impl true
  def handle_cast({:update_character_state, state_changes}, state) do
    updated_character = Map.merge(state.character_state, state_changes)

    new_state = %{state | character_state: updated_character}

    # Broadcast character state update
    broadcast_event(state.user_id, "character_state_updated", %{
      character_state: updated_character,
      changes: state_changes
    })

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_event, event_type, event_data}, state) do
    event = %{
      type: event_type,
      data: event_data,
      timestamp: DateTime.utc_now()
    }

    updated_state = %{state | events: [event | state.events]}

    # Emit telemetry
    :telemetry.execute(
      [:crisis_training, :voice_negotiation, :event],
      %{count: 1},
      %{
        user_id: state.user_id,
        session_id: state.session_id,
        event_type: event_type
      }
    )

    {:noreply, updated_state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info(
      "Voice negotiation engine terminating for user #{state.user_id}: #{inspect(reason)}"
    )

    # Record session termination
    if state.session_id do
      record_event(state.user_id, "session_terminated", %{
        reason: reason,
        session_duration: DateTime.diff(DateTime.utc_now(), state.session_start_time, :second)
      })
    end

    :ok
  end

  # Private Functions

  defp via_tuple(user_id), do: {:via, Registry, {CrisisTraining.VoiceRegistry, user_id}}

  defp load_scenario_config("hostage_negotiation_basic") do
    {:ok,
     %{
       id: "hostage_negotiation_basic",
       title: "Basic Hostage Negotiation",
       description: "Practice fundamental negotiation skills with a cooperative suspect",
       difficulty: :intermediate,
       # 15 minutes
       estimated_duration: 900,
       character_config: %{
         name: "Marcus Williams",
         personality: %{
           base_stress_level: 0.7,
           cooperation_potential: 0.6,
           emotional_volatility: 0.5,
           intelligence_level: 0.7,
           background: "Divorced father, financial troubles, desperate but not violent"
         },
         voice_settings: %{
           voice_id: "male_stressed_1",
           base_pitch: 0.9,
           speech_rate: 1.1,
           emotional_variance: 0.3
         },
         initial_state: %{
           stress_level: 0.8,
           cooperation_level: 0.3,
           trust_level: 0.1,
           emotional_state: "anxious_defensive"
         },
         response_patterns: [
           %{trigger: "empathy", response_type: "softening", probability: 0.7},
           %{trigger: "authority", response_type: "resistance", probability: 0.8},
           %{trigger: "family_mention", response_type: "emotional", probability: 0.9},
           %{trigger: "threat", response_type: "escalation", probability: 0.9}
         ]
       },
       success_criteria: %{
         peaceful_resolution: 0.8,
         trust_building: 0.6,
         information_gathered: 0.7,
         stress_de_escalation: 0.5
       }
     }}
  end

  defp load_scenario_config(scenario_id) do
    Logger.error("Scenario not found: #{scenario_id}")
    {:error, :scenario_not_found}
  end

  defp initialize_performance_metrics() do
    %{
      communication_effectiveness: 0.5,
      empathy_score: 0.5,
      assertiveness_level: 0.5,
      stress_management: 0.5,
      de_escalation_success: 0.5,
      trust_building: 0.5,
      information_extraction: 0.5
    }
  end

  defp initialize_character(character_config) do
    Map.merge(character_config, character_config.initial_state)
  end

  defp generate_session_id() do
    "voice_session_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16())
  end

  defp generate_turn_id() do
    "turn_" <> (:crypto.strong_rand_bytes(6) |> Base.encode16())
  end

  defp generate_initial_character_message(character_state, scenario_config) do
    # This would integrate with LLM to generate contextual opening
    base_messages = %{
      "hostage_negotiation_basic" => [
        "I don't want to hurt anyone... I just need them to listen!",
        "Nobody understands what I'm going through!",
        "Just... just leave me alone to figure this out!"
      ]
    }

    scenario_id = scenario_config[:id] || "default"
    messages = base_messages[scenario_id] || ["Hello."]

    selected_message = Enum.random(messages)

    %{
      text: selected_message,
      audio_url: "/audio/character_voices/#{character_state.name}/initial.mp3",
      emotional_tone: character_state.emotional_state,
      stress_indicators: character_state.stress_level > 0.6
    }
  end

  defp update_performance_metrics(current_metrics, speech_analysis, character_state) do
    # Update communication effectiveness based on speech analysis
    new_effectiveness = calculate_communication_effectiveness(speech_analysis, character_state)

    # Update empathy score based on language markers
    new_empathy = (current_metrics.empathy_score + speech_analysis.language_markers.empathy) / 2

    # Update assertiveness
    new_assertiveness =
      (current_metrics.assertiveness_level + speech_analysis.language_markers.assertiveness) / 2

    # Update stress management based on user's stress level
    stress_management_delta = if speech_analysis.stress_level < 0.5, do: 0.1, else: -0.1

    new_stress_management =
      max(0.0, min(1.0, current_metrics.stress_management + stress_management_delta))

    %{
      current_metrics
      | communication_effectiveness: new_effectiveness,
        empathy_score: new_empathy,
        assertiveness_level: new_assertiveness,
        stress_management: new_stress_management
    }
  end

  defp calculate_communication_effectiveness(speech_analysis, character_state) do
    # Base effectiveness from speech clarity and professionalism
    base_score =
      (speech_analysis.language_markers.clarity + speech_analysis.language_markers.professionalism) /
        2

    # Adjust based on character's current state
    character_adjustment =
      cond do
        # Good rapport bonus
        character_state.cooperation_level > 0.7 -> 0.1
        # High stress penalty
        character_state.stress_level > 0.8 -> -0.1
        true -> 0.0
      end

    max(0.0, min(1.0, base_score + character_adjustment))
  end

  defp update_character_from_input(character_state, speech_analysis) do
    # Adjust character state based on user's communication style
    stress_delta =
      cond do
        # Empathy reduces stress
        speech_analysis.language_markers.empathy > 0.7 -> -0.1
        # High assertiveness increases stress
        speech_analysis.language_markers.assertiveness > 0.8 -> 0.15
        # User stress is contagious
        speech_analysis.stress_level > 0.7 -> 0.1
        true -> 0.0
      end

    cooperation_delta =
      cond do
        # Empathy builds cooperation
        speech_analysis.language_markers.empathy > 0.6 -> 0.1
        # Professionalism helps
        speech_analysis.language_markers.professionalism > 0.8 -> 0.05
        # Excessive assertiveness hurts
        speech_analysis.language_markers.assertiveness > 0.9 -> -0.15
        true -> 0.0
      end

    trust_delta =
      cond do
        speech_analysis.language_markers.empathy > 0.7 and
            speech_analysis.language_markers.professionalism > 0.6 ->
          0.1

        # Stressed negotiator loses trust
        speech_analysis.stress_level > 0.8 ->
          -0.05

        true ->
          0.0
      end

    %{
      character_state
      | stress_level: max(0.0, min(1.0, character_state.stress_level + stress_delta)),
        cooperation_level:
          max(0.0, min(1.0, character_state.cooperation_level + cooperation_delta)),
        trust_level: max(0.0, min(1.0, character_state.trust_level + trust_delta))
    }
  end

  defp generate_character_response(state) do
    # This would integrate with CharacterVoice module and LLM
    # For now, return a structured response
    latest_user_turn = Enum.find(state.conversation_history, &(&1.speaker == :user))

    if latest_user_turn do
      character_response =
        CharacterVoice.generate_character_response(
          state.character_state,
          latest_user_turn.analysis,
          %{
            conversation_history: state.conversation_history,
            scenario_context: state.scenario_config
          }
        )

      case character_response do
        {:ok, response} -> {:ok, response}
        {:error, reason} -> {:error, reason}
      end
    else
      {:error, :no_user_input}
    end
  end

  defp calculate_character_response_time(opts) do
    # 2 seconds default
    base_time = Keyword.get(opts, :base_response_time, 2000)
    # Up to 1 second variation
    variation = :rand.uniform(1000)
    base_time + variation
  end

  defp generate_final_assessment(state) do
    overall_score = calculate_overall_score(state.performance_metrics)

    %{
      session_id: state.session_id,
      user_id: state.user_id,
      scenario_id: state.scenario_config[:id],
      performance_metrics: state.performance_metrics,
      character_final_state: state.character_state,
      conversation_summary: summarize_conversation(state.conversation_history),
      total_turns: length(state.conversation_history),
      session_duration: DateTime.diff(DateTime.utc_now(), state.session_start_time, :second),
      overall_score: overall_score,
      coaching_recommendations:
        CoachingSystem.generate_recommendations(
          state.performance_metrics,
          state.conversation_history
        ),
      success_criteria_met: evaluate_success_criteria(state),
      key_moments: identify_key_moments(state.conversation_history)
    }
  end

  defp calculate_overall_score(metrics) do
    weights = %{
      communication_effectiveness: 0.25,
      empathy_score: 0.20,
      de_escalation_success: 0.20,
      trust_building: 0.15,
      stress_management: 0.10,
      information_extraction: 0.10
    }

    Enum.reduce(weights, 0.0, fn {metric, weight}, acc ->
      acc + Map.get(metrics, metric, 0.5) * weight
    end)
  end

  defp summarize_conversation(conversation_history) do
    user_turns = Enum.filter(conversation_history, &(&1.speaker == :user))
    character_turns = Enum.filter(conversation_history, &(&1.speaker == :character))

    %{
      total_turns: length(conversation_history),
      user_turns: length(user_turns),
      character_turns: length(character_turns),
      average_user_response_length: calculate_average_transcript_length(user_turns),
      key_topics_discussed: extract_key_topics(conversation_history),
      emotional_progression: track_emotional_progression(conversation_history)
    }
  end

  defp evaluate_success_criteria(state) do
    criteria = state.scenario_config[:success_criteria] || %{}

    Enum.map(criteria, fn {criterion, threshold} ->
      actual_value = Map.get(state.performance_metrics, criterion, 0.0)
      {criterion, actual_value >= threshold, actual_value}
    end)
    |> Enum.into(%{})
  end

  defp identify_key_moments(conversation_history) do
    # Identify significant moments in the conversation
    # This would analyze for breakthrough moments, escalations, de-escalations, etc.
    conversation_history
    |> Enum.with_index()
    |> Enum.filter(fn {turn, _index} ->
      case turn.analysis do
        %{stress_level: stress} when stress > 0.8 -> true
        %{language_markers: %{empathy: empathy}} when empathy > 0.8 -> true
        _ -> false
      end
    end)
    |> Enum.map(fn {turn, index} ->
      %{
        turn_index: index,
        moment_type: classify_moment_type(turn),
        significance: calculate_moment_significance(turn),
        description: generate_moment_description(turn)
      }
    end)
  end

  defp classify_moment_type(turn) do
    cond do
      turn.analysis[:stress_level] && turn.analysis.stress_level > 0.8 ->
        :high_stress

      turn.analysis[:language_markers][:empathy] && turn.analysis.language_markers.empathy > 0.8 ->
        :empathy_breakthrough

      turn.analysis[:language_markers][:assertiveness] &&
          turn.analysis.language_markers.assertiveness > 0.9 ->
        :assertiveness_peak

      true ->
        :neutral
    end
  end

  defp calculate_moment_significance(turn) do
    # Simple significance calculation based on extreme values
    stress_significance =
      if turn.analysis[:stress_level], do: turn.analysis.stress_level, else: 0.0

    empathy_significance =
      if turn.analysis[:language_markers][:empathy],
        do: turn.analysis.language_markers.empathy,
        else: 0.0

    max(stress_significance, empathy_significance)
  end

  defp generate_moment_description(turn) do
    case classify_moment_type(turn) do
      :high_stress -> "High stress moment - elevated tension detected"
      :empathy_breakthrough -> "Empathy breakthrough - strong emotional connection made"
      :assertiveness_peak -> "Assertiveness peak - strong leadership displayed"
      :neutral -> "Notable conversation moment"
    end
  end

  defp calculate_average_transcript_length(turns) do
    if turns != [] do
      total_length =
        Enum.reduce(turns, 0, fn turn, acc -> acc + String.length(turn.transcript) end)

      total_length / length(turns)
    else
      0.0
    end
  end

  defp extract_key_topics(conversation_history) do
    # Simple keyword extraction - in production this would use NLP
    all_text =
      conversation_history
      |> Enum.map(& &1.transcript)
      |> Enum.join(" ")
      |> String.downcase()

    # Look for common negotiation topics
    topics = %{
      "family" => ["family", "child", "children", "wife", "husband", "daughter", "son"],
      "financial" => ["money", "debt", "job", "work", "bills", "financial"],
      "emotional" => ["feel", "hurt", "angry", "scared", "frustrated", "upset"],
      "cooperation" => ["help", "together", "understand", "listen", "talk"]
    }

    Enum.map(topics, fn {topic, keywords} ->
      mentions = Enum.count(keywords, fn keyword -> String.contains?(all_text, keyword) end)
      {topic, mentions}
    end)
    |> Enum.filter(fn {_topic, count} -> count > 0 end)
    |> Enum.into(%{})
  end

  defp track_emotional_progression(conversation_history) do
    # Track how emotions evolved throughout the conversation
    conversation_history
    # Chronological order
    |> Enum.reverse()
    |> Enum.with_index()
    |> Enum.map(fn {turn, index} ->
      %{
        turn_index: index,
        timestamp: turn.timestamp,
        speaker: turn.speaker,
        emotional_indicators: extract_emotional_indicators(turn)
      }
    end)
  end

  defp extract_emotional_indicators(turn) do
    case turn.analysis do
      %{stress_level: stress, language_markers: markers} ->
        %{
          stress_level: stress,
          empathy_level: Map.get(markers, :empathy, 0.5),
          assertiveness_level: Map.get(markers, :assertiveness, 0.5),
          emotional_tone: markers[:emotional_tone] || "neutral"
        }

      _ ->
        %{
          stress_level: 0.5,
          empathy_level: 0.5,
          assertiveness_level: 0.5,
          emotional_tone: "neutral"
        }
    end
  end

  defp record_academy_evidence(user_id, assessment) do
    evidence = %{
      type: "voice_negotiation_completion",
      session_id: assessment.session_id,
      scenario_id: assessment.scenario_id,
      performance_metrics: assessment.performance_metrics,
      overall_score: assessment.overall_score,
      session_duration: assessment.session_duration,
      conversation_summary: assessment.conversation_summary,
      # Use overall score as confidence
      confidence: assessment.overall_score
    }

    # This would integrate with Academy evidence recording
    # PrismaticAcademy.record_evidence(session_id, evidence)
    Logger.info("Recording Academy evidence for user #{user_id}: #{inspect(evidence)}")
  end

  defp broadcast_event(user_id, event_type, event_data) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "voice_negotiation:#{user_id}",
      {event_type, event_data}
    )

    # Also broadcast to general crisis training channel
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "crisis_training:events",
      {user_id, event_type, event_data}
    )
  end
end
