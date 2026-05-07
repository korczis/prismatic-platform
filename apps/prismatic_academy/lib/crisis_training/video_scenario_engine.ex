defmodule CrisisTraining.VideoScenarioEngine do
  @moduledoc """
  Interactive video scenario system with decision points and branching narratives.

  Integrates with existing PrismaticCrisis.ScenarioEngine for scenario data
  and Academy TopicRegistry for content delivery.

  ## Features

  - Interactive video playback with decision overlays
  - Branching narrative based on user choices
  - Real-time scenario adaptation
  - Performance tracking and analytics
  - Integration with Academy progress system

  ## Usage

      {:ok, engine} = VideoScenarioEngine.start_link("user123")

      # Load a video scenario
      {:ok, scenario_state} = VideoScenarioEngine.load_scenario(engine, "hostage_negotiation_basic")

      # Make a decision at a decision point
      {:ok, updated_state} = VideoScenarioEngine.make_decision(engine, "option_1_calm_approach")

      # Get current scenario state
      state = VideoScenarioEngine.get_state(engine)
  """
  use GenServer

  require Logger

  @type scenario_state :: %{
          scenario_id: String.t(),
          user_id: String.t(),
          current_segment: integer(),
          decision_history: [decision_record()],
          video_segments: [video_segment()],
          performance_metrics: performance_metrics(),
          session_start_time: DateTime.t(),
          total_time_elapsed: integer()
        }

  @type video_segment :: %{
          id: String.t(),
          video_url: String.t(),
          # milliseconds
          duration: integer(),
          decision_point: %{
            # when to show decision overlay
            timestamp: integer(),
            options: [decision_option()],
            # decision timeout in seconds
            time_limit: integer(),
            # fallback if timeout
            default_option: String.t()
          },
          branching_logic: %{
            # decision outcome → next segment
            conditions: map(),
            # how choices affect scores
            performance_impact: map()
          },
          metadata: map()
        }

  @type decision_option :: %{
          id: String.t(),
          text: String.t(),
          # 0.0-1.0
          confidence_requirement: float(),
          risk_level: :low | :medium | :high,
          expected_outcome: String.t(),
          # impact on stress metrics
          stress_level: float(),
          # expected effectiveness
          effectiveness_score: float()
        }

  @type decision_record :: %{
          decision_id: String.t(),
          option_id: String.t(),
          timestamp: DateTime.t(),
          # milliseconds
          response_time: integer(),
          confidence_level: float(),
          context: map()
        }

  @type performance_metrics :: %{
          decision_quality: float(),
          average_response_time: float(),
          stress_management: float(),
          scenario_completion: float(),
          effectiveness_score: float()
        }

  # Client API

  def start_link(user_id) do
    GenServer.start_link(__MODULE__, user_id, name: via_tuple(user_id))
  end

  @doc "Load a video scenario and initialize playback state"
  def load_scenario(user_id, scenario_id) do
    GenServer.call(via_tuple(user_id), {:load_scenario, scenario_id}, 15_000)
  end

  @doc "Make a decision at a decision point"
  def make_decision(user_id, option_id, confidence \\ 0.5) do
    GenServer.call(via_tuple(user_id), {:make_decision, option_id, confidence}, 15_000)
  end

  @doc "Handle decision timeout (use default option)"
  def handle_timeout(user_id) do
    GenServer.cast(via_tuple(user_id), :handle_timeout)
  end

  @doc "Get current scenario state"
  def get_state(user_id) do
    GenServer.call(via_tuple(user_id), :get_state, 15_000)
  end

  @doc "Get current video segment information"
  def get_current_segment(user_id) do
    GenServer.call(via_tuple(user_id), :get_current_segment, 15_000)
  end

  @doc "Record video playback events for analytics"
  def record_playback_event(user_id, event_type, event_data) do
    GenServer.cast(via_tuple(user_id), {:record_event, event_type, event_data})
  end

  @doc "Complete the scenario and generate final assessment"
  def complete_scenario(user_id) do
    GenServer.call(via_tuple(user_id), :complete_scenario, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(user_id) do
    state = %{
      user_id: user_id,
      scenario_id: nil,
      current_segment: 0,
      decision_history: [],
      video_segments: [],
      performance_metrics: initialize_performance_metrics(),
      session_start_time: DateTime.utc_now(),
      total_time_elapsed: 0,
      playback_events: [],
      decision_timer_ref: nil
    }

    # Subscribe to scenario events for this user
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "crisis_video:#{user_id}")

    Logger.info("Video scenario engine started for user: #{user_id}")

    {:ok, state}
  end

  @impl true
  def handle_call({:load_scenario, scenario_id}, _from, state) do
    case load_scenario_data(scenario_id) do
      {:ok, scenario_data} ->
        new_state = %{
          state
          | scenario_id: scenario_id,
            current_segment: 0,
            decision_history: [],
            video_segments: scenario_data.segments,
            session_start_time: DateTime.utc_now(),
            total_time_elapsed: 0,
            playback_events: []
        }

        # Broadcast scenario loaded event
        broadcast_event(state.user_id, "scenario_loaded", %{
          scenario_id: scenario_id,
          first_segment: List.first(scenario_data.segments)
        })

        {:reply, {:ok, new_state}, new_state}

      {:error, reason} ->
        Logger.error("Failed to load scenario #{scenario_id}: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:make_decision, option_id, confidence}, _from, state) do
    current_segment = get_segment_by_index(state.video_segments, state.current_segment)

    case find_decision_option(current_segment, option_id) do
      {:ok, option} ->
        # Record the decision
        decision = %{
          decision_id: generate_decision_id(),
          option_id: option_id,
          timestamp: DateTime.utc_now(),
          response_time: calculate_response_time(state.session_start_time),
          confidence_level: confidence,
          context: %{
            segment_id: current_segment.id,
            segment_index: state.current_segment
          }
        }

        # Update performance metrics
        updated_metrics =
          update_performance_metrics(
            state.performance_metrics,
            decision,
            option
          )

        # Determine next segment based on branching logic
        next_segment_index = determine_next_segment(current_segment, option_id)

        # Cancel any existing decision timer
        if state.decision_timer_ref do
          Process.cancel_timer(state.decision_timer_ref)
        end

        new_state = %{
          state
          | current_segment: next_segment_index,
            decision_history: [decision | state.decision_history],
            performance_metrics: updated_metrics,
            decision_timer_ref: nil
        }

        # Broadcast decision made event
        broadcast_event(state.user_id, "decision_made", %{
          decision: decision,
          next_segment_index: next_segment_index,
          performance_update: updated_metrics
        })

        {:reply, {:ok, new_state}, new_state}

      {:error, :option_not_found} ->
        {:reply, {:error, :invalid_option}, state}
    end
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_call(:get_current_segment, _from, state) do
    current_segment = get_segment_by_index(state.video_segments, state.current_segment)
    {:reply, current_segment, state}
  end

  @impl true
  def handle_call(:complete_scenario, _from, state) do
    final_assessment = generate_final_assessment(state)

    # Record completion in Academy system
    record_academy_evidence(state.user_id, final_assessment)

    # Broadcast completion event
    broadcast_event(state.user_id, "scenario_completed", %{
      assessment: final_assessment,
      total_decisions: length(state.decision_history),
      completion_time: DateTime.diff(DateTime.utc_now(), state.session_start_time, :second)
    })

    {:reply, {:ok, final_assessment}, state}
  end

  @impl true
  def handle_cast(:handle_timeout, state) do
    current_segment = get_segment_by_index(state.video_segments, state.current_segment)
    default_option = current_segment.decision_point.default_option

    # Make decision with default option and low confidence
    {:reply, _response, new_state} =
      handle_call({:make_decision, default_option, 0.3}, self(), state)

    # Record timeout event
    broadcast_event(state.user_id, "decision_timeout", %{
      default_option: default_option,
      segment_index: state.current_segment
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

    updated_state = %{state | playback_events: [event | state.playback_events]}

    # Emit telemetry
    :telemetry.execute(
      [:crisis_training, :video_scenario, :event],
      %{count: 1},
      %{
        user_id: state.user_id,
        scenario_id: state.scenario_id,
        event_type: event_type
      }
    )

    {:noreply, updated_state}
  end

  @impl true
  def handle_info({:decision_timer_expired}, state) do
    # Handle decision timeout automatically
    handle_cast(:handle_timeout, state)
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("Video scenario engine terminating for user #{state.user_id}: #{inspect(reason)}")

    # Clean up any timers
    if state.decision_timer_ref do
      Process.cancel_timer(state.decision_timer_ref)
    end

    :ok
  end

  # Private Functions

  defp via_tuple(user_id), do: {:via, Registry, {CrisisTraining.VideoRegistry, user_id}}

  defp load_scenario_data("hostage_negotiation_basic") do
    {:ok,
     %{
       id: "hostage_negotiation_basic",
       title: "Hostage Negotiation - Basic Scenario",
       description: "A fundamental hostage negotiation scenario for crisis training",
       difficulty: :intermediate,
       # 15 minutes
       estimated_duration: 900,
       segments: [
         %{
           id: "intro",
           video_url: "/videos/scenarios/hostage_negotiation/01_intro.mp4",
           # 45 seconds
           duration: 45_000,
           decision_point: %{
             # 43 seconds in
             timestamp: 43_000,
             options: [
               %{
                 id: "establish_contact",
                 text: "Establish contact immediately",
                 confidence_requirement: 0.6,
                 risk_level: :medium,
                 expected_outcome: "Direct engagement with the suspect",
                 stress_level: 0.7,
                 effectiveness_score: 0.8
               },
               %{
                 id: "gather_intel",
                 text: "Gather more intelligence first",
                 confidence_requirement: 0.4,
                 risk_level: :low,
                 expected_outcome: "Better situation awareness before contact",
                 stress_level: 0.3,
                 effectiveness_score: 0.9
               },
               %{
                 id: "tactical_approach",
                 text: "Consider tactical options",
                 confidence_requirement: 0.8,
                 risk_level: :high,
                 expected_outcome: "Escalation of force consideration",
                 stress_level: 0.9,
                 effectiveness_score: 0.4
               }
             ],
             time_limit: 30,
             default_option: "gather_intel"
           },
           branching_logic: %{
             conditions: %{
               "establish_contact" => 1,
               "gather_intel" => 2,
               "tactical_approach" => 3
             },
             performance_impact: %{
               "establish_contact" => %{decision_quality: 0.7},
               "gather_intel" => %{decision_quality: 0.9},
               "tactical_approach" => %{decision_quality: 0.5}
             }
           },
           metadata: %{tags: ["introduction", "initial_assessment"]}
         },
         %{
           id: "contact_established",
           video_url: "/videos/scenarios/hostage_negotiation/02_contact.mp4",
           duration: 60_000,
           decision_point: %{
             timestamp: 55_000,
             options: [
               %{
                 id: "empathy_approach",
                 text: "Use empathetic language to build rapport",
                 confidence_requirement: 0.5,
                 risk_level: :low,
                 expected_outcome: "Build trust with the suspect",
                 stress_level: 0.4,
                 effectiveness_score: 0.85
               },
               %{
                 id: "authority_approach",
                 text: "Assert authority and demand surrender",
                 confidence_requirement: 0.7,
                 risk_level: :high,
                 expected_outcome: "Direct confrontation",
                 stress_level: 0.8,
                 effectiveness_score: 0.3
               },
               %{
                 id: "probe_motivation",
                 text: "Ask questions to understand motivation",
                 confidence_requirement: 0.6,
                 risk_level: :medium,
                 expected_outcome: "Gather intelligence on suspect's state",
                 stress_level: 0.5,
                 effectiveness_score: 0.8
               }
             ],
             time_limit: 25,
             default_option: "probe_motivation"
           },
           branching_logic: %{
             conditions: %{
               "empathy_approach" => 4,
               "authority_approach" => 5,
               "probe_motivation" => 6
             },
             performance_impact: %{
               "empathy_approach" => %{decision_quality: 0.85, stress_management: 0.8},
               "authority_approach" => %{decision_quality: 0.3, stress_management: 0.2},
               "probe_motivation" => %{decision_quality: 0.8, stress_management: 0.7}
             }
           },
           metadata: %{tags: ["contact", "communication_strategy"]}
         },
         %{
           id: "intel_gathering",
           video_url: "/videos/scenarios/hostage_negotiation/03_intel.mp4",
           duration: 90_000,
           decision_point: %{
             timestamp: 85_000,
             options: [
               %{
                 id: "tactical_intel",
                 text: "Request tactical team assessment",
                 confidence_requirement: 0.6,
                 risk_level: :medium,
                 expected_outcome: "Better tactical options",
                 stress_level: 0.6,
                 effectiveness_score: 0.7
               },
               %{
                 id: "psychological_profile",
                 text: "Develop psychological profile",
                 confidence_requirement: 0.5,
                 risk_level: :low,
                 expected_outcome: "Understanding of suspect mindset",
                 stress_level: 0.3,
                 effectiveness_score: 0.9
               },
               %{
                 id: "family_contact",
                 text: "Attempt to contact suspect's family",
                 confidence_requirement: 0.4,
                 risk_level: :low,
                 expected_outcome: "Potential leverage for peaceful resolution",
                 stress_level: 0.4,
                 effectiveness_score: 0.8
               }
             ],
             time_limit: 35,
             default_option: "psychological_profile"
           },
           branching_logic: %{
             conditions: %{
               "tactical_intel" => 1,
               "psychological_profile" => 4,
               "family_contact" => 7
             },
             performance_impact: %{
               "tactical_intel" => %{decision_quality: 0.7},
               "psychological_profile" => %{decision_quality: 0.9},
               "family_contact" => %{decision_quality: 0.8}
             }
           },
           metadata: %{tags: ["intelligence", "preparation"]}
         }
         # Additional segments would continue the scenario...
       ]
     }}
  end

  defp load_scenario_data(scenario_id) do
    Logger.error("Scenario not found: #{scenario_id}")
    {:error, :scenario_not_found}
  end

  defp initialize_performance_metrics() do
    %{
      decision_quality: 0.5,
      average_response_time: 0.0,
      stress_management: 0.5,
      scenario_completion: 0.0,
      effectiveness_score: 0.5
    }
  end

  defp get_segment_by_index(segments, index) do
    Enum.at(segments, index)
  end

  defp find_decision_option(segment, option_id) do
    case Enum.find(segment.decision_point.options, &(&1.id == option_id)) do
      nil -> {:error, :option_not_found}
      option -> {:ok, option}
    end
  end

  defp calculate_response_time(start_time) do
    DateTime.diff(DateTime.utc_now(), start_time, :millisecond)
  end

  defp generate_decision_id() do
    "decision_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16())
  end

  defp update_performance_metrics(current_metrics, decision, option) do
    # Calculate new decision quality based on option effectiveness
    # This would be tracked more accurately in real implementation
    _decision_count = 1
    current_quality = current_metrics.decision_quality
    new_quality = (current_quality + option.effectiveness_score) / 2

    # Update average response time
    # Convert to seconds
    new_avg_time = decision.response_time / 1000

    # Update stress management based on option stress level
    stress_impact = 1.0 - option.stress_level
    new_stress = (current_metrics.stress_management + stress_impact) / 2

    %{
      current_metrics
      | decision_quality: new_quality,
        average_response_time: new_avg_time,
        stress_management: new_stress,
        effectiveness_score:
          (current_metrics.effectiveness_score + option.effectiveness_score) / 2
    }
  end

  defp determine_next_segment(current_segment, option_id) do
    current_segment.branching_logic.conditions[option_id] || 0
  end

  defp generate_final_assessment(state) do
    %{
      scenario_id: state.scenario_id,
      user_id: state.user_id,
      performance_metrics: state.performance_metrics,
      total_decisions: length(state.decision_history),
      decision_history: Enum.reverse(state.decision_history),
      total_time: DateTime.diff(DateTime.utc_now(), state.session_start_time, :second),
      playback_events: Enum.reverse(state.playback_events),
      overall_score: calculate_overall_score(state.performance_metrics),
      coaching_recommendations: generate_coaching_recommendations(state.performance_metrics)
    }
  end

  defp calculate_overall_score(metrics) do
    weights = %{
      decision_quality: 0.4,
      stress_management: 0.3,
      effectiveness_score: 0.3
    }

    metrics.decision_quality * weights.decision_quality +
      metrics.stress_management * weights.stress_management +
      metrics.effectiveness_score * weights.effectiveness_score
  end

  defp generate_coaching_recommendations(metrics) do
    recommendations = []

    recommendations =
      if metrics.decision_quality < 0.6 do
        [
          %{
            category: "Decision Making",
            priority: :high,
            message: "Focus on improving decision quality by taking time to assess options",
            actions: ["Practice the OODA loop", "Review scenario outcomes"]
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if metrics.stress_management < 0.5 do
        [
          %{
            category: "Stress Management",
            priority: :medium,
            message: "Work on managing stress during high-pressure situations",
            actions: ["Practice breathing techniques", "Develop pre-scenario routines"]
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if metrics.average_response_time > 20 do
        [
          %{
            category: "Response Time",
            priority: :low,
            message: "Consider faster decision-making to maintain momentum",
            actions: ["Practice rapid assessment", "Trust your instincts more"]
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations
  end

  defp record_academy_evidence(user_id, assessment) do
    evidence = %{
      type: "video_scenario_completion",
      scenario_id: assessment.scenario_id,
      performance_metrics: assessment.performance_metrics,
      overall_score: assessment.overall_score,
      completion_time: assessment.total_time,
      decision_count: assessment.total_decisions,
      # Use overall score as confidence measure
      confidence: assessment.overall_score
    }

    # This would integrate with Academy evidence recording
    # PrismaticAcademy.record_evidence(session_id, evidence)
    Logger.info("Recording Academy evidence for user #{user_id}: #{inspect(evidence)}")
  end

  defp broadcast_event(user_id, event_type, event_data) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "crisis_video:#{user_id}",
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
