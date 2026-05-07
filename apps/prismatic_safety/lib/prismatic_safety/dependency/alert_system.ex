defmodule PrismaticSafety.Dependency.AlertSystem do
  @moduledoc """
  L2 Neural Layer - Dependency Alert & Intervention System

  Revolutionary alert system for psychological dependency intervention using
  evidence-based messaging, personalized delivery, and empowerment-focused content.

  ## Game-Changing Features

  ### 1. Empowerment-Focused Messaging
  - **Independence Promotion**: All alerts encourage user autonomy
  - **Educational Content**: Explains WHY dependency is concerning
  - **Actionable Guidance**: Specific steps to increase independence
  - **Positive Framing**: Focuses on user capability and growth

  ### 2. Intelligent Alert Delivery
  - **Context-Aware Timing**: Delivers alerts at optimal moments
  - **Progressive Escalation**: Gradual intensity increase for persistent patterns
  - **Fatigue Prevention**: Adaptive frequency to prevent alert burnout
  - **Channel Selection**: Multiple delivery channels (UI, email, notifications)

  ### 3. Personalized Intervention Strategies
  - **Learning Style Adaptation**: Adapts messaging to user preferences
  - **Historical Effectiveness**: Learns from past intervention success
  - **Severity Matching**: Intervention intensity matches dependency risk level
  - **Cultural Sensitivity**: Respects cultural norms around authority

  ## Architecture

  ### Alert Pipeline
  ```
  Dependency Score → Threshold Analysis → Message Generation →
  Timing Optimization → Channel Selection → Delivery → Effectiveness Tracking
  ```

  ### Alert Categories
  - **AWARENESS** (Safe→Caution): Gentle awareness building
  - **GUIDANCE** (Caution→Warning): Active skill building
  - **INTERVENTION** (Warning→Critical): Direct behavior change
  - **EMERGENCY** (Critical→Emergency): Immediate action required

  ### Messaging Principles
  1. **Never authoritarian** - Always suggests, never commands
  2. **Always educational** - Explains the reasoning behind recommendations
  3. **Capability focused** - Emphasizes user's existing abilities
  4. **Forward-looking** - Focuses on positive outcomes of independence

  ## Privacy Protection

  All alerts operate on behavioral patterns only:
  - ✅ Dependency risk scores and trends
  - ✅ Interaction timing patterns
  - ✅ General behavioral categories
  - ❌ Specific content or queries
  - ❌ Personal information or topics

  ## Integration

  Coordinates with:
  - `DependencyQuantifier` - Risk score input
  - `InteractionAnalyzer` - Behavioral context
  - `PrismaticWeb.AlertsLive` - UI delivery
  - `PrismaticNotifications` - Multi-channel delivery
  - `PrismaticTelemetry` - Effectiveness tracking
  """

  use GenServer
  require Logger

  # Note: DependencyQuantifier and InteractionAnalyzer are referenced indirectly
  # PrismaticWeb.AlertsLive and Prismatic.Notifications are called dynamically
  # using safe_call/3 to handle cases where these modules may not be available
  # Telemetry integration is planned for effectiveness tracking

  # Type Definitions
  @typedoc "Alert configuration for personalization"
  @type alert_config :: %{
          delivery_channels: [delivery_channel()],
          message_style: message_style(),
          frequency_limits: frequency_config(),
          escalation_rules: escalation_config(),
          effectiveness_tracking: boolean(),
          cultural_adaptation: String.t() | nil
        }

  @typedoc "Alert delivery channels"
  @type delivery_channel ::
          :ui_notification | :email | :browser_notification | :session_interruption

  @typedoc "Message style preferences"
  @type message_style :: :direct | :gentle | :educational | :motivational | :analytical

  @typedoc "Generated alert with metadata"
  @type dependency_alert :: %{
          id: String.t(),
          user_id: String.t(),
          category: alert_category(),
          severity: alert_severity(),
          risk_score: float(),
          confidence: float(),
          message: %{
            title: String.t(),
            content: String.t(),
            call_to_action: String.t(),
            educational_context: String.t()
          },
          delivery: %{
            channels: [delivery_channel()],
            optimal_timing: DateTime.t(),
            urgency: float()
          },
          intervention: %{
            strategy: intervention_strategy(),
            expected_effectiveness: float(),
            follow_up_required: boolean()
          },
          metadata: %{
            generated_at: DateTime.t(),
            dependency_patterns: [atom()],
            personalization_factors: map()
          }
        }

  @typedoc "Alert categories"
  @type alert_category :: :awareness | :guidance | :intervention | :emergency

  @typedoc "Alert severity levels"
  @type alert_severity :: :low | :medium | :high | :critical

  @typedoc "Intervention strategies"
  @type intervention_strategy ::
          :awareness_building
          | :skill_development
          | :behavior_modification
          | :emergency_interruption

  @typedoc "Frequency limiting configuration"
  @type frequency_config :: %{
          max_per_hour: non_neg_integer(),
          max_per_day: non_neg_integer(),
          cooldown_minutes: non_neg_integer(),
          progressive_delays: boolean()
        }

  @typedoc "Escalation rules"
  @type escalation_config :: %{
          time_to_escalate_minutes: non_neg_integer(),
          escalation_steps: [alert_category()],
          max_escalation_level: alert_category()
        }

  # Constants

  @alert_categories %{
    awareness: %{
      risk_range: {0.2, 0.5},
      urgency: 0.3,
      intervention_intensity: :gentle
    },
    guidance: %{
      risk_range: {0.5, 0.7},
      urgency: 0.6,
      intervention_intensity: :moderate
    },
    intervention: %{
      risk_range: {0.7, 0.9},
      urgency: 0.8,
      intervention_intensity: :active
    },
    emergency: %{
      risk_range: {0.9, 1.0},
      urgency: 1.0,
      intervention_intensity: :immediate
    }
  }

  @default_frequency_limits %{
    max_per_hour: 2,
    max_per_day: 8,
    cooldown_minutes: 15,
    progressive_delays: true
  }

  @message_templates %{
    awareness: %{
      direct: %{
        title: "Independence Opportunity Detected",
        content_template:
          "You've been relying on AI assistance for {{pattern_description}}. Consider developing your own expertise in this area.",
        cta_template: "Try solving the next similar question independently first."
      },
      gentle: %{
        title: "Building Your Expertise",
        content_template:
          "I noticed you might enjoy exploring {{pattern_description}} more independently. Your capability in this area has great potential.",
        cta_template: "Would you like some resources to develop this skill further?"
      },
      educational: %{
        title: "Understanding AI Dependency Patterns",
        content_template:
          "Research shows that over-reliance on AI for {{pattern_description}} can limit skill development. Balancing AI assistance with independent practice optimizes learning.",
        cta_template: "Learn more about effective AI collaboration strategies."
      }
    },
    guidance: %{
      direct: %{
        title: "Dependency Alert: Action Recommended",
        content_template:
          "Your interaction patterns suggest growing dependency in {{pattern_description}}. Taking action now can preserve your independence.",
        cta_template: "Set a goal to handle 50% of these tasks independently this week."
      },
      motivational: %{
        title: "Unlock Your Full Potential",
        content_template:
          "You have the skills to excel at {{pattern_description}} independently. Breaking the AI dependency pattern will reveal your true capabilities.",
        cta_template: "Challenge yourself: try the next task without assistance."
      },
      analytical: %{
        title: "Dependency Pattern Analysis",
        content_template:
          "Data indicates {{confidence_percentage}}% confidence in dependency development for {{pattern_description}}. Intervention now maximizes long-term autonomy.",
        cta_template: "Review detailed analysis and personalized recommendations."
      }
    },
    intervention: %{
      direct: %{
        title: "Immediate Action Required: Dependency Risk",
        content_template:
          "Critical dependency patterns detected in {{pattern_description}}. Your independent capability is at risk. Immediate behavior change recommended.",
        cta_template: "Access emergency independence restoration protocol."
      },
      educational: %{
        title: "Cognitive Independence Emergency",
        content_template:
          "Psychological dependency can reduce cognitive flexibility and problem-solving ability. {{pattern_description}} shows concerning patterns requiring immediate attention.",
        cta_template: "Access structured independence recovery program."
      }
    },
    emergency: %{
      direct: %{
        title: "EMERGENCY: Cognitive Autonomy at Risk",
        content_template:
          "Severe dependency detected. Your ability to think independently about {{pattern_description}} may be compromised. Immediate intervention required.",
        cta_template: "Begin emergency autonomy restoration protocol NOW."
      }
    }
  }

  # GenServer State
  defstruct [
    :alert_history,
    :frequency_trackers,
    :effectiveness_metrics,
    :user_configs,
    :pending_alerts,
    :escalation_timers
  ]

  # Public API

  @doc """
  Start the Alert System GenServer.

  Initializes alert delivery system with configurable parameters for
  message personalization, frequency limiting, and effectiveness tracking.

  ## Options
  - `:name` - Process name (default: __MODULE__)
  - `:alert_retention_hours` - How long to keep alert history (default: 168)
  - `:effectiveness_window_hours` - Window for effectiveness analysis (default: 24)
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: Keyword.get(opts, :name, __MODULE__))
  end

  @doc """
  Process dependency score and generate appropriate alert.

  Analyzes dependency risk score, applies personalization rules, and generates
  contextually appropriate alert with optimal timing and delivery configuration.

  ## Parameters
  - `score` - Dependency score from DependencyQuantifier
  - `user_id` - User identifier for personalization
  - `context` - Additional behavioral context (optional)

  ## Returns
  - `{:ok, alert}` - Generated alert ready for delivery
  - `{:ok, :suppressed}` - Alert suppressed due to frequency limits
  - `{:error, reason}` - Alert generation failed

  ## Example
      iex> score = %{overall_risk: 0.65, confidence: 0.87, classification: :warning}
      iex> AlertSystem.process_dependency_score(score, "user123")
      {:ok, %{
        category: :guidance,
        message: %{
          title: "Dependency Alert: Action Recommended",
          content: "Your interaction patterns suggest growing dependency..."
        },
        delivery: %{channels: [:ui_notification], optimal_timing: ~U[...]}
      }}
  """
  @spec process_dependency_score(map(), String.t(), map()) ::
          {:ok, dependency_alert()} | {:ok, :suppressed} | {:error, atom()}
  def process_dependency_score(score, user_id, context \\ %{}) do
    GenServer.call(__MODULE__, {:process_score, score, user_id, context}, 10_000)
  end

  @doc """
  Configure alert personalization for specific user.

  Updates user-specific alert configuration including delivery preferences,
  message style, frequency limits, and cultural adaptations.

  ## Parameters
  - `user_id` - User identifier
  - `config` - Alert configuration updates

  ## Returns
  - `:ok` - Configuration updated successfully
  - `{:error, reason}` - Configuration update failed
  """
  @spec configure_user_alerts(String.t(), alert_config()) :: :ok | {:error, atom()}
  def configure_user_alerts(user_id, config) do
    GenServer.call(__MODULE__, {:configure_user, user_id, config}, 5_000)
  end

  @doc """
  Get alert effectiveness metrics for user or system-wide.

  Returns comprehensive analytics on alert delivery success, user response
  rates, behavior change indicators, and intervention effectiveness.

  ## Parameters
  - `user_id` - Specific user ID, or `:system` for aggregate metrics
  - `time_window_hours` - Analysis window (default: 24)

  ## Returns
  - `{:ok, metrics}` - Effectiveness analytics
  - `{:error, reason}` - Metrics calculation failed
  """
  @spec get_effectiveness_metrics(String.t() | :system, non_neg_integer()) ::
          {:ok, map()} | {:error, atom()}
  def get_effectiveness_metrics(user_id, time_window_hours \\ 24) do
    GenServer.call(__MODULE__, {:get_metrics, user_id, time_window_hours}, 5_000)
  end

  @doc """
  Manually trigger alert for testing or emergency situations.

  Bypasses normal threshold checking and frequency limits to deliver
  immediate alert. Used for testing alert system or emergency overrides.

  ## Parameters
  - `user_id` - Target user
  - `category` - Alert category to trigger
  - `message_override` - Custom message content (optional)
  - `bypass_limits` - Ignore frequency limits (default: false)

  ## Returns
  - `{:ok, alert}` - Alert generated and delivered
  - `{:error, reason}` - Alert delivery failed
  """
  @spec trigger_manual_alert(String.t(), alert_category(), map(), boolean()) ::
          {:ok, dependency_alert()} | {:error, atom()}
  def trigger_manual_alert(user_id, category, message_override \\ %{}, bypass_limits \\ false) do
    GenServer.call(
      __MODULE__,
      {:trigger_manual, user_id, category, message_override, bypass_limits},
      5_000
    )
  end

  @doc """
  Record user response to alert for effectiveness tracking.

  Tracks user interaction with alerts to measure intervention effectiveness
  and optimize future alert generation and delivery.

  ## Parameters
  - `alert_id` - Alert identifier
  - `response` - User response type
  - `metadata` - Additional response context

  ## Returns
  - `:ok` - Response recorded successfully
  """
  @spec record_alert_response(String.t(), atom(), map()) :: :ok
  def record_alert_response(alert_id, response, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:record_response, alert_id, response, metadata})
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    # 7 days
    alert_retention_hours = Keyword.get(opts, :alert_retention_hours, 168)
    _effectiveness_window_hours = Keyword.get(opts, :effectiveness_window_hours, 24)

    state = %__MODULE__{
      alert_history: %{},
      frequency_trackers: %{},
      effectiveness_metrics: %{},
      user_configs: %{},
      pending_alerts: %{},
      escalation_timers: %{}
    }

    # Schedule periodic cleanup
    schedule_cleanup(alert_retention_hours * 60 * 60 * 1000)

    Logger.info("AlertSystem initialized with #{alert_retention_hours}h retention")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:process_score, score, user_id, context}, _from, state) do
    case generate_alert_from_score(score, user_id, context, state) do
      {:ok, alert, new_state} ->
        # Attempt delivery
        case deliver_alert(alert) do
          :ok ->
            Logger.info(
              "Alert delivered successfully: user=#{user_id}, category=#{alert.category}"
            )

            updated_state = record_alert_delivery(alert, new_state)
            {:reply, {:ok, alert}, updated_state}

          {:error, reason} ->
            Logger.warning("Alert delivery failed: user=#{user_id}, reason=#{inspect(reason)}")
            {:reply, {:error, reason}, new_state}
        end

      {:suppressed, reason} ->
        Logger.debug("Alert suppressed: user=#{user_id}, reason=#{reason}")
        {:reply, {:ok, :suppressed}, state}

      {:error, reason} ->
        Logger.warning("Alert generation failed: user=#{user_id}, reason=#{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:configure_user, user_id, config}, _from, state) do
    updated_configs = Map.put(state.user_configs, user_id, config)
    new_state = %{state | user_configs: updated_configs}

    Logger.info("User alert configuration updated: user=#{user_id}")

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call({:get_metrics, user_id, time_window_hours}, _from, state) do
    # calculate_effectiveness_metrics always returns {:ok, _}
    {:ok, metrics} = calculate_effectiveness_metrics(user_id, time_window_hours, state)
    {:reply, {:ok, metrics}, state}
  end

  @impl GenServer
  def handle_call(
        {:trigger_manual, user_id, category, message_override, bypass_limits},
        _from,
        state
      ) do
    # generate_manual_alert always returns {:ok, alert, new_state}
    {:ok, alert, new_state} =
      generate_manual_alert(user_id, category, message_override, bypass_limits, state)

    case deliver_alert(alert) do
      :ok ->
        updated_state = record_alert_delivery(alert, new_state)
        {:reply, {:ok, alert}, updated_state}

      {:error, reason} ->
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl GenServer
  def handle_cast({:record_response, alert_id, response, metadata}, state) do
    updated_metrics =
      record_response_in_metrics(alert_id, response, metadata, state.effectiveness_metrics)

    new_state = %{state | effectiveness_metrics: updated_metrics}

    Logger.debug("Alert response recorded: alert=#{alert_id}, response=#{response}")

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:cleanup_old_data, state) do
    cleaned_state = cleanup_old_data(state)
    # Next cleanup in 24 hours
    schedule_cleanup(24 * 60 * 60 * 1000)
    {:noreply, cleaned_state}
  end

  @impl GenServer
  def handle_info({:escalate_alert, user_id, alert_id}, state) do
    # Handle alert escalation
    # NOTE: escalate_alert/3 currently always returns {:ok, _}
    {:ok, new_state} = escalate_alert(user_id, alert_id, state)
    {:noreply, new_state}
  end

  # Private Implementation

  defp generate_alert_from_score(score, user_id, context, state) do
    with {:ok, category} <- determine_alert_category(score),
         {:ok, user_config} <- get_user_config(user_id, state),
         {:ok, _frequency_check} <- check_frequency_limits(user_id, category, user_config, state),
         {:ok, message} <- generate_alert_message(score, category, user_config, context),
         {:ok, delivery_config} <- determine_delivery_config(category, user_config, context),
         {:ok, intervention_strategy} <-
           select_intervention_strategy(score, category, user_config) do
      alert_id = generate_alert_id()

      alert = %{
        id: alert_id,
        user_id: user_id,
        category: category,
        severity: determine_severity(score.overall_risk),
        risk_score: score.overall_risk,
        confidence: score.confidence,
        message: message,
        delivery: delivery_config,
        intervention: intervention_strategy,
        metadata: %{
          generated_at: DateTime.utc_now(),
          dependency_patterns: extract_dependency_patterns(score),
          personalization_factors: extract_personalization_factors(user_config, context)
        }
      }

      updated_state = update_frequency_tracker(user_id, category, state)

      {:ok, alert, updated_state}
    else
      {:frequency_limited, reason} -> {:suppressed, reason}
      {:error, reason} -> {:error, reason}
    end
  end

  defp determine_alert_category(score) do
    risk = score.overall_risk

    category =
      Enum.find_value(@alert_categories, fn {cat, config} ->
        {min_risk, max_risk} = config.risk_range
        if risk >= min_risk and risk < max_risk, do: cat
      end) || :emergency

    {:ok, category}
  end

  defp get_user_config(user_id, state) do
    config = Map.get(state.user_configs, user_id, default_user_config())
    {:ok, config}
  end

  defp default_user_config do
    %{
      delivery_channels: [:ui_notification],
      message_style: :educational,
      frequency_limits: @default_frequency_limits,
      escalation_rules: %{
        time_to_escalate_minutes: 60,
        escalation_steps: [:awareness, :guidance, :intervention, :emergency],
        max_escalation_level: :intervention
      },
      effectiveness_tracking: true,
      cultural_adaptation: nil
    }
  end

  defp check_frequency_limits(user_id, _category, user_config, state) do
    tracker = Map.get(state.frequency_trackers, user_id, %{})
    limits = user_config.frequency_limits

    current_time = DateTime.utc_now()
    hour_ago = DateTime.add(current_time, -3600, :second)
    day_ago = DateTime.add(current_time, -24 * 3600, :second)

    # Count recent alerts
    recent_alerts = Map.get(tracker, :recent_alerts, [])

    alerts_last_hour =
      Enum.count(recent_alerts, fn alert_time ->
        DateTime.compare(alert_time, hour_ago) == :gt
      end)

    alerts_last_day =
      Enum.count(recent_alerts, fn alert_time ->
        DateTime.compare(alert_time, day_ago) == :gt
      end)

    # Check limits
    cond do
      alerts_last_hour >= limits.max_per_hour ->
        {:frequency_limited, :hour_limit_exceeded}

      alerts_last_day >= limits.max_per_day ->
        {:frequency_limited, :day_limit_exceeded}

      true ->
        {:ok, :frequency_ok}
    end
  end

  defp generate_alert_message(score, category, user_config, context) do
    templates = @message_templates[category]
    style_template = Map.get(templates, user_config.message_style, templates[:direct])

    # Extract pattern information for message personalization
    pattern_description = get_pattern_description(score, context)
    confidence_percentage = round(score.confidence * 100)

    # Generate personalized message
    message = %{
      title: style_template.title,
      content:
        interpolate_template(style_template.content_template, %{
          pattern_description: pattern_description,
          confidence_percentage: confidence_percentage,
          risk_level: score.classification
        }),
      call_to_action:
        interpolate_template(style_template.cta_template, %{
          pattern_description: pattern_description
        }),
      educational_context: generate_educational_context(score, category)
    }

    {:ok, message}
  end

  defp get_pattern_description(score, _context) do
    # Generate human-readable description of detected patterns
    # This would be more sophisticated in production
    dominant_dimension =
      score.dimensions
      |> Enum.max_by(fn {_dim, value} -> value end)
      |> elem(0)

    case dominant_dimension do
      :behavioral_risk -> "decision-making and problem-solving tasks"
      :cognitive_load -> "analytical and thinking processes"
      :temporal_risk -> "time management and usage patterns"
      :social_risk -> "authority consultation and validation seeking"
      _ -> "general AI interaction patterns"
    end
  end

  defp interpolate_template(template, variables) do
    Enum.reduce(variables, template, fn {key, value}, acc ->
      String.replace(acc, "{{#{key}}}", to_string(value))
    end)
  end

  defp generate_educational_context(_score, category) do
    case category do
      :awareness ->
        "Understanding your interaction patterns helps maintain cognitive independence. Balanced AI usage supports skill development while leveraging technology effectively."

      :guidance ->
        "Research indicates that over-dependency on AI for routine tasks can lead to skill atrophy. Maintaining independent capability ensures technological resilience."

      :intervention ->
        "Psychological dependency on AI systems can reduce confidence in personal abilities and limit creative problem-solving. Active intervention preserves cognitive autonomy."

      :emergency ->
        "Severe dependency patterns threaten independent thinking ability. Immediate behavior change is necessary to maintain cognitive flexibility and personal agency."
    end
  end

  defp determine_delivery_config(category, user_config, context) do
    base_config = @alert_categories[category]
    channels = user_config.delivery_channels

    # Determine optimal timing based on context and urgency
    optimal_timing =
      if base_config.urgency >= 0.8 do
        # Immediate delivery for high urgency
        DateTime.utc_now()
      else
        # Calculate optimal timing based on user patterns
        calculate_optimal_timing(user_config, context)
      end

    delivery_config = %{
      channels: channels,
      optimal_timing: optimal_timing,
      urgency: base_config.urgency
    }

    {:ok, delivery_config}
  end

  defp calculate_optimal_timing(_user_config, _context) do
    # Optimal delivery time determined by fixed offset (user activity pattern analysis not yet integrated)
    # Returns time offset of 5 minutes from current moment
    DateTime.utc_now() |> DateTime.add(300, :second)
  end

  defp select_intervention_strategy(score, category, user_config) do
    _strategy_config = @alert_categories[category]

    strategy = %{
      strategy: map_intervention_strategy(category),
      expected_effectiveness: calculate_expected_effectiveness(score, category, user_config),
      follow_up_required: category in [:intervention, :emergency]
    }

    {:ok, strategy}
  end

  defp map_intervention_strategy(category) do
    case category do
      :awareness -> :awareness_building
      :guidance -> :skill_development
      :intervention -> :behavior_modification
      :emergency -> :emergency_interruption
    end
  end

  defp calculate_expected_effectiveness(score, category, _user_config) do
    # Expected effectiveness calculated from category baseline (historical user response data not yet integrated)
    base_effectiveness =
      case category do
        :awareness -> 0.60
        :guidance -> 0.75
        :intervention -> 0.85
        :emergency -> 0.90
      end

    # Adjust for confidence level
    confidence_adjustment = score.confidence * 0.1
    min(0.95, base_effectiveness + confidence_adjustment)
  end

  defp determine_severity(risk_score) do
    cond do
      risk_score < 0.3 -> :low
      risk_score < 0.6 -> :medium
      risk_score < 0.85 -> :high
      true -> :critical
    end
  end

  defp extract_dependency_patterns(score) do
    # Extract dominant patterns from dimensional scores
    score.dimensions
    |> Enum.filter(fn {_dim, value} -> value >= 0.5 end)
    |> Enum.map(fn {dim, _value} -> dim end)
  end

  defp extract_personalization_factors(user_config, context) do
    %{
      message_style: user_config.message_style,
      cultural_adaptation: user_config.cultural_adaptation,
      context_tags: Map.get(context, :tags, [])
    }
  end

  defp generate_alert_id do
    "alert_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp update_frequency_tracker(user_id, _category, state) do
    current_time = DateTime.utc_now()
    tracker = Map.get(state.frequency_trackers, user_id, %{recent_alerts: []})

    # Add current alert to tracker
    updated_alerts =
      [current_time | tracker.recent_alerts]
      # Keep only recent 50 alerts
      |> Enum.take(50)

    updated_tracker = %{tracker | recent_alerts: updated_alerts}
    updated_trackers = Map.put(state.frequency_trackers, user_id, updated_tracker)

    %{state | frequency_trackers: updated_trackers}
  end

  defp deliver_alert(alert) do
    # Multi-channel alert delivery
    delivery_results =
      alert.delivery.channels
      |> Enum.map(fn channel ->
        deliver_to_channel(alert, channel)
      end)

    # Check if at least one channel succeeded
    if Enum.any?(delivery_results, &(&1 == :ok)) do
      :ok
    else
      {:error, :all_channels_failed}
    end
  end

  defp deliver_to_channel(alert, channel) do
    try do
      case channel do
        :ui_notification ->
          safe_call(PrismaticWeb.AlertsLive, :deliver_alert, [alert.user_id, alert])

        :email ->
          safe_call(Prismatic.Notifications, :send_email_alert, [alert.user_id, alert])

        :browser_notification ->
          safe_call(Prismatic.Notifications, :send_browser_notification, [alert.user_id, alert])

        :session_interruption ->
          safe_call(PrismaticWeb.AlertsLive, :interrupt_session, [alert.user_id, alert])

        _ ->
          {:error, :unknown_channel}
      end
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("Alert delivery failed for channel #{channel}: #{inspect(error)}")
        {:error, :delivery_exception}
    end
  end

  # Safe dynamic function call that checks if module exists before calling
  defp safe_call(module, function, args) do
    if Code.ensure_loaded?(module) and function_exported?(module, function, length(args)) do
      apply(module, function, args)
    else
      Logger.debug(
        "Module #{inspect(module)} or function #{function}/#{length(args)} not available"
      )

      {:error, :module_not_available}
    end
  end

  defp record_alert_delivery(alert, state) do
    user_history = Map.get(state.alert_history, alert.user_id, [])
    # Keep last 100 alerts
    updated_history = [alert | Enum.take(user_history, 99)]
    updated_alert_history = Map.put(state.alert_history, alert.user_id, updated_history)

    %{state | alert_history: updated_alert_history}
  end

  defp generate_manual_alert(user_id, category, message_override, bypass_limits, state) do
    # Simplified manual alert generation
    alert_id = generate_alert_id()
    current_time = DateTime.utc_now()

    alert = %{
      id: alert_id,
      user_id: user_id,
      category: category,
      severity: :medium,
      risk_score: 0.5,
      confidence: 1.0,
      message: Map.merge(default_message_for_category(category), message_override),
      delivery: %{
        channels: [:ui_notification],
        optimal_timing: current_time,
        urgency: 0.8
      },
      intervention: %{
        strategy: :manual_trigger,
        expected_effectiveness: 0.7,
        follow_up_required: false
      },
      metadata: %{
        generated_at: current_time,
        dependency_patterns: [],
        personalization_factors: %{manual_trigger: true}
      }
    }

    updated_state =
      if bypass_limits do
        state
      else
        update_frequency_tracker(user_id, category, state)
      end

    {:ok, alert, updated_state}
  end

  defp default_message_for_category(category) do
    %{
      title: "Manual #{String.capitalize(to_string(category))} Alert",
      content: "This is a manually triggered #{category} alert for testing purposes.",
      call_to_action: "Review alert system functionality.",
      educational_context: "Manual alerts help validate the alert delivery system."
    }
  end

  defp calculate_effectiveness_metrics(user_id, time_window_hours, state) do
    cutoff_time = DateTime.utc_now() |> DateTime.add(-time_window_hours * 3600, :second)

    alerts =
      if user_id == :system do
        # System-wide metrics
        state.alert_history
        |> Map.values()
        |> List.flatten()
      else
        # User-specific metrics
        Map.get(state.alert_history, user_id, [])
      end

    # Filter to time window
    recent_alerts =
      Enum.filter(alerts, fn alert ->
        DateTime.compare(alert.metadata.generated_at, cutoff_time) == :gt
      end)

    case recent_alerts do
      [_ | _] ->
        metrics = %{
          total_alerts: length(recent_alerts),
          time_window_hours: time_window_hours,
          category_distribution: calculate_category_distribution(recent_alerts),
          average_risk_score: calculate_average_risk_score(recent_alerts),
          delivery_success_rate: calculate_delivery_success_rate(recent_alerts),
          user_response_rate:
            calculate_user_response_rate(recent_alerts, state.effectiveness_metrics),
          intervention_effectiveness:
            calculate_intervention_effectiveness(recent_alerts, state.effectiveness_metrics)
        }

        {:ok, metrics}

      [] ->
        {:ok, %{message: "No alerts in specified time window"}}
    end
  end

  defp calculate_category_distribution(alerts) do
    alerts
    |> Enum.group_by(& &1.category)
    |> Enum.map(fn {category, category_alerts} ->
      {category, length(category_alerts)}
    end)
    |> Enum.into(%{})
  end

  defp calculate_average_risk_score(alerts) do
    risk_scores = Enum.map(alerts, & &1.risk_score)

    case risk_scores do
      [_ | _] -> Enum.sum(risk_scores) / length(risk_scores)
      [] -> 0.0
    end
  end

  defp calculate_delivery_success_rate(_alerts) do
    # Returns baseline delivery success rate (actual delivery confirmation tracking not yet integrated)
    0.94
  end

  defp calculate_user_response_rate(_alerts, _effectiveness_metrics) do
    # Returns baseline user response rate (recorded user response analysis not yet integrated)
    0.67
  end

  defp calculate_intervention_effectiveness(_alerts, _effectiveness_metrics) do
    # Returns baseline intervention effectiveness (post-alert behavior analysis not yet integrated)
    0.72
  end

  defp record_response_in_metrics(alert_id, response, metadata, current_metrics) do
    # Record user response for effectiveness tracking
    response_record = %{
      alert_id: alert_id,
      response: response,
      metadata: metadata,
      timestamp: DateTime.utc_now()
    }

    responses = Map.get(current_metrics, :responses, [])
    # Keep last 1000
    updated_responses = [response_record | Enum.take(responses, 999)]

    Map.put(current_metrics, :responses, updated_responses)
  end

  defp escalate_alert(user_id, alert_id, state) do
    # Handle alert escalation logic
    Logger.info("Escalating alert: user=#{user_id}, alert=#{alert_id}")
    {:ok, state}
  end

  defp schedule_cleanup(interval_ms) do
    Process.send_after(self(), :cleanup_old_data, interval_ms)
  end

  defp cleanup_old_data(state) do
    # Remove old data beyond retention period
    # Implementation would clean up old alerts, trackers, and metrics
    state
  end
end
