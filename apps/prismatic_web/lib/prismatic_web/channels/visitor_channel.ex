defmodule PrismaticWeb.VisitorChannel do
  @moduledoc """
  Phoenix Channel for real-time visitor intelligence.

  ## Features

  - **Event Collection**: Receives pageview, click, scroll, form events
  - **Fingerprint Coordination**: Collects and validates browser fingerprints
  - **Evercookie Sync**: Coordinates evercookie storage across mechanisms
  - **Reverse Channel**: Server-initiated commands (JS injection, fingerprint requests)
  - **Real-time Broadcasting**: Streams events to dashboard subscribers
  - **Presence Tracking**: Track active visitors in real-time via Phoenix Presence
  - **Blackboard Integration**: Events posted to Blackboard for cross-system coordination
  - **MCP Integration**: Events available to MCP tools for AI-powered analysis

  ## Channel Topics

  - `visitor:lobby` - Central hub for all visitors (broadcasts)
  - `visitor:{visitor_id}` - Private channel for specific visitor

  ## Client Events

  - `event` - Generic event from tracker
  - `pageview` - Page view event
  - `fingerprint` - Browser fingerprint data
  - `evercookie_sync` - Evercookie storage status
  - `pong` - Heartbeat response

  ## Server Events (Reverse Channel)

  - `ping` - Heartbeat check
  - `request_fingerprint` - Request fresh fingerprint
  - `execute_js` - Execute JavaScript on client
  - `evercookie_restore` - Request evercookie restoration
  - `identify` - Server identification request
  - `config_update` - Update tracker configuration

  ## Integration Points

  - **PubSub**: `visitor_intelligence` topic for dashboard updates
  - **Presence**: `PrismaticWeb.VisitorPresence` for live connection tracking
  - **Blackboard**: Posts frames for cross-system event coordination
  - **MCP**: Events accessible via prismatic-mcp tools
  """

  use Phoenix.Channel

  alias Phoenix.PubSub
  alias PrismaticWeb.VisitorPresence

  require Logger

  @pubsub_topic "visitor_intelligence"
  @blackboard_session "visitor_intelligence_global"

  # ============================================================================
  # Channel Join
  # ============================================================================

  @doc """
  Join visitor channel.

  - `visitor:lobby` - Anyone can join the lobby
  - `visitor:{visitor_id}` - Only owner can join private channel
  """
  @impl true
  def join("visitor:lobby", params, socket) do
    Logger.debug("[VisitorChannel] Join lobby",
      visitor_id: socket.assigns.visitor_id,
      params: params
    )

    # Track presence
    send(self(), :after_join)

    {:ok, %{status: "connected", visitor_id: socket.assigns.visitor_id}, socket}
  end

  def join("visitor:" <> visitor_id, params, socket) do
    # Verify visitor_id matches socket
    if socket.assigns.visitor_id == visitor_id do
      Logger.debug("[VisitorChannel] Join private channel",
        visitor_id: visitor_id,
        params: params
      )

      send(self(), :after_join)
      {:ok, %{status: "connected", visitor_id: visitor_id}, socket}
    else
      Logger.warning("[VisitorChannel] Join denied - visitor_id mismatch",
        socket_visitor_id: socket.assigns.visitor_id,
        requested_visitor_id: visitor_id
      )

      {:error, %{reason: "unauthorized"}}
    end
  end

  @impl true
  def handle_info(:after_join, socket) do
    # Track with Phoenix Presence for real-time connection tracking
    {:ok, _} = VisitorPresence.track_visitor(socket)

    # Broadcast visitor joined event via PubSub
    event = %{
      type: "visitor_joined",
      visitor_id: socket.assigns.visitor_id,
      session_id: socket.assigns.session_id,
      client_ip: socket.assigns.client_ip,
      user_agent: socket.assigns.user_agent,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    broadcast_visitor_event(socket, event)

    # Broadcast session started event for visitor intelligence
    broadcast_intelligence_event(socket, %{
      type: "visitor:session_started",
      visitor_id: socket.assigns.visitor_id,
      session_id: socket.assigns.session_id,
      client_ip: socket.assigns.client_ip,
      user_agent: socket.assigns.user_agent,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })

    # Post to Blackboard for cross-system coordination
    post_to_blackboard(:visitor_joined, event)

    # Track in ETS for backward compatibility
    track_visitor_connection(socket)

    # Push current presence state to client
    push(socket, "presence_state", %{
      visitors: VisitorPresence.list_visitors(socket.topic),
      count: VisitorPresence.count_visitors(socket.topic)
    })

    # Request initial fingerprint
    push(socket, "request_fingerprint", %{
      reason: "initial_join",
      include_components: true
    })

    {:noreply, socket}
  end

  # Handle presence diff updates
  def handle_info(%{event: "presence_diff", payload: diff}, socket) do
    # Forward presence diff to client for UI updates
    push(socket, "presence_diff", diff)
    {:noreply, socket}
  end

  # Handle async visitor pattern analysis
  def handle_info({:analyze_visitor_pattern, event}, socket) do
    Task.start(fn ->
      # Analyze visitor behavior patterns for link analysis
      patterns = analyze_behavior_patterns(event)

      if Map.get(patterns, :is_significant) do
        broadcast_intelligence_event(socket, %{
          type: "visitor:pattern_detected",
          visitor_id: event.visitor_id,
          pattern_type: Map.get(patterns, :type),
          confidence: Map.get(patterns, :confidence),
          details: Map.get(patterns, :details),
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        })
      end
    end)

    {:noreply, socket}
  end

  # Handle async lead signal processing
  def handle_info({:process_lead_signal, event}, socket) do
    Task.start(fn ->
      # Process potential lead signals
      if lead_signal = extract_lead_signal(event) do
        broadcast_intelligence_event(socket, %{
          type: "visitor:lead_signal_detected",
          visitor_id: event.visitor_id,
          signal_type: Map.get(lead_signal, :type),
          strength: Map.get(lead_signal, :strength),
          data: Map.get(lead_signal, :data),
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        })
      end
    end)

    {:noreply, socket}
  end

  # Handle async interaction pattern analysis
  def handle_info({:analyze_interaction_pattern, event}, socket) do
    Task.start(fn ->
      # Analyze interaction patterns for visitor intelligence
      if pattern = detect_interaction_pattern(event) do
        broadcast_intelligence_event(socket, %{
          type: "visitor:interaction_pattern",
          visitor_id: event.visitor_id,
          pattern: Map.get(pattern, :name),
          elements: Map.get(pattern, :elements),
          intent: Map.get(pattern, :intent),
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        })
      end
    end)

    {:noreply, socket}
  end

  # ============================================================================
  # Client Events
  # ============================================================================

  @impl true
  def handle_in("event", payload, socket) do
    event = build_event(socket, payload)

    # Store event
    store_event(event)

    # Broadcast to dashboard
    broadcast_visitor_event(socket, event)

    # Process specific event types for link analysis
    process_intelligence_event(socket, event)

    {:reply, {:ok, %{received: true}}, socket}
  end

  # Handle page view event.
  def handle_in("pageview", payload, socket) do
    event = build_event(socket, Map.put(payload, "type", "pageview"))

    store_event(event)
    broadcast_visitor_event(socket, event)

    # Trigger session analysis for pageview
    broadcast_intelligence_event(socket, %{
      type: "visitor:activity_detected",
      visitor_id: socket.assigns.visitor_id,
      activity_type: "pageview",
      url: payload["url"],
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })

    {:reply, {:ok, %{received: true}}, socket}
  end

  # Handle company identification event
  def handle_in("company_identified", payload, socket) do
    Logger.info("[VisitorChannel] Company identified for visitor",
      visitor_id: socket.assigns.visitor_id,
      company: payload["company"]
    )

    # Store company identification
    store_company_identification(socket.assigns.visitor_id, payload)

    # Broadcast company intelligence event
    broadcast_intelligence_event(socket, %{
      type: "visitor:company_identified",
      visitor_id: socket.assigns.visitor_id,
      company: payload["company"],
      confidence: payload["confidence"],
      sources: payload["sources"],
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })

    # Update socket assigns with company data
    socket = assign(socket, :company, payload["company"])

    {:reply, {:ok, %{company_identified: true}}, socket}
  end

  # Handle role inference event
  def handle_in("role_inferred", payload, socket) do
    Logger.info("[VisitorChannel] Role inferred for visitor",
      visitor_id: socket.assigns.visitor_id,
      role: payload["role"]
    )

    # Store role inference
    store_role_inference(socket.assigns.visitor_id, payload)

    # Broadcast role inference event
    broadcast_intelligence_event(socket, %{
      type: "visitor:role_inferred",
      visitor_id: socket.assigns.visitor_id,
      role: payload["role"],
      confidence: payload["confidence"],
      signals: payload["signals"],
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })

    # Update socket assigns
    socket = assign(socket, :inferred_role, payload["role"])

    {:reply, {:ok, %{role_inferred: true}}, socket}
  end

  # Handle candidates discovered event
  def handle_in("candidates_discovered", payload, socket) do
    Logger.info("[VisitorChannel] Candidates discovered for visitor",
      visitor_id: socket.assigns.visitor_id,
      count: length(payload["candidates"])
    )

    # Store discovered candidates
    store_discovered_candidates(socket.assigns.visitor_id, payload)

    # Broadcast candidate discovery event
    broadcast_intelligence_event(socket, %{
      type: "visitor:candidates_discovered",
      visitor_id: socket.assigns.visitor_id,
      candidates: payload["candidates"],
      discovery_method: payload["method"],
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })

    {:reply, {:ok, %{candidates_count: length(payload["candidates"])}}, socket}
  end

  # Handle shortlist generation event
  def handle_in("shortlist_generated", payload, socket) do
    Logger.info("[VisitorChannel] Shortlist generated for visitor",
      visitor_id: socket.assigns.visitor_id,
      shortlist_count: length(payload["shortlist"])
    )

    # Store shortlist
    store_shortlist(socket.assigns.visitor_id, payload)

    # Broadcast shortlist event
    broadcast_intelligence_event(socket, %{
      type: "visitor:shortlist_generated",
      visitor_id: socket.assigns.visitor_id,
      shortlist: payload["shortlist"],
      criteria: payload["criteria"],
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })

    {:reply, {:ok, %{shortlist_count: length(payload["shortlist"])}}, socket}
  end

  # Handle fingerprint submission.
  def handle_in("fingerprint", payload, socket) do
    fingerprint = %{
      visitor_id: socket.assigns.visitor_id,
      session_id: socket.assigns.session_id,
      hash: payload["hash"],
      components: payload["components"],
      entropy: payload["entropy"],
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      client_ip: socket.assigns.client_ip,
      user_agent: socket.assigns.user_agent
    }

    # Store fingerprint
    store_fingerprint(fingerprint)

    # Broadcast fingerprint event
    broadcast_visitor_event(socket, %{
      type: "fingerprint_captured",
      visitor_id: socket.assigns.visitor_id,
      fingerprint_hash: fingerprint.hash,
      entropy: fingerprint.entropy,
      timestamp: fingerprint.timestamp
    })

    # Update socket assigns
    socket = assign(socket, :fingerprint_hash, fingerprint.hash)

    {:reply, {:ok, %{stored: true, hash: fingerprint.hash}}, socket}
  end

  # Handle evercookie sync status.
  def handle_in("evercookie_sync", payload, socket) do
    storage_status = %{
      visitor_id: socket.assigns.visitor_id,
      session_id: socket.assigns.session_id,
      localStorage: payload["localStorage"],
      sessionStorage: payload["sessionStorage"],
      cookie: payload["cookie"],
      indexedDB: payload["indexedDB"],
      windowName: payload["windowName"],
      canvas: payload["canvas"],
      webGL: payload["webGL"],
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    # Store evercookie status
    store_evercookie_status(storage_status)

    # Broadcast status
    broadcast_visitor_event(socket, Map.put(storage_status, :type, "evercookie_status"))

    # Check for missing storage and request restore if needed
    missing_storage = find_missing_storage(payload)

    if not Enum.empty?(missing_storage) do
      push(socket, "evercookie_restore", %{
        missing: missing_storage,
        visitor_id: socket.assigns.visitor_id
      })
    end

    {:reply, {:ok, %{synced: true, missing: missing_storage}}, socket}
  end

  # Handle heartbeat pong.
  def handle_in("pong", _payload, socket) do
    # Update last seen
    update_visitor_activity(socket)

    {:noreply, socket}
  end

  # Handle JS execution result.
  def handle_in("js_result", payload, socket) do
    Logger.debug("[VisitorChannel] JS execution result",
      visitor_id: socket.assigns.visitor_id,
      execution_id: payload["execution_id"],
      success: payload["success"]
    )

    # Broadcast result for monitoring
    broadcast_visitor_event(socket, %{
      type: "js_execution_result",
      visitor_id: socket.assigns.visitor_id,
      execution_id: payload["execution_id"],
      success: payload["success"],
      result: payload["result"],
      error: payload["error"],
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })

    {:noreply, socket}
  end

  # Handle identify response.
  def handle_in("identify", payload, socket) do
    Logger.info("[VisitorChannel] Visitor identified",
      visitor_id: socket.assigns.visitor_id,
      user_id: payload["user_id"],
      traits: payload["traits"]
    )

    # Store identification
    store_identification(socket.assigns.visitor_id, payload)

    # Broadcast identification event
    broadcast_visitor_event(socket, %{
      type: "visitor_identified",
      visitor_id: socket.assigns.visitor_id,
      user_id: payload["user_id"],
      traits: payload["traits"],
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })

    {:reply, {:ok, %{identified: true}}, socket}
  end

  # ============================================================================
  # Server-Initiated Events (Reverse Channel)
  # ============================================================================

  @doc """
  Send heartbeat ping to client.
  """
  def send_ping(socket) do
    push(socket, "ping", %{timestamp: DateTime.truncate(DateTime.utc_now(), :second)})
  end

  @doc """
  Request fresh fingerprint from client.
  """
  def request_fingerprint(socket, reason \\ "refresh") do
    push(socket, "request_fingerprint", %{
      reason: reason,
      include_components: true,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })
  end

  @doc """
  Execute JavaScript on client (reverse channel).

  SECURITY WARNING: Only use with trusted, sanitized code.
  """
  def execute_js(socket, js_code, execution_id \\ nil) do
    execution_id = execution_id || generate_execution_id()

    push(socket, "execute_js", %{
      code: js_code,
      execution_id: execution_id,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })

    execution_id
  end

  @doc """
  Request evercookie restoration.
  """
  def request_evercookie_restore(socket) do
    push(socket, "evercookie_restore", %{
      visitor_id: socket.assigns.visitor_id,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })
  end

  @doc """
  Send identification request.
  """
  def request_identify(socket) do
    push(socket, "identify", %{
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })
  end

  @doc """
  Update tracker configuration.
  """
  def update_config(socket, config) do
    push(socket, "config_update", %{
      config: config,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })
  end

  # ============================================================================
  # Terminate
  # ============================================================================

  @impl true
  def terminate(reason, socket) do
    Logger.debug("[VisitorChannel] Terminate",
      visitor_id: socket.assigns.visitor_id,
      reason: reason
    )

    # Broadcast visitor left event
    broadcast_visitor_event(socket, %{
      type: "visitor_left",
      visitor_id: socket.assigns.visitor_id,
      session_id: socket.assigns.session_id,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })

    # Remove from tracking
    untrack_visitor_connection(socket)

    :ok
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp build_event(socket, payload) do
    %{
      visitor_id: socket.assigns.visitor_id,
      session_id: socket.assigns.session_id,
      fingerprint_hash: socket.assigns[:fingerprint_hash],
      type: payload["type"] || "custom",
      data: payload["data"] || payload,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      client_ip: socket.assigns.client_ip,
      user_agent: socket.assigns.user_agent,
      source: "channel"
    }
  end

  defp store_event(event) do
    table = ensure_ets_table(:visitor_events)
    event_id = generate_event_id()

    :ets.insert(table, {{event.visitor_id, event_id}, event})
  end

  defp store_fingerprint(fingerprint) do
    table = ensure_ets_table(:visitor_fingerprints)
    :ets.insert(table, {fingerprint.visitor_id, fingerprint})
  end

  defp store_evercookie_status(status) do
    table = ensure_ets_table(:visitor_evercookie)
    :ets.insert(table, {status.visitor_id, status})
  end

  defp store_identification(visitor_id, payload) do
    table = ensure_ets_table(:visitor_identifications)

    identification = %{
      visitor_id: visitor_id,
      user_id: payload["user_id"],
      traits: payload["traits"],
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    :ets.insert(table, {visitor_id, identification})
  end

  defp track_visitor_connection(socket) do
    table = ensure_ets_table(:visitor_connections)

    connection = %{
      visitor_id: socket.assigns.visitor_id,
      session_id: socket.assigns.session_id,
      channel_pid: self(),
      connected_at: socket.assigns.connected_at,
      client_ip: socket.assigns.client_ip,
      user_agent: socket.assigns.user_agent
    }

    :ets.insert(table, {socket.assigns.visitor_id, connection})
  end

  defp untrack_visitor_connection(socket) do
    table = ensure_ets_table(:visitor_connections)
    :ets.delete(table, socket.assigns.visitor_id)
  end

  defp update_visitor_activity(socket) do
    table = ensure_ets_table(:visitor_sessions)

    session = %{
      visitor_id: socket.assigns.visitor_id,
      session_id: socket.assigns.session_id,
      last_seen_at: DateTime.truncate(DateTime.utc_now(), :second),
      status: :active
    }

    :ets.insert(table, {socket.assigns.visitor_id, session})
  end

  defp broadcast_visitor_event(_socket, event) do
    PubSub.broadcast(Prismatic.PubSub, @pubsub_topic, {:visitor_event, event})
  end

  defp broadcast_intelligence_event(_socket, event) do
    # Broadcast to multiple topics for different consumers
    PubSub.broadcast(Prismatic.PubSub, "visitor_intelligence", {:intelligence_event, event})
    PubSub.broadcast(Prismatic.PubSub, "link_analysis", {:visitor_intelligence, event})
    PubSub.broadcast(Prismatic.PubSub, "real_time_analytics", {:visitor_event, event})

    # Post to Blackboard for system-wide coordination
    post_to_blackboard(:intelligence_event, event)
  end

  defp process_intelligence_event(_socket, event) do
    case event.type do
      "pageview" ->
        # Trigger async link analysis
        send(self(), {:analyze_visitor_pattern, event})

      "form_submission" ->
        # Process potential lead signal
        send(self(), {:process_lead_signal, event})

      "click" ->
        # Analyze interaction patterns if target is present
        if is_map(event.data) and Map.has_key?(event.data, "target") do
          send(self(), {:analyze_interaction_pattern, event})
        end

      _ ->
        :ok
    end
  end

  defp store_company_identification(visitor_id, payload) do
    table = ensure_ets_table(:visitor_companies)

    company_data = %{
      visitor_id: visitor_id,
      company: payload["company"],
      confidence: payload["confidence"],
      sources: payload["sources"],
      identified_at: DateTime.truncate(DateTime.utc_now(), :second),
      metadata: payload["metadata"]
    }

    :ets.insert(table, {visitor_id, company_data})
  end

  defp store_role_inference(visitor_id, payload) do
    table = ensure_ets_table(:visitor_roles)

    role_data = %{
      visitor_id: visitor_id,
      role: payload["role"],
      confidence: payload["confidence"],
      signals: payload["signals"],
      inferred_at: DateTime.truncate(DateTime.utc_now(), :second),
      metadata: payload["metadata"]
    }

    :ets.insert(table, {visitor_id, role_data})
  end

  defp store_discovered_candidates(visitor_id, payload) do
    table = ensure_ets_table(:visitor_candidates)

    candidates_data = %{
      visitor_id: visitor_id,
      candidates: payload["candidates"],
      discovery_method: payload["method"],
      discovered_at: DateTime.truncate(DateTime.utc_now(), :second),
      metadata: payload["metadata"]
    }

    :ets.insert(table, {visitor_id, candidates_data})
  end

  defp store_shortlist(visitor_id, payload) do
    table = ensure_ets_table(:visitor_shortlists)

    shortlist_data = %{
      visitor_id: visitor_id,
      shortlist: payload["shortlist"],
      criteria: payload["criteria"],
      generated_at: DateTime.truncate(DateTime.utc_now(), :second),
      metadata: payload["metadata"]
    }

    :ets.insert(table, {visitor_id, shortlist_data})
  end

  defp find_missing_storage(payload) do
    storage_types = ["localStorage", "sessionStorage", "cookie", "indexedDB", "windowName"]

    Enum.filter(storage_types, fn type ->
      payload[type] == false || payload[type] == nil
    end)
  end

  defp ensure_ets_table(name) do
    case :ets.whereis(name) do
      :undefined ->
        :ets.new(name, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true])

      tid ->
        tid
    end
  end

  defp generate_event_id do
    timestamp = System.system_time(:microsecond)
    random = 4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
    "evt_#{timestamp}_#{random}"
  end

  defp generate_execution_id do
    timestamp = System.system_time(:microsecond)
    random = 4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
    "exec_#{timestamp}_#{random}"
  end

  # ============================================================================
  # Blackboard Integration
  # ============================================================================

  defp post_to_blackboard(frame_type, payload) do
    frame = %{
      id: "visitor_#{frame_type}_#{System.system_time(:microsecond)}",
      type: frame_type,
      content: payload,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      source: "visitor_channel",
      session_id: @blackboard_session
    }

    # Try to post to Blackboard if available
    try do
      if Code.ensure_loaded?(Prismatic.Blackboard) do
        # Blackboard.post_frame/1 takes a single frame argument
        Prismatic.Blackboard.post_frame(frame)
      else
        # Log for debugging but don't fail
        Logger.debug("[VisitorChannel] Blackboard not available, skipping frame post",
          frame_type: frame_type
        )
      end
    rescue
      error ->
        Logger.debug("[VisitorChannel] Failed to post to Blackboard",
          error: inspect(error),
          frame_type: frame_type
        )
    end
  end

  # ============================================================================
  # MCP Integration Helpers
  # ============================================================================

  @doc """
  Get current visitor intelligence state for MCP tools.

  Returns aggregated visitor data accessible via prismatic-mcp.
  """
  @spec get_mcp_state() :: map()
  def get_mcp_state do
    %{
      active_connections: get_active_connection_count(),
      presence: get_presence_summary(),
      recent_events: get_recent_events(10),
      fingerprints: get_fingerprint_summary(),
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp get_active_connection_count do
    case :ets.whereis(:visitor_connections) do
      :undefined -> 0
      _tid -> :ets.info(:visitor_connections, :size)
    end
  rescue
    _ -> 0
  end

  defp get_presence_summary do
    visitors = VisitorPresence.list_visitors("visitor:lobby")

    %{
      count: map_size(visitors),
      visitors: Enum.take(Map.keys(visitors), 10)
    }
  rescue
    _ -> %{count: 0, visitors: []}
  end

  defp get_recent_events(limit) do
    case :ets.whereis(:visitor_events) do
      :undefined ->
        []

      _tid ->
        # Efficiently get limited events without materializing full table
        # Use :ets.foldl/3 with early termination via throw/catch pattern
        try do
          fn {_key, event}, acc ->
            if length(acc) >= limit do
              throw({:done, acc})
            else
              [event | acc]
            end
          end
          |> :ets.foldl(
            [],
            :visitor_events
          )
          |> Enum.reverse()
        catch
          {:done, result} -> Enum.reverse(result)
        end
    end
  rescue
    _ -> []
  end

  defp get_fingerprint_summary do
    case :ets.whereis(:visitor_fingerprints) do
      :undefined ->
        %{count: 0, unique_hashes: 0}

      _tid ->
        # Efficiently count fingerprints and unique hashes without materializing full table
        {count, unique_hashes_set} =
          :ets.foldl(
            fn {_k, fp}, {count, hashes_set} ->
              {count + 1, MapSet.put(hashes_set, fp.hash)}
            end,
            {0, MapSet.new()},
            :visitor_fingerprints
          )

        unique_hashes = MapSet.size(unique_hashes_set)

        %{
          count: count,
          unique_hashes: unique_hashes
        }
    end
  rescue
    _ -> %{count: 0, unique_hashes: 0}
  end

  # ============================================================================
  # Pattern Analysis Functions
  # ============================================================================

  defp analyze_behavior_patterns(event) do
    # Analyze visitor behavior for significant patterns
    patterns = %{
      is_significant: false,
      type: nil,
      confidence: 0.0,
      details: %{}
    }

    cond do
      # Check for rapid navigation pattern (bot-like)
      event.type == "pageview" and is_rapid_navigation?(event) ->
        %{
          patterns
          | is_significant: true,
            type: "rapid_navigation",
            confidence: 0.85,
            details: %{speed: "high", behavior: "automated"}
        }

      # Deep engagement pattern handled by is_rapid_navigation? above
      # Removed redundant clause that caused typing violation

      # Check for conversion funnel pattern
      is_funnel_progression?(event) ->
        %{
          patterns
          | is_significant: true,
            type: "funnel_progression",
            confidence: 0.90,
            details: %{stage: detect_funnel_stage(event)}
        }

      true ->
        patterns
    end
  end

  defp extract_lead_signal(event) do
    # Extract potential lead signals from form submissions
    if event.type == "form_submission" and is_map(event.data) do
      form_data = event.data

      cond do
        # Contact form submission
        Map.has_key?(form_data, "email") and Map.has_key?(form_data, "message") ->
          %{
            type: "contact_form",
            strength: 0.95,
            data: %{
              email: form_data["email"],
              intent: "direct_contact"
            }
          }

        # Newsletter signup
        Map.has_key?(form_data, "email") and Map.get(form_data, "newsletter") == true ->
          %{
            type: "newsletter_signup",
            strength: 0.60,
            data: %{
              email: form_data["email"],
              intent: "information_seeking"
            }
          }

        # Demo request
        String.contains?(to_string(form_data["action"] || ""), "demo") ->
          %{
            type: "demo_request",
            strength: 0.90,
            data: %{
              intent: "evaluation"
            }
          }

        true ->
          nil
      end
    end
  end

  defp detect_interaction_pattern(event) do
    # Detect meaningful interaction patterns
    if event.type == "click" and is_map(event.data) do
      target = event.data["target"] || ""

      cond do
        # CTA click pattern
        String.contains?(target, ["cta", "button", "signup", "get-started"]) ->
          %{
            name: "cta_interaction",
            elements: [target],
            intent: "conversion"
          }

        # Documentation exploration
        String.contains?(target, ["docs", "help", "guide", "tutorial"]) ->
          %{
            name: "documentation_exploration",
            elements: [target],
            intent: "learning"
          }

        # Feature exploration
        String.contains?(target, ["feature", "capability", "benefit"]) ->
          %{
            name: "feature_exploration",
            elements: [target],
            intent: "evaluation"
          }

        # Pricing investigation
        String.contains?(target, ["pricing", "plan", "cost"]) ->
          %{
            name: "pricing_investigation",
            elements: [target],
            intent: "purchase_consideration"
          }

        true ->
          nil
      end
    end
  end

  defp is_rapid_navigation?(event) do
    # Check if navigation speed indicates automated behavior
    table = ensure_ets_table(:visitor_events)
    visitor_id = event.visitor_id

    # Get recent pageviews
    recent_events =
      table
      |> :ets.select([
        {{{visitor_id, :_}, :"$1"}, [{:"=:=", {:map_get, :type, :"$1"}, "pageview"}], [:"$1"]}
      ])
      # Last 5 pageviews
      |> Enum.take(-5)

    if length(recent_events) >= 3 do
      # Calculate average time between pageviews
      timestamps = Enum.map(recent_events, & &1.timestamp)

      time_diffs =
        timestamps
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [t1, t2] ->
          DateTime.diff(t2, t1, :second)
        end)

      avg_time =
        if length(time_diffs) > 0 do
          Enum.sum(time_diffs) / length(time_diffs)
        else
          999
        end

      # Less than 2 seconds average indicates rapid navigation
      avg_time < 2
    else
      false
    end
  rescue
    _ -> false
  end

  # Commented out - functionality merged into is_rapid_navigation?
  # defp is_deep_engagement_pattern?(_event) do
  #   # Check for deep engagement patterns
  #   # This would typically analyze time on page, scroll depth, etc.
  #   # Simplified for this implementation
  #   false
  # end

  defp is_funnel_progression?(event) do
    # Check if visitor is progressing through conversion funnel
    if event.data && is_map(event.data) do
      url = event.data["url"] || ""
      String.contains?(url, ["signup", "checkout", "payment", "confirm"])
    else
      false
    end
  end

  defp detect_funnel_stage(event) do
    # Detect which stage of funnel visitor is in
    if event.data && is_map(event.data) do
      url = event.data["url"] || ""

      cond do
        String.contains?(url, "signup") -> "registration"
        String.contains?(url, "checkout") -> "checkout"
        String.contains?(url, "payment") -> "payment"
        String.contains?(url, "confirm") -> "confirmation"
        true -> "unknown"
      end
    else
      "unknown"
    end
  end
end
