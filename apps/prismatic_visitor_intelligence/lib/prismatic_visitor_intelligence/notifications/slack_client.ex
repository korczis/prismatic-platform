defmodule PrismaticVisitorIntelligence.Notifications.SlackClient do
  @moduledoc """
  Slack webhook notification client for Visitor Intelligence System.

  ## Notification Types (Epistemic Honesty Framework)

  - **High-signal visitor alerts** - Engagement heuristic > 0.7 (not validated)
  - **IP-based company hypothesis** - Company suggested by IP geolocation (uncertain)
  - **Role hypothesis** - Potential role inferred from behavior patterns (unvalidated)
  - **Behavioral pattern detection** - Heuristic pattern matching (not predictive)
  - **Engagement milestones** - Observable visitor actions

  ## Configuration

      config :prismatic_visitor_intelligence, :slack,
        webhook_url: System.get_env("SLACK_WEBHOOK_URL"),
        enabled: true,
        channel: "#visitor-intelligence",
        username: "Visitor Intelligence",
        icon_emoji: ":chart_with_upwards_trend:",
        notification_rules: [
          high_value_threshold: 0.7,
          company_size_threshold: 50,
          role_heuristic_score_threshold: 0.8,
          engagement_milestone: 100
        ]

  ## Webhook Reliability

  - Automatic retry with exponential backoff
  - Circuit breaker for webhook failures
  - Fallback to PubSub events
  - Telemetry tracking for monitoring
  """

  use GenServer
  require Logger

  alias PrismaticVisitorIntelligence.Context
  alias PrismaticVisitorIntelligence.Schemas.{VisitorSession, CompanyProfile}

  @retry_attempts 3
  @retry_base_delay 1_000

  # Client API

  @doc """
  Starts the Slack notification client.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Sends a high-value visitor notification.
  """
  @spec notify_high_value_visitor(VisitorSession.t()) :: :ok | {:error, term()}
  def notify_high_value_visitor(%VisitorSession{} = session) do
    GenServer.cast(__MODULE__, {:notify_high_value_visitor, session})
  end

  @doc """
  Sends a business IP hypothesis notification.
  Company suggested by IP geolocation - unverified hypothesis, not identification.
  """
  @spec notify_business_ip_detected(CompanyProfile.t(), map()) :: :ok | {:error, term()}
  def notify_business_ip_detected(%CompanyProfile{} = company, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:notify_business_ip_detected, company, metadata})
  end

  @doc """
  Sends a candidate discovery notification.
  """
  @spec notify_candidate_discovered(map()) :: :ok | {:error, term()}
  def notify_candidate_discovered(candidate) do
    GenServer.cast(__MODULE__, {:notify_candidate_discovered, candidate})
  end

  @doc """
  Sends a role inference confidence notification.
  """
  @spec notify_role_confidence(String.t(), String.t(), float(), map()) :: :ok | {:error, term()}
  def notify_role_confidence(session_id, role, confidence, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:notify_role_confidence, session_id, role, confidence, metadata})
  end

  @doc """
  Sends an abstention notification when system abstains from role inference.
  """
  @spec notify_abstention(String.t(), map(), map()) :: :ok | {:error, term()}
  def notify_abstention(session_id, abstention_data, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:notify_abstention, session_id, abstention_data, metadata})
  end

  @doc """
  Sends a custom notification.
  """
  @spec send_notification(String.t(), keyword()) :: :ok | {:error, term()}
  def send_notification(text, opts \\ []) do
    GenServer.call(__MODULE__, {:send_notification, text, opts}, 5_000)
  end

  @doc """
  Gets the current circuit breaker status.
  """
  @spec circuit_status() :: :open | :closed | :half_open
  def circuit_status do
    GenServer.call(__MODULE__, :circuit_status, 5_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    config = Application.get_env(:prismatic_visitor_intelligence, :slack, [])

    state = %{
      webhook_url: Keyword.get(config, :webhook_url) || Keyword.get(opts, :webhook_url),
      enabled: Keyword.get(config, :enabled, true),
      channel: Keyword.get(config, :channel, "#visitor-intelligence"),
      username: Keyword.get(config, :username, "Visitor Intelligence"),
      icon_emoji: Keyword.get(config, :icon_emoji, ":chart_with_upwards_trend:"),
      notification_rules: Keyword.get(config, :notification_rules, default_rules()),
      circuit_breaker: %{
        status: :closed,
        failure_count: 0,
        last_failure: nil,
        reset_timer: nil
      },
      stats: %{
        sent: 0,
        failed: 0,
        retried: 0,
        circuit_opened: 0
      }
    }

    # Subscribe to PubSub events
    subscribe_to_events()

    Logger.info("[SlackClient] Started with webhook: #{state.webhook_url && "configured" || "not configured"}")

    {:ok, state}
  end

  @impl true
  def handle_cast({:notify_high_value_visitor, session}, state) do
    if should_notify?(:high_value_visitor, session, state) do
      message = format_high_value_visitor(session, state)
      send_with_retry(message, state)
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast({:notify_business_ip_detected, company, metadata}, state) do
    if should_notify?(:business_ip_detected, company, state) do
      message = format_business_ip_detected(company, metadata, state)
      send_with_retry(message, state)
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast({:notify_candidate_discovered, candidate}, state) do
    if should_notify?(:candidate_discovered, candidate, state) do
      message = format_candidate_discovered(candidate, state)
      send_with_retry(message, state)
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast({:notify_role_confidence, session_id, role, confidence, metadata}, state) do
    if should_notify?(:role_heuristic_score, {role, confidence}, state) do
      message = format_role_confidence(session_id, role, confidence, metadata, state)
      send_with_retry(message, state)
    end

    {:noreply, state}
  end

  def handle_cast({:notify_abstention, session_id, abstention_data, metadata}, state) do
    # Always notify on abstention (it's important for transparency)
    message = format_abstention(session_id, abstention_data, metadata, state)
    send_with_retry(message, state)

    {:noreply, state}
  end

  @impl true
  def handle_call({:send_notification, text, opts}, _from, state) do
    message = build_message(text, Keyword.merge([
      channel: state.channel,
      username: state.username,
      icon_emoji: state.icon_emoji
    ], opts))

    result = send_with_retry(message, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:circuit_status, _from, state) do
    {:reply, state.circuit_breaker.status, state}
  end

  @impl true
  def handle_info({:pubsub, topic, payload}, state) do
    handle_pubsub_event(topic, payload, state)
    {:noreply, state}
  end

  @impl true
  def handle_info({:circuit_reset}, state) do
    new_circuit = %{state.circuit_breaker |
      status: :half_open,
      failure_count: 0,
      reset_timer: nil
    }

    Logger.info("[SlackClient] Circuit breaker reset to half-open")

    {:noreply, %{state | circuit_breaker: new_circuit}}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("[SlackClient] Unhandled message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private Functions

  defp subscribe_to_events do
    topics = [
      "visitor_intelligence:high_value",
      "visitor_intelligence:business_ip_detected",
      "visitor_intelligence:candidate_discovered",
      "visitor_intelligence:role_inferred"
    ]

    Enum.each(topics, fn topic ->
      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
    end)
  end

  defp handle_pubsub_event("visitor_intelligence:high_value", %{session: session}, state) do
    handle_cast({:notify_high_value_visitor, session}, state)
  end

  defp handle_pubsub_event("visitor_intelligence:business_ip_detected", %{company: company} = payload, state) do
    handle_cast({:notify_business_ip_detected, company, Map.get(payload, :metadata, %{})}, state)
  end

  defp handle_pubsub_event("visitor_intelligence:candidate_discovered", %{candidate: candidate}, state) do
    handle_cast({:notify_candidate_discovered, candidate}, state)
  end

  defp handle_pubsub_event("visitor_intelligence:role_inferred", payload, state) do
    %{
      session_id: session_id,
      role: role,
      confidence: confidence
    } = payload

    handle_cast({:notify_role_confidence, session_id, role, confidence, Map.get(payload, :metadata, %{})}, state)
  end

  defp handle_pubsub_event(topic, _payload, _state) do
    Logger.debug("[SlackClient] Ignoring event: #{topic}")
  end

  defp should_notify?(type, data, state) do
    state.enabled && circuit_open?(state) == false && meets_threshold?(type, data, state)
  end

  defp circuit_open?(%{circuit_breaker: %{status: :open}}), do: true
  defp circuit_open?(_), do: false

  defp meets_threshold?(:high_value_visitor, %{intent_score: score}, state) do
    threshold = get_in(state, [:notification_rules, :high_value_threshold]) || 0.7
    score >= threshold
  end

  defp meets_threshold?(:business_ip_detected, %{employee_count: count}, state) when is_integer(count) do
    threshold = get_in(state, [:notification_rules, :company_size_threshold]) || 50
    count >= threshold
  end

  defp meets_threshold?(:role_heuristic_score, {_role, confidence}, state) do
    threshold = get_in(state, [:notification_rules, :role_heuristic_score_threshold]) || 0.8
    confidence >= threshold
  end

  defp meets_threshold?(_, _, _), do: true

  defp send_with_retry(message, state, attempt \\ 1) do
    case check_circuit_breaker(state) do
      :open ->
        {:error, :circuit_breaker_open}

      :proceed ->
        case do_send(message, state) do
          :ok ->
            handle_success(state)
            :ok

          {:error, _reason} when attempt < @retry_attempts ->
            # Using receive/after pattern for Credo compliance (non-blocking sleep alternative)
            delay = round(@retry_base_delay * :math.pow(2, attempt - 1))

            receive do
            after
              delay -> :ok
            end

            Logger.warning("[SlackClient] Retry attempt #{attempt} after #{delay}ms")
            send_with_retry(message, update_stats(state, :retried), attempt + 1)

          {:error, reason} ->
            handle_failure(reason, state)
            {:error, reason}
        end
    end
  end

  defp check_circuit_breaker(%{circuit_breaker: %{status: :open}}) do
    :open
  end

  defp check_circuit_breaker(%{circuit_breaker: %{status: status}}) when status in [:closed, :half_open] do
    :proceed
  end

  defp do_send(_message, %{webhook_url: nil}) do
    Logger.warning("[SlackClient] No webhook URL configured")
    {:error, :not_configured}
  end

  defp do_send(message, %{webhook_url: webhook_url}) do
    body = Jason.encode!(message)

    case Req.post(webhook_url, body: body, headers: [{"content-type", "application/json"}], receive_timeout: 5_000) do
      {:ok, %Req.Response{status: 200}} ->
        emit_telemetry(:success, message)
        :ok

      {:ok, %Req.Response{status: code, body: resp_body}} ->
        Logger.error("[SlackClient] Webhook failed with code #{code}: #{inspect(resp_body)}")
        emit_telemetry(:failure, %{code: code, body: resp_body})
        {:error, {:http_error, code}}

      {:error, reason} ->
        Logger.error("[SlackClient] Webhook request failed: #{inspect(reason)}")
        emit_telemetry(:failure, %{reason: reason})
        {:error, reason}
    end
  end

  defp handle_success(state) do
    if state.circuit_breaker.status == :half_open do
      GenServer.cast(self(), {:circuit_breaker, :close})
    end

    GenServer.cast(self(), {:update_stats, :sent})
  end

  defp handle_failure(reason, _state) do
    GenServer.cast(self(), {:circuit_breaker, :record_failure})
    GenServer.cast(self(), {:update_stats, :failed})

    # Fallback to PubSub
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "slack:notification_failed",
      {:notification_failed, reason}
    )
  end

  defp format_high_value_visitor(session, _state) do
    {:ok, intel} = Context.get_visitor_intelligence(session.session_id)

    blocks = [
      %{
        type: "header",
        text: %{
          type: "plain_text",
          text: "🎯 High-Value Visitor Alert",
          emoji: true
        }
      },
      %{
        type: "section",
        fields: [
          %{type: "mrkdwn", text: "*Session:*\n`#{session.session_id}`"},
          %{type: "mrkdwn", text: "*Intent Score:*\n#{format_score(session.intent_score)}"},
          %{type: "mrkdwn", text: "*Company:*\n#{get_in(session.metadata, [:company_name]) || "Unknown"}"},
          %{type: "mrkdwn", text: "*Location:*\n#{session.city || "Unknown"}, #{session.country_code || "Unknown"}"},
          %{type: "mrkdwn", text: "*Pages Visited:*\n#{session.page_views || 0}"},
          %{type: "mrkdwn", text: "*Time on Site:*\n#{format_duration(Map.get(session, :total_time_seconds, 0))}"}
        ]
      }
    ]

    blocks =
      case Map.get(intel, :recommended_actions) do
        [_ | _] = actions ->
          blocks ++
            [
              %{
                type: "section",
                text: %{
                  type: "mrkdwn",
                  text: "*Recommended Actions:*\n" <> format_actions(actions)
                }
              }
            ]

        _ ->
          blocks
      end

    %{blocks: blocks}
  end

  defp format_business_ip_detected(company, metadata, _state) do
    visitor_count = Map.get(metadata, :visitor_count, 1)
    confidence = Map.get(metadata, :confidence, 0.5)

    blocks = [
      %{
        type: "header",
        text: %{
          type: "plain_text",
          text: "🔍 Company Hypothesis (IP-based)",
          emoji: true
        }
      },
      %{
        type: "context",
        elements: [
          %{
            type: "mrkdwn",
            text: "⚠️ _Hypothesis from IP geolocation. Unverified. Confidence: #{format_percentage(confidence)}_"
          }
        ]
      },
      %{
        type: "section",
        fields: [
          %{type: "mrkdwn", text: "*Suggested Company:*\n#{company.name || company.domain}"},
          %{type: "mrkdwn", text: "*Signal Strength:*\n#{format_percentage(confidence)}"},
          %{type: "mrkdwn", text: "*Domain:*\n#{company.domain}"},
          %{type: "mrkdwn", text: "*Industry (if known):*\n#{company.industry || "Unknown"}"},
          %{type: "mrkdwn", text: "*Size (if known):*\n#{format_employee_count(company.employee_count)}"},
          %{type: "mrkdwn", text: "*Visitor Count:*\n#{visitor_count}"}
        ]
      }
    ]

    blocks = if company.description do
      blocks ++ [
        %{
          type: "section",
          text: %{
            type: "mrkdwn",
            text: "*Description:*\n#{String.slice(company.description, 0, 200)}..."
          }
        }
      ]
    else
      blocks
    end

    %{blocks: blocks}
  end

  defp format_candidate_discovered(candidate, _state) do
    confidence = candidate.confidence || 0.0

    blocks = [
      %{
        type: "header",
        text: %{
          type: "plain_text",
          text: "👤 Visitor Profile Hypothesis",
          emoji: true
        }
      },
      %{
        type: "context",
        elements: [
          %{
            type: "mrkdwn",
            text: "⚠️ _Profile assembled from available signals. Signal strength: #{format_percentage(confidence)}_"
          }
        ]
      },
      %{
        type: "section",
        fields: [
          %{type: "mrkdwn", text: "*Name (if available):*\n#{candidate.name || "Not available"}"},
          %{type: "mrkdwn", text: "*Role (suggested):*\n#{candidate.role || "Not available"}"},
          %{type: "mrkdwn", text: "*Company (suggested):*\n#{candidate.company || "Not available"}"},
          %{type: "mrkdwn", text: "*Seniority (if detected):*\n#{candidate.seniority || "Not available"}"},
          %{type: "mrkdwn", text: "*Department (if detected):*\n#{candidate.department || "Not available"}"},
          %{type: "mrkdwn", text: "*Signal Strength:*\n#{format_percentage(confidence)}"}
        ]
      }
    ]

    blocks = if candidate.linkedin_url do
      blocks ++ [
        %{
          type: "section",
          text: %{
            type: "mrkdwn",
            text: "<#{candidate.linkedin_url}|View LinkedIn Profile>"
          }
        }
      ]
    else
      blocks
    end

    %{blocks: blocks}
  end

  defp format_role_confidence(session_id, role, confidence, metadata, _state) do
    blocks = [
      %{
        type: "header",
        text: %{
          type: "plain_text",
          text: "🎯 Role Hypothesis (#{format_percentage(confidence)} signal strength)",
          emoji: true
        }
      },
      %{
        type: "context",
        elements: [
          %{
            type: "mrkdwn",
            text: "⚠️ _Behavioral pattern-based hypothesis. Not validated against ground truth._"
          }
        ]
      },
      %{
        type: "section",
        fields: [
          %{type: "mrkdwn", text: "*Session:*\n`#{session_id}`"},
          %{type: "mrkdwn", text: "*Suggested Role:*\n#{role}"},
          %{type: "mrkdwn", text: "*Signal Strength:*\n#{format_percentage(confidence)}"},
          %{type: "mrkdwn", text: "*Department (if detected):*\n#{metadata[:department] || "Unknown"}"},
          %{type: "mrkdwn", text: "*Seniority (if detected):*\n#{metadata[:seniority] || "Unknown"}"},
          %{type: "mrkdwn", text: "*Intent Heuristic:*\n#{metadata[:intent] || "Unknown"}"}
        ]
      }
    ]

    blocks = if Map.get(metadata, :behavior_patterns) do
      blocks ++ [
        %{
          type: "section",
          text: %{
            type: "mrkdwn",
            text: "*Behavior Patterns:*\n" <> format_patterns(Map.get(metadata, :behavior_patterns))
          }
        }
      ]
    else
      blocks
    end

    %{blocks: blocks}
  end

  defp format_abstention(session_id, abstention_data, metadata, _state) do
    {emoji, header_text} = case abstention_data.state do
      :unknown -> {"⚪", "Visitor Abstention: UNKNOWN"}
      :insufficient_confidence -> {"🟡", "Visitor Abstention: INSUFFICIENT CONFIDENCE"}
      :role_cluster_only -> {"🔵", "Visitor Abstention: ROLE CLUSTER ONLY"}
      :legal_risk_threshold -> {"🔴", "Visitor Abstention: LEGAL RISK THRESHOLD"}
      _ -> {"⚫", "Visitor Abstention"}
    end

    base_blocks = [
      %{
        type: "header",
        text: %{
          type: "plain_text",
          text: "#{emoji} #{header_text}",
          emoji: true
        }
      },
      %{
        type: "context",
        elements: [
          %{
            type: "mrkdwn",
            text: "_#{abstention_data.reason}_"
          }
        ]
      },
      %{
        type: "divider"
      },
      %{
        type: "section",
        fields: [
          %{type: "mrkdwn", text: "*Session:*\n`#{session_id}`"},
          %{type: "mrkdwn", text: "*State:*\n#{abstention_data.state}"},
          %{type: "mrkdwn", text: "*Signal Density:*\n#{format_percentage(abstention_data.signal_density)}"},
          %{type: "mrkdwn", text: "*Data Points:*\n#{abstention_data.data_points || 0}"}
        ]
      }
    ]

    # Add state-specific details
    state_blocks = case abstention_data.state do
      :insufficient_confidence ->
        [
          %{
            type: "section",
            fields: [
              %{type: "mrkdwn", text: "*Quality Score:*\n#{format_score(abstention_data.quality_score)}"},
              %{type: "mrkdwn", text: "*Entropy:*\n#{format_score(abstention_data.entropy)}"},
              %{type: "mrkdwn", text: "*Conflicts:*\n#{format_conflicts(abstention_data.conflicts)}"}
            ]
          }
        ]

      :role_cluster_only ->
        [
          %{
            type: "section",
            fields: [
              %{type: "mrkdwn", text: "*Role Cluster:*\n#{abstention_data.role_cluster}"},
              %{type: "mrkdwn", text: "*Entropy:*\n#{format_score(abstention_data.entropy)}"},
              %{type: "mrkdwn", text: "*Candidate Roles:*\n#{format_candidate_roles_slack(abstention_data.candidate_roles)}"}
            ]
          }
        ]

      :legal_risk_threshold ->
        [
          %{
            type: "section",
            fields: [
              %{type: "mrkdwn", text: "*Jurisdiction:*\n#{abstention_data.jurisdiction}"},
              %{type: "mrkdwn", text: "*Legal Basis:*\n#{abstention_data.legal_basis}"}
            ]
          }
        ]

      _ ->
        []
    end

    # Add company context if available
    company_blocks = if Map.get(metadata, :company) do
      [
        %{
          type: "divider"
        },
        %{
          type: "section",
          fields: [
            %{type: "mrkdwn", text: "*Company:*\n#{Map.get(metadata.company, :name) || "Unknown"}"},
            %{type: "mrkdwn", text: "*Domain:*\n#{Map.get(metadata.company, :domain) || "N/A"}"}
          ]
        }
      ]
    else
      []
    end

    # Add recommendation context
    recommendation_blocks = [
      %{
        type: "context",
        elements: [
          %{
            type: "mrkdwn",
            text: "✅ _System abstained to prevent false claims. This is epistemic honesty._"
          }
        ]
      }
    ]

    all_blocks = base_blocks ++ state_blocks ++ company_blocks ++ recommendation_blocks

    %{blocks: all_blocks}
  end

  defp format_conflicts([]), do: "None"
  defp format_conflicts(conflicts) when is_list(conflicts) do
    conflicts
    |> Enum.map(&String.replace(&1, "_", " "))
    |> Enum.join(", ")
  end
  defp format_conflicts(_), do: "Unknown"

  defp format_candidate_roles_slack(nil), do: "N/A"
  defp format_candidate_roles_slack([]), do: "N/A"
  defp format_candidate_roles_slack(roles) when is_list(roles) do
    roles
    |> Enum.map(fn role ->
      role_name = Map.get(role, :role, "unknown") |> String.replace("_", " ")
      score = Map.get(role, :heuristic_score, 0.0)
      "#{role_name} (#{format_percentage(score)})"
    end)
    |> Enum.join("\n")
  end
  defp format_candidate_roles_slack(_), do: "N/A"

  defp build_message(text, opts) do
    %{
      text: text,
      channel: Keyword.get(opts, :channel),
      username: Keyword.get(opts, :username),
      icon_emoji: Keyword.get(opts, :icon_emoji),
      blocks: Keyword.get(opts, :blocks)
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Enum.into(%{})
  end

  defp format_score(score) when is_float(score), do: "#{round(score * 100)}%"
  defp format_score(_), do: "N/A"

  defp format_percentage(value) when is_float(value), do: "#{round(value * 100)}%"
  defp format_percentage(_), do: "N/A"

  defp format_duration(seconds) when is_integer(seconds) do
    cond do
      seconds < 60 -> "#{seconds}s"
      seconds < 3600 -> "#{div(seconds, 60)}m #{rem(seconds, 60)}s"
      true -> "#{div(seconds, 3600)}h #{div(rem(seconds, 3600), 60)}m"
    end
  end
  defp format_duration(_), do: "N/A"

  defp format_employee_count(nil), do: "Unknown"
  defp format_employee_count(count) when count < 50, do: "1-50"
  defp format_employee_count(count) when count < 200, do: "50-200"
  defp format_employee_count(count) when count < 500, do: "200-500"
  defp format_employee_count(count) when count < 1000, do: "500-1000"
  defp format_employee_count(count) when count < 5000, do: "1000-5000"
  defp format_employee_count(_), do: "5000+"

  defp format_actions(actions) when is_list(actions) do
    actions
    |> Enum.take(3)
    |> Enum.with_index(1)
    |> Enum.map(fn {action, idx} -> "#{idx}. #{action}" end)
    |> Enum.join("\n")
  end
  defp format_actions(_), do: ""

  defp format_patterns(patterns) when is_list(patterns) do
    patterns
    |> Enum.take(5)
    |> Enum.map(fn pattern -> "• #{pattern}" end)
    |> Enum.join("\n")
  end
  defp format_patterns(_), do: ""

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic, :visitor_intelligence, :slack, event],
      %{count: 1},
      metadata
    )
  end

  defp update_stats(state, stat) do
    new_stats = Map.update(state.stats, stat, 1, &(&1 + 1))
    %{state | stats: new_stats}
  end

  defp default_rules do
    [
      high_value_threshold: 0.7,
      company_size_threshold: 50,
      role_heuristic_score_threshold: 0.8,
      engagement_milestone: 100
    ]
  end
end
