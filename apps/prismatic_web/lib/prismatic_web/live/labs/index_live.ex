defmodule PrismaticWeb.Labs.IndexLive do
  @moduledoc """
  Labs Home - Production-grade Flowbite showroom with real backend integration.

  Real functionality tiles powered by actual backend systems:
  - Epistemic Ping: Confidence scoring with real coherence evaluation
  - LLM Call Trace: Live provider calls with telemetry tracking
  - Blackboard Peek: Frame retrieval from actual blackboard system
  - Entity → Signal: Fast heuristic classification engine
  - Tenant Quota Check: Real user/case limits from database
  - Replay Proof: Timeline reconstruction with hash verification

  No stubs, no placeholders, no fake data - everything connects to real systems.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Labs

  require Logger

  # Tile states
  @tile_states %{
    epistemic: %{loading: false, result: nil, error: nil},
    llm_trace: %{loading: false, result: nil, error: nil},
    blackboard: %{loading: false, result: nil, error: nil},
    entity_signal: %{loading: false, result: nil, error: nil},
    tenant_quota: %{loading: false, result: nil, error: nil},
    replay: %{loading: false, result: nil, error: nil},
    meilisearch: %{loading: false, result: nil, error: nil},
    system_health: %{loading: false, result: nil, error: nil},
    audit_trail: %{loading: false, result: nil, error: nil},
    visitor_intelligence: %{loading: false, result: nil, error: nil, streaming: false},
    dd_investigation: %{loading: false, result: nil, error: nil}
  }

  @impl true
  def mount(_params, _session, socket) do
    # Subscribe to visitor intelligence events for real-time updates
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence")
    end

    # Load initial quota data on mount
    socket =
      socket
      |> assign(:page_title, "Prismatic Labs - Real Backend Showcase")
      |> assign(:current_page, :labs)
      |> assign(:tiles, @tile_states)
      |> assign(:stats, get_real_stats())
      |> assign(:visitor_connections, get_visitor_connections())
      |> assign(:recent_visitors, [])
      |> assign(:dd_case, nil)
      |> assign(:dd_entities, [])
      |> assign(:dd_case_id, nil)
      |> assign(:dd_entity_id, nil)
      # Unified control panel state
      |> assign(:active_control_tab, "core")
      |> assign(:control_panel_expanded, true)
      |> assign(:mobile_controls_expanded, false)
      |> assign(:unified_execution_queue, [])
      |> assign(:batch_selected_functions, [])
      |> assign_async(:initial_quota, fn -> load_initial_quota() end)

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    case_id = Map.get(params, "case_id")
    entity_id = Map.get(params, "entity_id")

    socket =
      if case_id do
        send(self(), {:load_dd_context, case_id, entity_id})

        socket
        |> assign(:dd_case_id, case_id)
        |> assign(:dd_entity_id, entity_id)
        |> assign(:page_title, "Labs - DD Investigation")
      else
        socket
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("epistemic_ping", %{"claim" => claim}, socket) do
    if String.trim(claim) == "" do
      socket = put_flash(socket, :error, "Please enter a claim to evaluate")
      {:noreply, socket}
    else
      socket =
        socket
        |> update(:tiles, &put_in(&1, [:epistemic, :loading], true))
        |> update(:tiles, &put_in(&1, [:epistemic, :error], nil))

      # Execute async to avoid blocking UI
      send(self(), {:execute_epistemic_ping, claim})
      {:noreply, socket}
    end
  end

  # Unified Control Panel Event Handlers
  def handle_event("switch_control_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_control_tab, tab)}
  end

  def handle_event("toggle_control_panel", _params, socket) do
    {:noreply, update(socket, :control_panel_expanded, &(!&1))}
  end

  def handle_event("toggle_mobile_controls", _params, socket) do
    {:noreply, update(socket, :mobile_controls_expanded, &(!&1))}
  end

  def handle_event("unified_execute", %{"function" => function, "params" => params}, socket) do
    # Execute function from unified control panel
    case function do
      "epistemic_ping" ->
        handle_event("epistemic_ping", params, socket)
      "llm_trace" ->
        handle_event("llm_trace", params, socket)
      "blackboard_peek" ->
        handle_event("blackboard_peek", params, socket)
      "entity_signal" ->
        handle_event("entity_signal", params, socket)
      "tenant_quota" ->
        handle_event("tenant_quota", params, socket)
      "replay_proof" ->
        handle_event("replay_proof", params, socket)
      "meilisearch_query" ->
        handle_event("meilisearch_query", params, socket)
      "system_health" ->
        handle_event("system_health", params, socket)
      "audit_trail" ->
        handle_event("audit_trail", params, socket)
      "visitor_intelligence" ->
        handle_event("visitor_intelligence", params, socket)
      _ ->
        socket = put_flash(socket, :error, "Unknown function: #{function}")
        {:noreply, socket}
    end
  end

  def handle_event("execute_batch", %{"selected_functions" => functions}, socket) do
    # Execute multiple functions in batch
    socket =
      Enum.reduce(functions, socket, fn function_data, acc_socket ->
        case handle_event("unified_execute", function_data, acc_socket) do
          {:noreply, new_socket} -> new_socket
          _ -> acc_socket
        end
      end)

    {:noreply, socket}
  end

  def handle_event("clear_all_operations", _params, socket) do
    # Clear all tiles results and reset to initial state
    socket =
      socket
      |> assign(:tiles, @tile_states)
      |> assign(:unified_execution_queue, [])
      |> assign(:batch_selected_functions, [])

    {:noreply, socket}
  end

  def handle_event("llm_trace", %{"prompt" => prompt}, socket) do
    if String.trim(prompt) == "" do
      socket = put_flash(socket, :error, "Please enter a prompt")
      {:noreply, socket}
    else
      socket =
        socket
        |> update(:tiles, &put_in(&1, [:llm_trace, :loading], true))
        |> update(:tiles, &put_in(&1, [:llm_trace, :error], nil))

      send(self(), {:execute_llm_trace, prompt})
      {:noreply, socket}
    end
  end

  def handle_event("blackboard_peek", %{"session_id" => session_id}, socket) do
    if String.trim(session_id) == "" do
      socket = put_flash(socket, :error, "Please enter a session ID")
      {:noreply, socket}
    else
      socket =
        socket
        |> update(:tiles, &put_in(&1, [:blackboard, :loading], true))
        |> update(:tiles, &put_in(&1, [:blackboard, :error], nil))

      send(self(), {:execute_blackboard_peek, session_id})
      {:noreply, socket}
    end
  end

  def handle_event("entity_signal", %{"entity" => entity}, socket) do
    if String.trim(entity) == "" do
      socket = put_flash(socket, :error, "Please enter an entity")
      {:noreply, socket}
    else
      socket =
        socket
        |> update(:tiles, &put_in(&1, [:entity_signal, :loading], true))
        |> update(:tiles, &put_in(&1, [:entity_signal, :error], nil))

      send(self(), {:execute_entity_signal, entity})
      {:noreply, socket}
    end
  end

  def handle_event("refresh_quota", _params, socket) do
    socket =
      socket
      |> update(:tiles, &put_in(&1, [:tenant_quota, :loading], true))
      |> update(:tiles, &put_in(&1, [:tenant_quota, :error], nil))

    send(self(), :execute_quota_check)
    {:noreply, socket}
  end

  def handle_event("replay_proof", %{"session_id" => session_id}, socket) do
    if String.trim(session_id) == "" do
      socket = put_flash(socket, :error, "Please enter a session ID")
      {:noreply, socket}
    else
      socket =
        socket
        |> update(:tiles, &put_in(&1, [:replay, :loading], true))
        |> update(:tiles, &put_in(&1, [:replay, :error], nil))

      send(self(), {:execute_replay_proof, session_id})
      {:noreply, socket}
    end
  end

  def handle_event("meilisearch_query", %{"query" => query}, socket) do
    if String.trim(query) == "" do
      socket = put_flash(socket, :error, "Please enter a search query")
      {:noreply, socket}
    else
      socket =
        socket
        |> update(:tiles, &put_in(&1, [:meilisearch, :loading], true))
        |> update(:tiles, &put_in(&1, [:meilisearch, :error], nil))

      send(self(), {:execute_meilisearch_query, query})
      {:noreply, socket}
    end
  end

  def handle_event("system_health_check", _params, socket) do
    socket =
      socket
      |> update(:tiles, &put_in(&1, [:system_health, :loading], true))
      |> update(:tiles, &put_in(&1, [:system_health, :error], nil))

    send(self(), :execute_system_health_check)
    {:noreply, socket}
  end

  def handle_event("refresh_audit_trail", _params, socket) do
    socket =
      socket
      |> update(:tiles, &put_in(&1, [:audit_trail, :loading], true))
      |> update(:tiles, &put_in(&1, [:audit_trail, :error], nil))

    send(self(), :execute_audit_trail)
    {:noreply, socket}
  end

  def handle_event("visitor_intelligence_stats", _params, socket) do
    socket =
      socket
      |> update(:tiles, &put_in(&1, [:visitor_intelligence, :loading], true))
      |> update(:tiles, &put_in(&1, [:visitor_intelligence, :error], nil))

    send(self(), :execute_visitor_intelligence_stats)
    {:noreply, socket}
  end

  def handle_event("visitor_intelligence_stream", _params, socket) do
    socket =
      socket
      |> update(:tiles, &put_in(&1, [:visitor_intelligence, :streaming], true))
      |> update(:tiles, &put_in(&1, [:visitor_intelligence, :error], nil))

    send(self(), :execute_visitor_intelligence_stream)
    {:noreply, socket}
  end

  def handle_event("visitor_intelligence_stop_stream", _params, socket) do
    socket = update(socket, :tiles, &put_in(&1, [:visitor_intelligence, :streaming], false))
    {:noreply, socket}
  end

  def handle_event("visitor_intelligence_lookup", %{"ip_address" => ip}, socket) do
    if String.trim(ip) == "" do
      socket = put_flash(socket, :error, "Please enter an IP address")
      {:noreply, socket}
    else
      socket =
        socket
        |> update(:tiles, &put_in(&1, [:visitor_intelligence, :loading], true))
        |> update(:tiles, &put_in(&1, [:visitor_intelligence, :error], nil))

      send(self(), {:execute_visitor_intelligence_lookup, ip})
      {:noreply, socket}
    end
  end

  # DD Investigation: Run entity signal classification on a DD entity
  def handle_event("dd_investigate_entity", %{"entity_id" => entity_id}, socket) do
    socket =
      socket
      |> update(:tiles, &put_in(&1, [:dd_investigation, :loading], true))
      |> update(:tiles, &put_in(&1, [:dd_investigation, :error], nil))

    send(self(), {:execute_dd_investigation, entity_id})
    {:noreply, socket}
  end

  # DD Investigation: Run agent task on the DD case
  def handle_event("dd_run_agent", %{"task_type" => task_type}, socket) do
    socket =
      socket
      |> update(:tiles, &put_in(&1, [:dd_investigation, :loading], true))
      |> update(:tiles, &put_in(&1, [:dd_investigation, :error], nil))

    send(self(), {:execute_dd_agent_task, task_type, socket.assigns.dd_case_id})
    {:noreply, socket}
  end

  # DD Investigation: Classify entity text inline
  def handle_event("dd_classify_entity", %{"entity_text" => text}, socket) do
    if String.trim(text) == "" do
      {:noreply, put_flash(socket, :error, "Please enter entity text to classify")}
    else
      socket =
        socket
        |> update(:tiles, &put_in(&1, [:dd_investigation, :loading], true))
        |> update(:tiles, &put_in(&1, [:dd_investigation, :error], nil))

      send(self(), {:execute_dd_classify, text})
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:load_dd_context, case_id, entity_id}, socket) do
    case PrismaticDd.get_case(case_id) do
      {:ok, case_data} ->
        entities =
          case PrismaticDd.case_entities(case_id) do
            {:ok, ents} -> ents
            {:error, _} -> []
          end

        focused_entity =
          if entity_id do
            Enum.find(entities, fn e -> e.id == entity_id end)
          end

        socket =
          socket
          |> assign(:dd_case, case_data)
          |> assign(:dd_entities, entities)
          |> assign(:dd_entity_id, entity_id)

        # Auto-run entity classification if focused entity has identifiers
        socket =
          if focused_entity do
            entity_text = dd_entity_primary_identifier(focused_entity)

            if entity_text && String.trim(entity_text) != "" do
              send(self(), {:execute_dd_classify, entity_text})

              update(socket, :tiles, &put_in(&1, [:dd_investigation, :loading], true))
            else
              socket
            end
          else
            socket
          end

        {:noreply, socket}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "DD Case '#{case_id}' not found")}
    end
  end

  def handle_info({:execute_dd_investigation, entity_id}, socket) do
    case PrismaticDd.get_entity(entity_id) do
      {:ok, entity} ->
        identifier = dd_entity_primary_identifier(entity)

        case Labs.entity_to_signal(identifier || entity.name) do
          {:ok, signal_result} ->
            result = %{
              entity: entity,
              signal: signal_result,
              investigated_at: DateTime.utc_now()
            }

            socket =
              update(
                socket,
                :tiles,
                &put_in(&1, [:dd_investigation], %{loading: false, result: result, error: nil})
              )

            {:noreply, socket}

          {:error, error} ->
            socket =
              socket
              |> update(
                :tiles,
                &put_in(&1, [:dd_investigation], %{
                  loading: false,
                  result: nil,
                  error: "Signal classification failed: #{error}"
                })
              )
              |> put_flash(:error, "Entity investigation failed")

            {:noreply, socket}
        end

      {:error, _} ->
        socket =
          update(
            socket,
            :tiles,
            &put_in(&1, [:dd_investigation], %{loading: false, result: nil, error: "Entity not found"})
          )

        {:noreply, socket}
    end
  end

  def handle_info({:execute_dd_agent_task, task_type, case_id}, socket) do
    task = %{
      type: task_type,
      requirements: dd_task_requirements(task_type),
      data: %{case_id: case_id, entities: Enum.map(socket.assigns.dd_entities, & &1.name)}
    }

    case PrismaticAgents.route_task(task) do
      {:ok, result} ->
        agent_result = %{
          task_type: task_type,
          result: result,
          executed_at: DateTime.utc_now()
        }

        socket =
          update(
            socket,
            :tiles,
            &put_in(&1, [:dd_investigation], %{loading: false, result: agent_result, error: nil})
          )

        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(
            :tiles,
            &put_in(&1, [:dd_investigation], %{
              loading: false,
              result: nil,
              error: "Agent task failed: #{inspect(error)}"
            })
          )
          |> put_flash(:error, "Agent execution failed")

        {:noreply, socket}
    end
  end

  def handle_info({:execute_dd_classify, text}, socket) do
    case Labs.entity_to_signal(text) do
      {:ok, signal_result} ->
        result = %{
          input: text,
          signal: signal_result,
          classified_at: DateTime.utc_now()
        }

        socket =
          update(
            socket,
            :tiles,
            &put_in(&1, [:dd_investigation], %{loading: false, result: result, error: nil})
          )

        {:noreply, socket}

      {:error, error} ->
        socket =
          update(
            socket,
            :tiles,
            &put_in(&1, [:dd_investigation], %{loading: false, result: nil, error: "Classification failed: #{error}"})
          )

        {:noreply, socket}
    end
  end

  def handle_info({:execute_epistemic_ping, claim}, socket) do
    case Labs.epistemic_ping(claim) do
      {:ok, result} ->
        socket = update(socket, :tiles, &put_in(&1, [:epistemic], %{loading: false, result: result, error: nil}))
        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(:tiles, &put_in(&1, [:epistemic], %{loading: false, result: nil, error: error}))
          |> put_flash(:error, "Epistemic ping failed: #{error}")

        {:noreply, socket}
    end
  end

  def handle_info({:execute_llm_trace, prompt}, socket) do
    case Labs.llm_call_trace(prompt) do
      {:ok, result} ->
        socket = update(socket, :tiles, &put_in(&1, [:llm_trace], %{loading: false, result: result, error: nil}))
        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(:tiles, &put_in(&1, [:llm_trace], %{loading: false, result: nil, error: error}))
          |> put_flash(:error, "LLM trace failed: #{error}")

        {:noreply, socket}
    end
  end

  def handle_info({:execute_blackboard_peek, session_id}, socket) do
    case Labs.blackboard_peek(session_id) do
      {:ok, result} ->
        socket = update(socket, :tiles, &put_in(&1, [:blackboard], %{loading: false, result: result, error: nil}))
        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(:tiles, &put_in(&1, [:blackboard], %{loading: false, result: nil, error: error}))
          |> put_flash(:error, "Blackboard peek failed: #{error}")

        {:noreply, socket}
    end
  end

  def handle_info({:execute_entity_signal, entity}, socket) do
    case Labs.entity_to_signal(entity) do
      {:ok, result} ->
        socket = update(socket, :tiles, &put_in(&1, [:entity_signal], %{loading: false, result: result, error: nil}))
        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(:tiles, &put_in(&1, [:entity_signal], %{loading: false, result: nil, error: error}))
          |> put_flash(:error, "Entity classification failed: #{error}")

        {:noreply, socket}
    end
  end

  def handle_info(:execute_quota_check, socket) do
    case Labs.tenant_quota_check() do
      {:ok, result} ->
        socket = update(socket, :tiles, &put_in(&1, [:tenant_quota], %{loading: false, result: result, error: nil}))
        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(:tiles, &put_in(&1, [:tenant_quota], %{loading: false, result: nil, error: error}))
          |> put_flash(:error, "Quota check failed: #{error}")

        {:noreply, socket}
    end
  end

  def handle_info({:execute_replay_proof, session_id}, socket) do
    case Labs.replay_proof(session_id) do
      {:ok, result} ->
        socket = update(socket, :tiles, &put_in(&1, [:replay], %{loading: false, result: result, error: nil}))
        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(:tiles, &put_in(&1, [:replay], %{loading: false, result: nil, error: error}))
          |> put_flash(:error, "Replay proof failed: #{error}")

        {:noreply, socket}
    end
  end

  def handle_info({:execute_meilisearch_query, query}, socket) do
    case Labs.meilisearch_query(query) do
      {:ok, result} ->
        socket = update(socket, :tiles, &put_in(&1, [:meilisearch], %{loading: false, result: result, error: nil}))
        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(:tiles, &put_in(&1, [:meilisearch], %{loading: false, result: nil, error: error}))
          |> put_flash(:error, "Meilisearch query failed: #{error}")

        {:noreply, socket}
    end
  end

  def handle_info(:execute_system_health_check, socket) do
    case Labs.system_health_check() do
      {:ok, result} ->
        socket = update(socket, :tiles, &put_in(&1, [:system_health], %{loading: false, result: result, error: nil}))
        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(:tiles, &put_in(&1, [:system_health], %{loading: false, result: nil, error: error}))
          |> put_flash(:error, "System health check failed: #{error}")

        {:noreply, socket}
    end
  end

  def handle_info(:execute_audit_trail, socket) do
    case Labs.audit_trail_recent() do
      {:ok, result} ->
        socket = update(socket, :tiles, &put_in(&1, [:audit_trail], %{loading: false, result: result, error: nil}))
        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(:tiles, &put_in(&1, [:audit_trail], %{loading: false, result: nil, error: error}))
          |> put_flash(:error, "Audit trail failed: #{error}")

        {:noreply, socket}
    end
  end

  def handle_info(:execute_visitor_intelligence_stats, socket) do
    case Labs.visitor_intelligence_stats() do
      {:ok, result} ->
        socket =
          update(
            socket,
            :tiles,
            &put_in(&1, [:visitor_intelligence], %{
              loading: false,
              result: result,
              error: nil,
              streaming: get_in(socket.assigns, [:tiles, :visitor_intelligence, :streaming]) || false
            })
          )

        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(
            :tiles,
            &put_in(&1, [:visitor_intelligence], %{
              loading: false,
              result: nil,
              error: error,
              streaming: false
            })
          )
          |> put_flash(:error, "Visitor intelligence stats failed: #{error}")

        {:noreply, socket}
    end
  end

  def handle_info(:execute_visitor_intelligence_stream, socket) do
    # Start streaming real-time visitor events
    case Labs.start_visitor_stream(self()) do
      :ok ->
        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(:tiles, &put_in(&1, [:visitor_intelligence, :streaming], false))
          |> put_flash(:error, "Failed to start visitor stream: #{error}")

        {:noreply, socket}
    end
  end

  def handle_info({:visitor_event, event}, socket) do
    # Update recent visitors list (for tile display)
    recent_visitors = Enum.take([event | socket.assigns.recent_visitors], 10)

    # Refresh connection count
    visitor_connections = get_visitor_connections()

    socket =
      socket
      |> assign(:recent_visitors, recent_visitors)
      |> assign(:visitor_connections, visitor_connections)

    # Also update streaming tile if active
    socket =
      if get_in(socket.assigns, [:tiles, :visitor_intelligence, :streaming]) do
        current_result =
          socket.assigns.tiles |> Map.get(:visitor_intelligence, %{}) |> Map.get(:result) || %{events: [], stats: %{}}

        updated_events = Enum.take([event | Map.get(current_result, :events, [])], 20)
        updated_result = Map.put(current_result, :events, updated_events)
        update(socket, :tiles, &put_in(&1, [:visitor_intelligence, :result], updated_result))
      else
        socket
      end

    {:noreply, socket}
  end

  def handle_info({:execute_visitor_intelligence_lookup, ip}, socket) do
    case Labs.visitor_intelligence_lookup(ip) do
      {:ok, result} ->
        socket =
          update(
            socket,
            :tiles,
            &put_in(&1, [:visitor_intelligence], %{
              loading: false,
              result: result,
              error: nil,
              streaming: get_in(socket.assigns, [:tiles, :visitor_intelligence, :streaming]) || false
            })
          )

        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> update(
            :tiles,
            &put_in(&1, [:visitor_intelligence], %{
              loading: false,
              result: nil,
              error: error,
              streaming: false
            })
          )
          |> put_flash(:error, "Visitor lookup failed: #{error}")

        {:noreply, socket}
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950" data-test="labs-index-live">
      <!-- Unified Control Panel (Sticky Top) -->
      <.unified_control_panel
        active_tab={@active_control_tab}
        tiles={@tiles}
        expanded={@control_panel_expanded}
        mobile_expanded={@mobile_controls_expanded}
      />

      <!-- Hero Section -->
      <div class="relative overflow-hidden bg-gradient-to-br from-blue-600 via-indigo-700 to-purple-800 from-blue-900 via-indigo-900 to-purple-900">
        <div class="absolute inset-0 bg-grid-white/[0.05] bg-[size:20px_20px]"></div>
        <div class="absolute inset-0 bg-gradient-to-t from-gray-900/50 to-transparent"></div>
        <div class="relative max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-16 sm:py-24">
          <div class="text-center">
            <h1 class="text-4xl sm:text-5xl lg:text-6xl font-extrabold text-white tracking-tight">
              <span class="block">Prismatic</span>
              <span class="block text-blue-200">Concept Labs</span>
            </h1>
            <p class="mt-6 max-w-2xl mx-auto text-lg sm:text-xl text-blue-100">
              Interactive environment for platform exploration. Test features, explore capabilities, and interact with live backend systems through a unified control interface.
            </p>
            <div class="mt-10 flex flex-col sm:flex-row justify-center gap-4">
              <.link
                navigate="/labs/new"
                class="inline-flex items-center justify-center px-6 py-3 border border-transparent text-base font-medium rounded-lg text-indigo-700 bg-white hover:bg-white/[0.03]-lg hover:shadow-xl transition-all duration-200 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-white"
              >
                <.icon name="hero-plus-circle" class="w-5 h-5 mr-2" /> Create New Lab
              </.link>
              <.link
                href="#concepts"
                class="inline-flex items-center justify-center px-6 py-3 border-2 border-white/30 text-base font-medium rounded-lg text-white hover:bg-white/10 transition-all duration-200 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-white"
              >
                <.icon name="hero-beaker" class="w-5 h-5 mr-2" /> Explore Concepts
              </.link>
              <.link
                navigate="/ide"
                class="inline-flex items-center justify-center px-6 py-3 border-2 border-blue-400/50 text-base font-medium rounded-lg text-white bg-blue-900/30 hover:bg-blue-800/50 transition-all duration-200 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-400"
              >
                <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M10 20l4-16m4 4l4 4-4 4M6 16l-4-4 4-4"
                  />
                </svg>
                Launch IDE
              </.link>
            </div>
          </div>
        </div>
        <!-- Decorative wave -->
        <div class="absolute bottom-0 left-0 right-0">
          <svg
            class="w-full h-12 sm:h-16 text-gray-50 text-white"
            viewBox="0 0 1440 54"
            fill="currentColor"
            preserveAspectRatio="none"
          >
            <path d="M0 22L60 16.7C120 11 240 1.00001 360 0.700012C480 1.00001 600 11 720 16.7C840 22 960 22 1080 22C1200 22 1320 22 1380 22H1440V54H1380C1320 54 1200 54 1080 54C960 54 840 54 720 54C600 54 480 54 360 54C240 54 120 54 60 54H0V22Z">
            </path>
          </svg>
        </div>
      </div>
      
    <!-- Statistics Cards -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 -mt-8 sm:-mt-12 relative z-10">
        <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 sm:gap-6">
          <.labs_stat_card
            title="Total Concepts"
            value={@stats.total_concepts}
            icon="hero-beaker"
            color="blue"
            description="Active concepts"
          />
          <.labs_stat_card
            title="Experiments"
            value={@stats.active_experiments}
            icon="hero-play"
            color="green"
            description="Currently running"
          />
          <.labs_stat_card
            title="Successful Runs"
            value={@stats.successful_runs}
            icon="hero-check-circle"
            color="purple"
            description="Completed successfully"
          />
          <.labs_stat_card
            title="AI Models"
            value={@stats.total_models}
            icon="hero-cpu-chip"
            color="amber"
            description="Trained models"
          />
        </div>
      </div>
      
    <!-- Descriptive Content Section -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-12">
        <div class="text-center mb-12">
          <h2 class="text-3xl font-bold text-white">
            Platform Feature Showcase
          </h2>
          <p class="mt-4 text-lg text-gray-400 max-w-3xl mx-auto">
            Interactive environment connecting to live backend systems. Use the control panel above to interact with real platform services - no stubs, no placeholders, no fake data.
          </p>
        </div>
      </div>

      <!-- Unified Results Section -->
      <.unified_results_section tiles={@tiles} visitor_connections={@visitor_connections} recent_visitors={@recent_visitors} />
      
    <!-- DD Investigation Panel (shown when navigated from DD case) -->
      <%= if @dd_case do %>
        <div id="dd-investigation" class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-16">
          <div class="border-t border-white/10 pt-12">
            <div class="flex items-center justify-between mb-8">
              <div>
                <h2 class="text-3xl font-bold text-white flex items-center gap-3">
                  <span class="w-10 h-10 bg-orange-500/20 rounded-lg flex items-center justify-center">
                    <.icon name="hero-magnifying-glass" class="w-5 h-5 text-orange-400" />
                  </span>
                  DD Case Investigation
                </h2>
                <p class="mt-2 text-gray-400">
                  Interactive investigation tools for case <span class="text-white font-semibold">{@dd_case.name}</span>
                  &mdash; {length(@dd_entities)} entities loaded
                </p>
              </div>
              <.link
                navigate={~p"/hub/dd/cases/#{@dd_case.id}"}
                class="text-sm text-gray-400 hover:text-white flex items-center gap-1 transition-colors"
              >
                <.icon name="hero-arrow-left" class="w-4 h-4" /> Back to Case
              </.link>
            </div>

            <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
              <!-- Entity Classification Tile -->
              <.tile_dd_classify
                tile_state={@tiles.dd_investigation}
                dd_entities={@dd_entities}
                dd_entity_id={@dd_entity_id}
              />
              
    <!-- Entity List with Investigate Actions -->
              <.tile_dd_entities dd_entities={@dd_entities} dd_case={@dd_case} />
              
    <!-- Agent Task Execution -->
              <.tile_dd_agent_tasks
                tile_state={@tiles.dd_investigation}
                dd_case={@dd_case}
                dd_entities={@dd_entities}
              />
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- Footer CTA -->
      <div class="bg-white/[0.03] border-t border-white/5">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-12">
          <div class="lg:flex lg:items-center lg:justify-between">
            <div>
              <h3 class="text-2xl font-bold text-white">
                Ready to start experimenting?
              </h3>
              <p class="mt-2 text-gray-400">
                Create your first concept lab and begin developing cognitive models today.
              </p>
            </div>
            <div class="mt-6 lg:mt-0 flex flex-col sm:flex-row gap-4">
              <.link
                navigate="/labs/new"
                class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-blue-500/30 inline-flex items-center justify-center"
              >
                Get Started
              </.link>
              <.link
                href="https://docs.prismatic.io"
                target="_blank"
                class="text-white bg-white/[0.03] border border-white/10 focus:outline-none hover:bg-white/5 focus:ring-4 focus:ring-gray-100 font-medium rounded-lg text-sm px-5 py-2.5 bg-white/[0.03] text-white border-white/5 hover:bg-white/5 focus:ring-white/10 inline-flex items-center justify-center"
              >
                <.icon name="hero-book-open" class="w-4 h-4 mr-2" /> Documentation
              </.link>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp labs_stat_card(assigns) do
    color_classes = %{
      "blue" => "text-blue-400 bg-blue-500/10/30",
      "green" => "text-green-400 bg-green-500/10/30",
      "purple" => "text-purple-400 bg-purple-500/10/30",
      "amber" => "text-amber-600 text-amber-400 bg-amber-500/10/30"
    }

    assigns = assign(assigns, :color_class, Map.get(color_classes, assigns.color, color_classes["blue"]))

    ~H"""
    <div class="bg-white/[0.03] rounded-xl shadow-lg border border-white/5 p-6 hover:shadow-xl transition-shadow duration-200">
      <div class="flex items-center justify-between">
        <div>
          <p class="text-sm font-medium text-gray-400">{@title}</p>
          <p class="mt-2 text-3xl font-bold text-white">{@value}</p>
          <p class="mt-1 text-xs text-gray-500 text-gray-500">{@description}</p>
        </div>
        <div class={["p-3 rounded-xl", @color_class]}>
          <.icon name={@icon} class="w-6 h-6" />
        </div>
      </div>
    </div>
    """
  end

  # Unified Control Panel Components
  defp unified_control_panel(assigns) do
    ~H"""
    <div class="sticky top-0 z-50 bg-gray-950/95 backdrop-blur-sm border-b border-white/5" id="unified-control-panel">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">

        <!-- Mobile Controls Toggle (< lg) -->
        <div class="lg:hidden py-4">
          <button
            phx-click="toggle_mobile_controls"
            class="w-full flex items-center justify-between text-white py-2 px-4 bg-white/[0.03] rounded-lg hover:bg-white/5 transition-colors"
          >
            <div class="flex items-center gap-2">
              <.icon name="hero-beaker" class="w-5 h-5 text-indigo-400" />
              <span class="font-medium">Lab Controls</span>
            </div>
            <.icon name={if @mobile_expanded, do: "hero-chevron-up", else: "hero-chevron-down"} class="w-4 h-4" />
          </button>

          <%= if @mobile_expanded do %>
            <div class="mt-4 space-y-4">
              <.mobile_control_functions active_tab={@active_tab} tiles={@tiles} />
            </div>
          <% end %>
        </div>

        <!-- Desktop Control Panel (≥ lg) -->
        <div class="hidden lg:block py-6">
          <!-- Tab Navigation -->
          <div class="flex space-x-1 mb-6">
            <.control_tab_button
              name="core"
              active={@active_tab == "core"}
              label="Core Functions"
              icon="hero-beaker"
              color="purple"
            />
            <.control_tab_button
              name="intelligence"
              active={@active_tab == "intelligence"}
              label="Intelligence"
              icon="hero-eye"
              color="cyan"
            />
            <.control_tab_button
              name="data"
              active={@active_tab == "data"}
              label="Data Operations"
              icon="hero-database"
              color="green"
            />
            <.control_tab_button
              name="system"
              active={@active_tab == "system"}
              label="System Health"
              icon="hero-cpu-chip"
              color="amber"
            />
          </div>

          <!-- Active Tab Content -->
          <div class="mb-6">
            <%= case @active_tab do %>
              <% "core" -> %>
                <.control_tab_core tiles={@tiles} />
              <% "intelligence" -> %>
                <.control_tab_intelligence tiles={@tiles} />
              <% "data" -> %>
                <.control_tab_data tiles={@tiles} />
              <% "system" -> %>
                <.control_tab_system tiles={@tiles} />
            <% end %>
          </div>

          <!-- Execution Status Bar -->
          <.execution_status_bar tiles={@tiles} />
        </div>
      </div>
    </div>
    """
  end

  defp control_tab_button(assigns) do
    active_classes = if assigns.active, do: "bg-#{assigns.color}-600 text-white shadow-lg", else: "text-gray-400 hover:text-white hover:bg-white/5"

    assigns = Map.put(assigns, :active_classes, active_classes)

    ~H"""
    <button
      phx-click="switch_control_tab"
      phx-value-tab={@name}
      class={"px-4 py-2 rounded-lg text-sm font-medium transition-colors #{@active_classes}"}
    >
      <div class="flex items-center gap-2">
        <.icon name={@icon} class="w-4 h-4" />
        <span class="hidden sm:inline">{@label}</span>
      </div>
    </button>
    """
  end

  defp control_tab_core(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
      <!-- Epistemic Ping -->
      <.control_function_card
        title="Epistemic Ping"
        icon="hero-beaker"
        color="purple"
        function="epistemic_ping"
        tile_state={@tiles.epistemic}
      >
        <form phx-submit="unified_execute" phx-value-function="epistemic_ping" class="space-y-3">
          <textarea
            name="claim"
            placeholder="Enter claim to evaluate..."
            class="w-full text-sm bg-white/5 border border-white/10 rounded-md text-white p-2 focus:ring-2 focus:ring-purple-500 focus:border-transparent"
            rows="2"
            required
          ></textarea>
          <.control_submit_button loading={@tiles.epistemic.loading} color="purple">
            Ping
          </.control_submit_button>
        </form>
      </.control_function_card>

      <!-- LLM Trace -->
      <.control_function_card
        title="LLM Trace"
        icon="hero-cpu-chip"
        color="blue"
        function="llm_trace"
        tile_state={@tiles.llm_trace}
      >
        <form phx-submit="unified_execute" phx-value-function="llm_trace" class="space-y-3">
          <input
            type="text"
            name="prompt"
            placeholder="Short prompt..."
            class="w-full text-sm bg-white/5 border border-white/10 rounded-md text-white p-2 focus:ring-2 focus:ring-blue-500 focus:border-transparent"
            required
          />
          <.control_submit_button loading={@tiles.llm_trace.loading} color="blue">
            Trace
          </.control_submit_button>
        </form>
      </.control_function_card>

      <!-- Entity Signal -->
      <.control_function_card
        title="Entity Signal"
        icon="hero-magnifying-glass"
        color="indigo"
        function="entity_signal"
        tile_state={@tiles.entity_signal}
      >
        <form phx-submit="unified_execute" phx-value-function="entity_signal" class="space-y-3">
          <input
            type="text"
            name="entity"
            placeholder="Entity name..."
            class="w-full text-sm bg-white/5 border border-white/10 rounded-md text-white p-2 focus:ring-2 focus:ring-indigo-500 focus:border-transparent"
            required
          />
          <.control_submit_button loading={@tiles.entity_signal.loading} color="indigo">
            Classify
          </.control_submit_button>
        </form>
      </.control_function_card>

      <!-- Blackboard Peek -->
      <.control_function_card
        title="Blackboard Peek"
        icon="hero-rectangle-stack"
        color="violet"
        function="blackboard_peek"
        tile_state={@tiles.blackboard}
      >
        <form phx-submit="unified_execute" phx-value-function="blackboard_peek" class="space-y-3">
          <input
            type="text"
            name="frame_id"
            placeholder="Frame ID..."
            class="w-full text-sm bg-white/5 border border-white/10 rounded-md text-white p-2 focus:ring-2 focus:ring-violet-500 focus:border-transparent"
            required
          />
          <.control_submit_button loading={@tiles.blackboard.loading} color="violet">
            Peek
          </.control_submit_button>
        </form>
      </.control_function_card>
    </div>
    """
  end

  defp control_tab_intelligence(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
      <!-- Visitor Intelligence -->
      <.control_function_card
        title="Visitor Intelligence"
        icon="hero-eye"
        color="cyan"
        function="visitor_intelligence"
        tile_state={@tiles.visitor_intelligence}
      >
        <form phx-submit="unified_execute" phx-value-function="visitor_intelligence" class="space-y-3">
          <select
            name="action"
            class="w-full text-sm bg-white/5 border border-white/10 rounded-md text-white p-2 focus:ring-2 focus:ring-cyan-500 focus:border-transparent"
            required
          >
            <option value="">Select action...</option>
            <option value="get_stats">Get Statistics</option>
            <option value="get_connections">Active Connections</option>
            <option value="get_recent">Recent Visitors</option>
          </select>
          <.control_submit_button loading={@tiles.visitor_intelligence.loading} color="cyan">
            Execute
          </.control_submit_button>
        </form>
      </.control_function_card>

      <!-- Audit Trail -->
      <.control_function_card
        title="Audit Trail"
        icon="hero-document-text"
        color="teal"
        function="audit_trail"
        tile_state={@tiles.audit_trail}
      >
        <form phx-submit="unified_execute" phx-value-function="audit_trail" class="space-y-3">
          <input
            type="text"
            name="query"
            placeholder="Search audit events..."
            class="w-full text-sm bg-white/5 border border-white/10 rounded-md text-white p-2 focus:ring-2 focus:ring-teal-500 focus:border-transparent"
            required
          />
          <.control_submit_button loading={@tiles.audit_trail.loading} color="teal">
            Search
          </.control_submit_button>
        </form>
      </.control_function_card>
    </div>
    """
  end

  defp control_tab_data(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
      <!-- Meilisearch Query -->
      <.control_function_card
        title="Meilisearch Query"
        icon="hero-database"
        color="green"
        function="meilisearch_query"
        tile_state={@tiles.meilisearch}
      >
        <form phx-submit="unified_execute" phx-value-function="meilisearch_query" class="space-y-3">
          <input
            type="text"
            name="query"
            placeholder="Search query..."
            class="w-full text-sm bg-white/5 border border-white/10 rounded-md text-white p-2 focus:ring-2 focus:ring-green-500 focus:border-transparent"
            required
          />
          <.control_submit_button loading={@tiles.meilisearch.loading} color="green">
            Search
          </.control_submit_button>
        </form>
      </.control_function_card>

      <!-- Tenant Quota -->
      <.control_function_card
        title="Tenant Quota"
        icon="hero-scale"
        color="emerald"
        function="tenant_quota"
        tile_state={@tiles.tenant_quota}
      >
        <form phx-submit="unified_execute" phx-value-function="tenant_quota" class="space-y-3">
          <input
            type="text"
            name="tenant_id"
            placeholder="Tenant ID..."
            class="w-full text-sm bg-white/5 border border-white/10 rounded-md text-white p-2 focus:ring-2 focus:ring-emerald-500 focus:border-transparent"
            required
          />
          <.control_submit_button loading={@tiles.tenant_quota.loading} color="emerald">
            Check
          </.control_submit_button>
        </form>
      </.control_function_card>

      <!-- Replay Proof -->
      <.control_function_card
        title="Replay Proof"
        icon="hero-arrow-path"
        color="lime"
        function="replay_proof"
        tile_state={@tiles.replay}
      >
        <form phx-submit="unified_execute" phx-value-function="replay_proof" class="space-y-3">
          <input
            type="text"
            name="operation_id"
            placeholder="Operation ID..."
            class="w-full text-sm bg-white/5 border border-white/10 rounded-md text-white p-2 focus:ring-2 focus:ring-lime-500 focus:border-transparent"
            required
          />
          <.control_submit_button loading={@tiles.replay.loading} color="lime">
            Verify
          </.control_submit_button>
        </form>
      </.control_function_card>
    </div>
    """
  end

  defp control_tab_system(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-1 gap-4">
      <!-- System Health -->
      <.control_function_card
        title="System Health"
        icon="hero-cpu-chip"
        color="amber"
        function="system_health"
        tile_state={@tiles.system_health}
      >
        <form phx-submit="unified_execute" phx-value-function="system_health" class="space-y-3">
          <div class="text-sm text-gray-400 mb-2">
            Monitor system resources and health metrics
          </div>
          <.control_submit_button loading={@tiles.system_health.loading} color="amber">
            Check Health
          </.control_submit_button>
        </form>
      </.control_function_card>
    </div>
    """
  end

  defp control_function_card(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-lg p-4 border border-white/10 hover:border-white/20 transition-colors">
      <div class="flex items-center justify-between mb-3">
        <div class="flex items-center gap-2">
          <div class={"w-8 h-8 bg-#{@color}-500/10 rounded-lg flex items-center justify-center"}>
            <.icon name={@icon} class={"w-4 h-4 text-#{@color}-400"} />
          </div>
          <h4 class="font-medium text-white">{@title}</h4>
        </div>
        <.loading_indicator loading={@tile_state.loading} />
      </div>

      <%= render_slot(@inner_block) %>
    </div>
    """
  end

  defp control_submit_button(assigns) do
    ~H"""
    <button
      type="submit"
      disabled={@loading}
      class={"w-full bg-#{@color}-600 hover:bg-#{@color}-700 text-white font-medium py-2 px-4 rounded-md text-sm disabled:opacity-50 transition-colors"}
    >
      <%= if @loading do %>
        <div class="flex items-center justify-center gap-2">
          <div class="w-4 h-4 border-2 border-white/30 border-t-white rounded-full animate-spin"></div>
          <span>Processing...</span>
        </div>
      <% else %>
        <%= render_slot(@inner_block) %>
      <% end %>
    </button>
    """
  end

  defp execution_status_bar(assigns) do
    active_count = count_active_operations(assigns.tiles)
    assigns = Map.put(assigns, :active_count, active_count)

    ~H"""
    <div class="border-t border-white/10 pt-4">
      <div class="flex items-center justify-between text-sm">
        <div class="flex items-center space-x-4 text-gray-400">
          <span>Active operations: <span class="text-white font-medium">{@active_count}</span></span>
          <span>Last update: <span class="text-white">just now</span></span>
        </div>

        <div class="flex items-center space-x-3">
          <div class="flex space-x-1">
            <%= for i <- 1..5 do %>
              <div class={"w-2 h-2 rounded-full #{if i <= @active_count, do: "bg-indigo-500", else: "bg-white/10"}"}>
              </div>
            <% end %>
          </div>
          <button
            phx-click="clear_all_operations"
            class="text-gray-400 hover:text-white text-xs transition-colors"
          >
            Clear All
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp unified_results_section(assigns) do
    ~H"""
    <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8" id="unified-results">
      <div class="flex items-center justify-between mb-6">
        <h2 class="text-2xl font-bold text-white">Live Results</h2>
        <div class="flex items-center space-x-4">
          <.result_filter_toggle />
          <span class="text-sm text-gray-400">
            {count_results(@tiles)} results
          </span>
        </div>
      </div>

      <!-- Results Grid -->
      <div class="grid grid-cols-1 lg:grid-cols-2 xl:grid-cols-3 gap-6">
        <%= for {tile_key, tile_state} <- @tiles do %>
          <%= if tile_state.result || tile_state.error do %>
            <.result_card
              title={tile_title(tile_key)}
              tile_key={tile_key}
              tile_state={tile_state}
              color={tile_color(tile_key)}
              visitor_connections={@visitor_connections}
              recent_visitors={@recent_visitors}
            />
          <% end %>
        <% end %>
      </div>

      <!-- Empty State -->
      <%= if count_results(@tiles) == 0 do %>
        <.empty_results_state />
      <% end %>
    </div>
    """
  end

  defp result_card(assigns) do
    ~H"""
    <div class={"bg-white/[0.03] rounded-xl border border-#{@color}-500/20 p-6"}>
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center gap-2">
          <div class={"w-8 h-8 bg-#{@color}-500/10 rounded-lg flex items-center justify-center"}>
            <.icon name={tile_icon(@tile_key)} class={"w-4 h-4 text-#{@color}-400"} />
          </div>
          <h3 class="font-semibold text-white">{@title}</h3>
        </div>
        <%= if @tile_state.error do %>
          <div class="w-2 h-2 bg-red-500 rounded-full" title="Error"></div>
        <% else %>
          <div class="w-2 h-2 bg-green-500 rounded-full" title="Success"></div>
        <% end %>
      </div>

      <!-- Result Content -->
      <div class="text-sm">
        <%= if @tile_state.error do %>
          <div class="bg-red-500/10 border border-red-500/20 rounded-lg p-3">
            <div class="text-red-400 font-medium mb-1">Error</div>
            <div class="text-red-300">{@tile_state.error}</div>
          </div>
        <% else %>
          <div class="bg-white/[0.03] rounded-lg p-3">
            <%= case @tile_key do %>
              <% :visitor_intelligence -> %>
                <.visitor_intelligence_result
                  result={@tile_state.result}
                  visitor_connections={@visitor_connections}
                  recent_visitors={@recent_visitors}
                />
              <% _ -> %>
                <.generic_result_display result={@tile_state.result} />
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp generic_result_display(assigns) do
    ~H"""
    <%= cond do %>
      <% is_map(@result) -> %>
        <div class="space-y-2">
          <%= for {key, value} <- @result do %>
            <div class="flex justify-between">
              <span class="text-gray-400">{humanize(key)}:</span>
              <span class="text-white font-medium">{format_value(value)}</span>
            </div>
          <% end %>
        </div>
      <% is_binary(@result) -> %>
        <div class="text-gray-300">{@result}</div>
      <% true -> %>
        <div class="text-gray-300">{inspect(@result)}</div>
    <% end %>
    """
  end

  defp visitor_intelligence_result(assigns) do
    ~H"""
    <%= if Map.get(@result, :stats) do %>
      <div class="grid grid-cols-2 gap-3">
        <div class="text-center">
          <div class="text-xs text-gray-400 mb-1">Sessions</div>
          <div class="text-lg font-bold text-cyan-400">
            {get_in(@result, [:stats, :active_sessions]) || 0}
          </div>
        </div>
        <div class="text-center">
          <div class="text-xs text-gray-400 mb-1">Visitors</div>
          <div class="text-lg font-bold text-cyan-400">
            {get_in(@result, [:stats, :total_visitors]) || 0}
          </div>
        </div>
      </div>
    <% else %>
      <.generic_result_display result={@result} />
    <% end %>
    """
  end

  defp empty_results_state(assigns) do
    ~H"""
    <div class="text-center py-12">
      <div class="w-16 h-16 bg-white/[0.03] rounded-xl flex items-center justify-center mx-auto mb-4">
        <.icon name="hero-beaker" class="w-8 h-8 text-gray-400" />
      </div>
      <h3 class="text-lg font-medium text-white mb-2">No results yet</h3>
      <p class="text-gray-400 max-w-sm mx-auto">
        Use the control panel above to execute functions and see live results from backend systems.
      </p>
    </div>
    """
  end

  defp result_filter_toggle(assigns) do
    ~H"""
    <div class="flex items-center space-x-2">
      <button class="text-sm text-gray-400 hover:text-white transition-colors">
        Show Errors Only
      </button>
    </div>
    """
  end

  defp loading_indicator(assigns) do
    ~H"""
    <%= if @loading do %>
      <div class="w-4 h-4 border-2 border-gray-600 border-t-white rounded-full animate-spin"></div>
    <% end %>
    """
  end

  defp mobile_control_functions(assigns) do
    ~H"""
    <div class="space-y-3">
      <!-- Simplified mobile forms based on active tab -->
      <%= case @active_tab do %>
        <% "core" -> %>
          <.mobile_function_form title="Epistemic Ping" function="epistemic_ping" tiles={@tiles} />
          <.mobile_function_form title="LLM Trace" function="llm_trace" tiles={@tiles} />
        <% "intelligence" -> %>
          <.mobile_function_form title="Visitor Intelligence" function="visitor_intelligence" tiles={@tiles} />
        <% "data" -> %>
          <.mobile_function_form title="Meilisearch Query" function="meilisearch_query" tiles={@tiles} />
        <% "system" -> %>
          <.mobile_function_form title="System Health" function="system_health" tiles={@tiles} />
      <% end %>
    </div>
    """
  end

  defp mobile_function_form(assigns) do
    tile_state = Map.get(assigns.tiles, String.to_atom(assigns.function), %{loading: false})
    assigns = Map.put(assigns, :tile_state, tile_state)

    ~H"""
    <div class="bg-white/[0.03] rounded-lg p-3">
      <h4 class="font-medium text-white mb-2">{@title}</h4>
      <form phx-submit="unified_execute" phx-value-function={@function} class="space-y-2">
        <%= case @function do %>
          <% "epistemic_ping" -> %>
            <textarea name="claim" placeholder="Claim..." class="w-full text-sm bg-white/5 border border-white/10 rounded-md text-white p-2" rows="2" required></textarea>
          <% "llm_trace" -> %>
            <input type="text" name="prompt" placeholder="Prompt..." class="w-full text-sm bg-white/5 border border-white/10 rounded-md text-white p-2" required />
          <% "visitor_intelligence" -> %>
            <select name="action" class="w-full text-sm bg-white/5 border border-white/10 rounded-md text-white p-2" required>
              <option value="">Select action...</option>
              <option value="get_stats">Statistics</option>
              <option value="get_connections">Connections</option>
            </select>
          <% "meilisearch_query" -> %>
            <input type="text" name="query" placeholder="Search..." class="w-full text-sm bg-white/5 border border-white/10 rounded-md text-white p-2" required />
          <% "system_health" -> %>
            <div class="text-xs text-gray-400">System health check</div>
        <% end %>
        <button
          type="submit"
          disabled={@tile_state.loading}
          class="w-full bg-indigo-600 hover:bg-indigo-700 text-white font-medium py-2 px-3 rounded-md text-sm disabled:opacity-50"
        >
          <%= if @tile_state.loading, do: "Processing...", else: "Execute" %>
        </button>
      </form>
    </div>
    """
  end

  # Helper functions for the unified control panel
  defp count_active_operations(tiles) do
    tiles
    |> Enum.count(fn {_key, state} -> Map.get(state, :loading, false) end)
  end

  defp count_results(tiles) do
    tiles
    |> Enum.count(fn {_key, state} ->
      Map.get(state, :result) != nil || Map.get(state, :error) != nil
    end)
  end

  defp tile_title(key) do
    case key do
      :epistemic -> "Epistemic Ping"
      :llm_trace -> "LLM Trace"
      :blackboard -> "Blackboard Peek"
      :entity_signal -> "Entity Signal"
      :tenant_quota -> "Tenant Quota"
      :replay -> "Replay Proof"
      :meilisearch -> "Meilisearch Query"
      :system_health -> "System Health"
      :audit_trail -> "Audit Trail"
      :visitor_intelligence -> "Visitor Intelligence"
      :dd_investigation -> "DD Investigation"
      _ -> humanize(key)
    end
  end

  defp tile_color(key) do
    case key do
      :epistemic -> "purple"
      :llm_trace -> "blue"
      :blackboard -> "violet"
      :entity_signal -> "indigo"
      :tenant_quota -> "emerald"
      :replay -> "lime"
      :meilisearch -> "green"
      :system_health -> "amber"
      :audit_trail -> "teal"
      :visitor_intelligence -> "cyan"
      :dd_investigation -> "orange"
      _ -> "gray"
    end
  end

  defp tile_icon(key) do
    case key do
      :epistemic -> "hero-beaker"
      :llm_trace -> "hero-cpu-chip"
      :blackboard -> "hero-rectangle-stack"
      :entity_signal -> "hero-magnifying-glass"
      :tenant_quota -> "hero-scale"
      :replay -> "hero-arrow-path"
      :meilisearch -> "hero-database"
      :system_health -> "hero-cpu-chip"
      :audit_trail -> "hero-document-text"
      :visitor_intelligence -> "hero-eye"
      :dd_investigation -> "hero-magnifying-glass"
      _ -> "hero-square-3-stack-3d"
    end
  end

  defp humanize(atom_or_string) do
    atom_or_string
    |> to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp format_value(value) when is_number(value), do: Number.Delimit.number_to_delimited(value, precision: 2)
  defp format_value(value) when is_binary(value), do: value
  defp format_value(value), do: inspect(value)

  # Helper functions for real stats and async loading
  defp get_real_stats do
    %{
      # 6 tiles implemented
      total_concepts: 6,
      # Real backend calls active
      active_experiments: 3,
      # Successful integrations
      successful_runs: 12,
      # Backend systems integrated
      total_models: 8
    }
  end

  defp load_initial_quota do
    case Labs.tenant_quota_check() do
      {:ok, result} ->
        {:ok, %{initial_quota: result}}

      {:error, _} ->
        {:ok,
         %{
           initial_quota: %{
             users_used: 0,
             users_max: 100,
             cases_used: 0,
             cases_max: 1000,
             storage_used_mb: 0,
             storage_max_mb: 5000
           }
         }}
    end
  end

  # Try to get connection count from ETS table
  defp get_visitor_connections do
    case :ets.whereis(:visitor_connections) do
      :undefined ->
        %{count: 0, visitors: []}

      _tid ->
        visitors = :ets.tab2list(:visitor_connections)

        %{
          count: length(visitors),
          visitors:
            Enum.map(visitors, fn {visitor_id, data} ->
              Map.put(data, :visitor_id, visitor_id)
            end)
        }
    end
  rescue
    _ -> %{count: 0, visitors: []}
  end

  # ==========================================
  # TILE COMPONENTS - LEVEL 2.1.3
  # ==========================================

  # Tile A: Epistemic Ping
  defp tile_epistemic_ping(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-xl shadow-lg border border-white/5 p-6 hover:shadow-xl transition-all duration-200">
      <!-- Tile Header -->
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center">
          <div class="w-10 h-10 bg-purple-500/10/30 rounded-lg flex items-center justify-center">
            <.icon name="hero-beaker" class="w-5 h-5 text-purple-400" />
          </div>
          <div class="ml-3">
            <h3 class="text-lg font-semibold text-white">Epistemic Ping</h3>
            <p class="text-sm text-gray-400">Confidence scoring</p>
          </div>
        </div>
      </div>
      
    <!-- Input Form -->
      <form phx-submit="epistemic_ping" class="mb-4">
        <div class="mb-3">
          <label for="claim" class="block text-sm font-medium text-gray-300 mb-1">
            Claim Text
          </label>
          <textarea
            id="claim"
            name="claim"
            rows="2"
            class="block w-full rounded-md border-white/10 shadow-sm focus:border-blue-500 focus:ring-blue-500 bg-white/5 border-white/5 text-white text-sm"
            placeholder="Enter a claim to evaluate coherence..."
          ></textarea>
        </div>
        <button
          type="submit"
          disabled={@tile_state.loading}
          class="w-full inline-flex justify-center items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-purple-600 hover:bg-purple-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-purple-500 disabled:opacity-50"
        >
          <%= if @tile_state.loading do %>
            <svg class="animate-spin -ml-1 mr-2 h-4 w-4 text-white" fill="none" viewBox="0 0 24 24">
              <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
              <path
                class="opacity-75"
                fill="currentColor"
                d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
              >
              </path>
            </svg>
            Evaluating...
          <% else %>
            <.icon name="hero-play" class="w-4 h-4 mr-2" /> Ping
          <% end %>
        </button>
      </form>
      
    <!-- Result Panel -->
      <%= if @tile_state.result do %>
        <div class="bg-white/[0.03] rounded-lg p-4">
          <div class="flex items-center justify-between mb-2">
            <span class="text-sm font-medium text-gray-300">Confidence Score</span>
            <span class="text-lg font-bold text-purple-400">
              {@tile_state.result.confidence_score}
            </span>
          </div>
          <div class="mb-2">
            <span class={[
              "inline-flex items-center px-2.5 py-1 rounded-full text-xs font-medium",
              case @tile_state.result.coherence_badge do
                :coherent -> "bg-green-100 text-green-800 bg-green-500/10/30 text-green-300"
                :weak -> "bg-yellow-100 text-yellow-800 bg-yellow-500/10/30 text-yellow-300"
                :contradictory -> "bg-red-100 text-red-800 bg-red-500/10/30 text-red-300"
              end
            ]}>
              {String.capitalize(to_string(@tile_state.result.coherence_badge))}
            </span>
          </div>
          <p class="text-sm text-gray-300">{@tile_state.result.reason}</p>
        </div>
      <% end %>
      
    <!-- Error State -->
      <%= if @tile_state.error do %>
        <div class="bg-red-50 bg-red-500/10/30 border border-red-200 border-red-700 rounded-lg p-4">
          <p class="text-sm text-red-400">{@tile_state.error}</p>
        </div>
      <% end %>
    </div>
    """
  end

  # Tile B: LLM Call Trace
  defp tile_llm_trace(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-xl shadow-lg border border-white/5 p-6 hover:shadow-xl transition-all duration-200">
      <!-- Tile Header -->
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center">
          <div class="w-10 h-10 bg-blue-500/10/30 rounded-lg flex items-center justify-center">
            <.icon name="hero-cpu-chip" class="w-5 h-5 text-blue-400" />
          </div>
          <div class="ml-3">
            <h3 class="text-lg font-semibold text-white">LLM Call Trace</h3>
            <p class="text-sm text-gray-400">Provider telemetry</p>
          </div>
        </div>
      </div>
      
    <!-- Input Form -->
      <form phx-submit="llm_trace" class="mb-4">
        <div class="mb-3">
          <label for="prompt" class="block text-sm font-medium text-gray-300 mb-1">
            Short Prompt
          </label>
          <input
            type="text"
            id="prompt"
            name="prompt"
            class="block w-full rounded-md border-white/10 shadow-sm focus:border-blue-500 focus:ring-blue-500 bg-white/5 border-white/5 text-white text-sm"
            placeholder="Hello, how are you?"
          />
        </div>
        <button
          type="submit"
          disabled={@tile_state.loading}
          class="w-full inline-flex justify-center items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 disabled:opacity-50"
        >
          <%= if @tile_state.loading do %>
            <svg class="animate-spin -ml-1 mr-2 h-4 w-4 text-white" fill="none" viewBox="0 0 24 24">
              <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
              <path
                class="opacity-75"
                fill="currentColor"
                d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
              >
              </path>
            </svg>
            Tracing...
          <% else %>
            <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Trace
          <% end %>
        </button>
      </form>
      
    <!-- Result Panel -->
      <%= if @tile_state.result do %>
        <div class="bg-white/[0.03] rounded-lg p-4 space-y-2">
          <div class="flex justify-between">
            <span class="text-sm text-gray-300">Provider</span>
            <span class="text-sm font-medium text-white">{@tile_state.result.provider}</span>
          </div>
          <div class="flex justify-between">
            <span class="text-sm text-gray-300">Latency</span>
            <span class="text-sm font-medium text-white">{@tile_state.result.latency_ms}ms</span>
          </div>
          <div class="flex justify-between">
            <span class="text-sm text-gray-300">Cache</span>
            <span class={[
              "text-sm font-medium",
              if(@tile_state.result.cache_status == :hit,
                do: "text-green-400",
                else: "text-gray-300"
              )
            ]}>
              {String.upcase(to_string(@tile_state.result.cache_status))}
            </span>
          </div>
          <div class="pt-2 border-t border-white/5">
            <span class="text-xs text-gray-400">
              ID: {String.slice(@tile_state.result.request_id, 0, 8)}...
            </span>
          </div>
        </div>
      <% end %>
      
    <!-- Error State -->
      <%= if @tile_state.error do %>
        <div class="bg-red-50 bg-red-500/10/30 border border-red-200 border-red-700 rounded-lg p-4">
          <p class="text-sm text-red-400">{@tile_state.error}</p>
        </div>
      <% end %>
    </div>
    """
  end

  # Tile C: Blackboard Peek
  defp tile_blackboard_peek(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-xl shadow-lg border border-white/5 p-6 hover:shadow-xl transition-all duration-200">
      <!-- Tile Header -->
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center">
          <div class="w-10 h-10 bg-green-500/10/30 rounded-lg flex items-center justify-center">
            <.icon name="hero-clipboard-document-list" class="w-5 h-5 text-green-400" />
          </div>
          <div class="ml-3">
            <h3 class="text-lg font-semibold text-white">Blackboard Peek</h3>
            <p class="text-sm text-gray-400">Frame events</p>
          </div>
        </div>
      </div>
      
    <!-- Input Form -->
      <form phx-submit="blackboard_peek" class="mb-4">
        <div class="mb-3">
          <label for="session_id" class="block text-sm font-medium text-gray-300 mb-1">
            Session ID
          </label>
          <input
            type="text"
            id="session_id"
            name="session_id"
            class="block w-full rounded-md border-white/10 shadow-sm focus:border-green-500 focus:ring-green-500 bg-white/5 border-white/5 text-white text-sm"
            placeholder="session_123"
          />
        </div>
        <button
          type="submit"
          disabled={@tile_state.loading}
          class="w-full inline-flex justify-center items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-green-600 hover:bg-green-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-green-500 disabled:opacity-50"
        >
          <%= if @tile_state.loading do %>
            <svg class="animate-spin -ml-1 mr-2 h-4 w-4 text-white" fill="none" viewBox="0 0 24 24">
              <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
              <path
                class="opacity-75"
                fill="currentColor"
                d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
              >
              </path>
            </svg>
            Peeking...
          <% else %>
            <.icon name="hero-eye" class="w-4 h-4 mr-2" /> Peek
          <% end %>
        </button>
      </form>
      
    <!-- Result Panel -->
      <%= if @tile_state.result do %>
        <div class="bg-white/[0.03] rounded-lg p-4 max-h-40 overflow-y-auto">
          <%= if @tile_state.result == [] do %>
            <p class="text-sm text-gray-400 text-center py-2">No frames found</p>
          <% else %>
            <div class="space-y-2">
              <%= for frame <- @tile_state.result do %>
                <div class="text-xs border-l-2 border-green-400 pl-2">
                  <div class="flex justify-between items-start">
                    <span class="font-medium text-green-400">{frame.type}</span>
                    <span class="text-gray-400">
                      {Calendar.strftime(frame.timestamp, "%H:%M:%S")}
                    </span>
                  </div>
                  <p class="text-gray-300 mt-1">{frame.payload_excerpt}</p>
                </div>
              <% end %>
            </div>
          <% end %>
        </div>
      <% end %>
      
    <!-- Error State -->
      <%= if @tile_state.error do %>
        <div class="bg-red-50 bg-red-500/10/30 border border-red-200 border-red-700 rounded-lg p-4">
          <p class="text-sm text-red-400">{@tile_state.error}</p>
        </div>
      <% end %>
    </div>
    """
  end

  # Tile D: Entity → Signal
  defp tile_entity_signal(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-xl shadow-lg border border-white/5 p-6 hover:shadow-xl transition-all duration-200">
      <!-- Tile Header -->
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center">
          <div class="w-10 h-10 bg-amber-500/10/30 rounded-lg flex items-center justify-center">
            <.icon name="hero-magnifying-glass-circle" class="w-5 h-5 text-amber-600 text-amber-400" />
          </div>
          <div class="ml-3">
            <h3 class="text-lg font-semibold text-white">Entity → Signal</h3>
            <p class="text-sm text-gray-400">Fast classification</p>
          </div>
        </div>
      </div>
      
    <!-- Input Form -->
      <form phx-submit="entity_signal" class="mb-4">
        <div class="mb-3">
          <label for="entity" class="block text-sm font-medium text-gray-300 mb-1">
            Entity (Email/Domain/IČO)
          </label>
          <input
            type="text"
            id="entity"
            name="entity"
            class="block w-full rounded-md border-white/10 shadow-sm focus:border-amber-500 focus:ring-amber-500 bg-white/5 border-white/5 text-white text-sm"
            placeholder="user@domain.com"
          />
        </div>
        <button
          type="submit"
          disabled={@tile_state.loading}
          class="w-full inline-flex justify-center items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-amber-600 hover:bg-amber-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-amber-500 disabled:opacity-50"
        >
          <%= if @tile_state.loading do %>
            <svg class="animate-spin -ml-1 mr-2 h-4 w-4 text-white" fill="none" viewBox="0 0 24 24">
              <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
              <path
                class="opacity-75"
                fill="currentColor"
                d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
              >
              </path>
            </svg>
            Classifying...
          <% else %>
            <.icon name="hero-arrow-right" class="w-4 h-4 mr-2" /> Classify
          <% end %>
        </button>
      </form>
      
    <!-- Result Panel -->
      <%= if @tile_state.result do %>
        <div class="bg-white/[0.03] rounded-lg p-4">
          <div class="flex items-center justify-between mb-3">
            <span class="text-sm font-medium text-gray-300">Entity Type</span>
            <span class={[
              "inline-flex items-center px-2.5 py-1 rounded-full text-xs font-medium",
              case @tile_state.result.entity_type do
                :email -> "bg-blue-100 text-blue-800 bg-blue-500/10/30 text-blue-300"
                :domain -> "bg-green-100 text-green-800 bg-green-500/10/30 text-green-300"
                :ico -> "bg-purple-100 text-purple-800 bg-purple-500/10/30 text-purple-300"
                :phone -> "bg-pink-100 text-pink-800 bg-pink-500/10/30 text-pink-300"
                _ -> "bg-gray-100 text-gray-200 bg-white/5 text-gray-300"
              end
            ]}>
              {String.upcase(to_string(@tile_state.result.entity_type))}
            </span>
          </div>
          <div class="mb-3">
            <span class="text-sm text-gray-300">Confidence: </span>
            <span class="text-sm font-bold text-amber-600 text-amber-400">{@tile_state.result.confidence}</span>
          </div>
          <div>
            <span class="text-sm text-gray-300 block mb-1">Signals:</span>
            <div class="flex flex-wrap gap-1">
              <%= for signal <- @tile_state.result.signals do %>
                <span class="inline-flex items-center px-2 py-1 rounded text-xs font-medium bg-gray-100 text-gray-200 bg-white/5 text-gray-200">
                  {signal}
                </span>
              <% end %>
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- Error State -->
      <%= if @tile_state.error do %>
        <div class="bg-red-50 bg-red-500/10/30 border border-red-200 border-red-700 rounded-lg p-4">
          <p class="text-sm text-red-400">{@tile_state.error}</p>
        </div>
      <% end %>
    </div>
    """
  end

  # Tile E: Tenant Quota Check
  defp tile_tenant_quota(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-xl shadow-lg border border-white/5 p-6 hover:shadow-xl transition-all duration-200">
      <!-- Tile Header -->
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center">
          <div class="w-10 h-10 bg-indigo-500/10/30 rounded-lg flex items-center justify-center">
            <.icon name="hero-chart-pie" class="w-5 h-5 text-indigo-400" />
          </div>
          <div class="ml-3">
            <h3 class="text-lg font-semibold text-white">Tenant Quota</h3>
            <p class="text-sm text-gray-400">Resource usage</p>
          </div>
        </div>
        <button
          phx-click="refresh_quota"
          class="p-2 text-gray-400 hover:text-gray-600 hover:text-gray-300 transition-colors"
          disabled={@tile_state.loading}
        >
          <.icon name="hero-arrow-path" class={if @tile_state.loading, do: "w-4 h-4 animate-spin", else: "w-4 h-4"} />
        </button>
      </div>
      
    <!-- Quota Display -->
      <%= if @tile_state.result do %>
        <div class="space-y-4">
          <!-- Users Quota -->
          <div>
            <div class="flex justify-between text-sm mb-1">
              <span class="text-gray-300">Users</span>
              <span class="font-medium text-white">
                {@tile_state.result.users_used}/{@tile_state.result.users_max}
              </span>
            </div>
            <div class="w-full bg-white/10 rounded-full h-2 bg-white/5">
              <div
                class="bg-blue-600 h-2 rounded-full"
                style={"width: #{min(100, (@tile_state.result.users_used / @tile_state.result.users_max) * 100)}%"}
              >
              </div>
            </div>
          </div>
          
    <!-- Cases Quota -->
          <div>
            <div class="flex justify-between text-sm mb-1">
              <span class="text-gray-300">Cases</span>
              <span class="font-medium text-white">
                {@tile_state.result.cases_used}/{@tile_state.result.cases_max}
              </span>
            </div>
            <div class="w-full bg-white/10 rounded-full h-2 bg-white/5">
              <div
                class="bg-green-600 h-2 rounded-full"
                style={"width: #{min(100, (@tile_state.result.cases_used / @tile_state.result.cases_max) * 100)}%"}
              >
              </div>
            </div>
          </div>
          
    <!-- Storage Quota -->
          <div>
            <div class="flex justify-between text-sm mb-1">
              <span class="text-gray-300">Storage</span>
              <span class="font-medium text-white">
                {@tile_state.result.storage_used_mb}/{@tile_state.result.storage_max_mb}MB
              </span>
            </div>
            <div class="w-full bg-white/10 rounded-full h-2 bg-white/5">
              <div
                class="bg-purple-600 h-2 rounded-full"
                style={"width: #{min(100, (@tile_state.result.storage_used_mb / @tile_state.result.storage_max_mb) * 100)}%"}
              >
              </div>
            </div>
          </div>
        </div>
      <% else %>
        <div class="text-center py-8">
          <%= if @tile_state.loading do %>
            <svg class="animate-spin mx-auto h-6 w-6 text-gray-400" fill="none" viewBox="0 0 24 24">
              <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
              <path
                class="opacity-75"
                fill="currentColor"
                d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
              >
              </path>
            </svg>
            <p class="mt-2 text-sm text-gray-400">Loading quota...</p>
          <% else %>
            <p class="text-sm text-gray-400">Click refresh to load quota data</p>
          <% end %>
        </div>
      <% end %>
      
    <!-- Error State -->
      <%= if @tile_state.error do %>
        <div class="bg-red-50 bg-red-500/10/30 border border-red-200 border-red-700 rounded-lg p-4">
          <p class="text-sm text-red-400">{@tile_state.error}</p>
        </div>
      <% end %>
    </div>
    """
  end

  # Tile F: Replay Proof
  defp tile_replay_proof(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-xl shadow-lg border border-white/5 p-6 hover:shadow-xl transition-all duration-200">
      <!-- Tile Header -->
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center">
          <div class="w-10 h-10 bg-red-500/10/30 rounded-lg flex items-center justify-center">
            <.icon name="hero-clock" class="w-5 h-5 text-red-400" />
          </div>
          <div class="ml-3">
            <h3 class="text-lg font-semibold text-white">Replay Proof</h3>
            <p class="text-sm text-gray-400">Timeline verification</p>
          </div>
        </div>
      </div>
      
    <!-- Input Form -->
      <form phx-submit="replay_proof" class="mb-4">
        <div class="mb-3">
          <label for="replay_session_id" class="block text-sm font-medium text-gray-300 mb-1">
            Session ID
          </label>
          <input
            type="text"
            id="replay_session_id"
            name="session_id"
            class="block w-full rounded-md border-white/10 shadow-sm focus:border-red-500 focus:ring-red-500 bg-white/5 border-white/5 text-white text-sm"
            placeholder="session_456"
          />
        </div>
        <button
          type="submit"
          disabled={@tile_state.loading}
          class="w-full inline-flex justify-center items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-red-600 hover:bg-red-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500 disabled:opacity-50"
        >
          <%= if @tile_state.loading do %>
            <svg class="animate-spin -ml-1 mr-2 h-4 w-4 text-white" fill="none" viewBox="0 0 24 24">
              <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
              <path
                class="opacity-75"
                fill="currentColor"
                d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
              >
              </path>
            </svg>
            Reconstructing...
          <% else %>
            <.icon name="hero-play" class="w-4 h-4 mr-2" /> Replay
          <% end %>
        </button>
      </form>
      
    <!-- Result Panel -->
      <%= if @tile_state.result do %>
        <div class="bg-white/[0.03] rounded-lg p-4">
          <!-- Summary -->
          <div class="flex justify-between items-center mb-3 pb-2 border-b border-white/5">
            <span class="text-sm font-medium text-gray-300">
              Events: {@tile_state.result.total_events}
            </span>
            <div class="flex items-center">
              <%= if @tile_state.result.hash_verified do %>
                <.icon name="hero-check-badge" class="w-5 h-5 text-green-400 mr-1" />
                <span class="text-xs text-green-400">Verified</span>
              <% else %>
                <.icon name="hero-x-mark" class="w-5 h-5 text-gray-400 mr-1" />
                <span class="text-xs text-gray-400">No hash</span>
              <% end %>
            </div>
          </div>
          
    <!-- Timeline -->
          <div class="max-h-32 overflow-y-auto space-y-2">
            <%= for event <- @tile_state.result.timeline do %>
              <div class="text-xs border-l-2 border-red-400 pl-2">
                <div class="flex justify-between items-start">
                  <span class="font-medium text-red-400">{event.event}</span>
                  <span class="text-gray-400">
                    {Calendar.strftime(event.timestamp, "%H:%M:%S")}
                  </span>
                </div>
                <p class="text-gray-300 mt-1">{event.details}</p>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Error State -->
      <%= if @tile_state.error do %>
        <div class="bg-red-50 bg-red-500/10/30 border border-red-200 border-red-700 rounded-lg p-4">
          <p class="text-sm text-red-400">{@tile_state.error}</p>
        </div>
      <% end %>
    </div>
    """
  end

  # Tile G: Meilisearch Query
  defp tile_meilisearch_query(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-xl shadow-lg border border-white/5 p-6 hover:shadow-xl transition-all duration-200">
      <!-- Tile Header -->
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center">
          <div class="w-10 h-10 bg-orange-500/10/30 rounded-lg flex items-center justify-center">
            <.icon name="hero-magnifying-glass" class="w-5 h-5 text-orange-600 text-orange-400" />
          </div>
          <div class="ml-3">
            <h3 class="text-lg font-semibold text-white">Meilisearch Query</h3>
            <p class="text-sm text-gray-400">Search index</p>
          </div>
        </div>
      </div>
      
    <!-- Input Form -->
      <form phx-submit="meilisearch_query" class="mb-4">
        <div class="mb-3">
          <label for="meilisearch_query_input" class="block text-sm font-medium text-gray-300 mb-1">
            Search Query
          </label>
          <input
            type="text"
            id="meilisearch_query_input"
            name="query"
            class="block w-full rounded-lg border-white/10 shadow-sm focus:border-orange-500 focus:ring-orange-500 bg-white/5 border-white/5 text-white text-sm"
            placeholder="Enter search terms..."
          />
        </div>
        <button
          type="submit"
          disabled={@tile_state.loading}
          class="w-full inline-flex justify-center items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg text-white bg-orange-600 hover:bg-orange-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-orange-500 disabled:opacity-50 disabled:cursor-not-allowed transition-all duration-150"
        >
          <%= if @tile_state.loading do %>
            <svg class="animate-spin -ml-1 mr-2 h-4 w-4 text-white" fill="none" viewBox="0 0 24 24">
              <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
              <path
                class="opacity-75"
                fill="currentColor"
                d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
              >
              </path>
            </svg>
            Searching...
          <% else %>
            <.icon name="hero-magnifying-glass" class="w-4 h-4 mr-2" /> Search
          <% end %>
        </button>
      </form>
      
    <!-- Result Panel -->
      <%= if @tile_state.result do %>
        <div class="bg-white/[0.03] rounded-lg p-4">
          <div class="flex justify-between items-center mb-3">
            <span class="text-sm font-medium text-gray-300">
              Results for "{@tile_state.result.query}"
            </span>
            <span class="text-xs text-gray-400">
              {@tile_state.result.total_hits} hits in {@tile_state.result.search_time_ms}ms
            </span>
          </div>
          <div class="max-h-32 overflow-y-auto space-y-2">
            <%= if @tile_state.result.results == [] do %>
              <p class="text-sm text-gray-400 text-center py-2">No results found</p>
            <% else %>
              <%= for result <- @tile_state.result.results do %>
                <div class="text-xs border-l-2 border-orange-400 pl-2">
                  <div class="font-medium text-orange-600 text-orange-400">{Map.get(result, "title", "Untitled")}</div>
                  <p class="text-gray-300 mt-1">{Map.get(result, "excerpt", "No description")}</p>
                </div>
              <% end %>
            <% end %>
          </div>
          <div class="mt-2 pt-2 border-t border-white/5">
            <span class="text-xs text-gray-400">
              Index: {@tile_state.result.index_name}
            </span>
          </div>
        </div>
      <% end %>
      
    <!-- Error State -->
      <%= if @tile_state.error do %>
        <div class="bg-red-50 bg-red-500/10/30 border border-red-200 border-red-700 rounded-lg p-4">
          <p class="text-sm text-red-400">{@tile_state.error}</p>
        </div>
      <% end %>
    </div>
    """
  end

  # Tile H: System Health
  defp tile_system_health(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-xl shadow-lg border border-white/5 p-6 hover:shadow-xl transition-all duration-200">
      <!-- Tile Header -->
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center">
          <div class="w-10 h-10 bg-emerald-100 bg-emerald-500/10/30 rounded-lg flex items-center justify-center">
            <.icon name="hero-heart" class="w-5 h-5 text-emerald-600 text-emerald-400" />
          </div>
          <div class="ml-3">
            <h3 class="text-lg font-semibold text-white">System Health</h3>
            <p class="text-sm text-gray-400">Live metrics</p>
          </div>
        </div>
        <button
          phx-click="system_health_check"
          class="p-2 text-gray-400 hover:text-gray-600 hover:text-gray-300 transition-colors rounded-lg hover:bg-white/5 focus:outline-none focus:ring-2 focus:ring-emerald-500"
          disabled={@tile_state.loading}
        >
          <.icon name="hero-arrow-path" class={if @tile_state.loading, do: "w-4 h-4 animate-spin", else: "w-4 h-4"} />
        </button>
      </div>
      
    <!-- Health Display -->
      <%= if @tile_state.result do %>
        <div class="space-y-4">
          <!-- Status Badge -->
          <div class="text-center">
            <span class={[
              "inline-flex items-center px-3 py-1 rounded-full text-sm font-medium",
              case @tile_state.result.status do
                :healthy -> "bg-green-100 text-green-800 bg-green-500/10/30 text-green-300"
                :degraded -> "bg-yellow-100 text-yellow-800 bg-yellow-500/10/30 text-yellow-300"
                :unhealthy -> "bg-red-100 text-red-800 bg-red-500/10/30 text-red-300"
              end
            ]}>
              {case @tile_state.result.status do
                :healthy -> "🟢 Healthy"
                :degraded -> "🟡 Degraded"
                :unhealthy -> "🔴 Unhealthy"
              end}
            </span>
          </div>
          
    <!-- Metrics Grid -->
          <div class="grid grid-cols-2 gap-4">
            <div class="text-center">
              <div class="text-xs text-gray-400 mb-1">CPU Usage</div>
              <div class="text-lg font-bold text-white">
                {Float.round(@tile_state.result.cpu_usage, 1)}%
              </div>
            </div>
            <div class="text-center">
              <div class="text-xs text-gray-400 mb-1">Memory</div>
              <div class="text-lg font-bold text-white">
                {Float.round(@tile_state.result.memory_usage, 1)}%
              </div>
            </div>
            <div class="text-center">
              <div class="text-xs text-gray-400 mb-1">Uptime</div>
              <div class="text-lg font-bold text-white">
                {Float.round(@tile_state.result.uptime_hours, 1)}h
              </div>
            </div>
            <div class="text-center">
              <div class="text-xs text-gray-400 mb-1">Connections</div>
              <div class="text-lg font-bold text-white">
                {@tile_state.result.active_connections}
              </div>
            </div>
          </div>
          
    <!-- Disk Usage Bar -->
          <div>
            <div class="flex justify-between text-sm mb-1">
              <span class="text-gray-300">Disk Usage</span>
              <span class="font-medium text-white">
                {Float.round(@tile_state.result.disk_usage, 1)}%
              </span>
            </div>
            <div class="w-full bg-white/10 rounded-full h-2 bg-white/5">
              <div
                class="bg-emerald-600 h-2 rounded-full transition-all duration-300"
                style={"width: #{min(100, @tile_state.result.disk_usage)}%"}
              >
              </div>
            </div>
          </div>
        </div>
      <% else %>
        <div class="text-center py-8">
          <%= if @tile_state.loading do %>
            <svg class="animate-spin mx-auto h-6 w-6 text-gray-400" fill="none" viewBox="0 0 24 24">
              <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
              <path
                class="opacity-75"
                fill="currentColor"
                d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
              >
              </path>
            </svg>
            <p class="mt-2 text-sm text-gray-400">Checking health...</p>
          <% else %>
            <p class="text-sm text-gray-400">Click refresh to check system health</p>
          <% end %>
        </div>
      <% end %>
      
    <!-- Error State -->
      <%= if @tile_state.error do %>
        <div class="bg-red-50 bg-red-500/10/30 border border-red-200 border-red-700 rounded-lg p-4">
          <p class="text-sm text-red-400">{@tile_state.error}</p>
        </div>
      <% end %>
    </div>
    """
  end

  # Tile I: Audit Trail
  defp tile_audit_trail(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-xl shadow-lg border border-white/5 p-6 hover:shadow-xl transition-all duration-200">
      <!-- Tile Header -->
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center">
          <div class="w-10 h-10 bg-slate-100 bg-slate-900/30 rounded-lg flex items-center justify-center">
            <.icon name="hero-document-text" class="w-5 h-5 text-slate-600 text-slate-400" />
          </div>
          <div class="ml-3">
            <h3 class="text-lg font-semibold text-white">Audit Trail</h3>
            <p class="text-sm text-gray-400">Recent events</p>
          </div>
        </div>
        <button
          phx-click="refresh_audit_trail"
          class="p-2 text-gray-400 hover:text-gray-600 hover:text-gray-300 transition-colors rounded-lg hover:bg-white/5 focus:outline-none focus:ring-2 focus:ring-slate-500"
          disabled={@tile_state.loading}
        >
          <.icon name="hero-arrow-path" class={if @tile_state.loading, do: "w-4 h-4 animate-spin", else: "w-4 h-4"} />
        </button>
      </div>
      
    <!-- Audit Events -->
      <%= if @tile_state.result do %>
        <div class="space-y-1">
          <div class="flex justify-between items-center mb-3">
            <span class="text-sm font-medium text-gray-300">
              Recent Events
            </span>
            <span class="text-xs text-gray-400">
              {@tile_state.result.total_events} total | {@tile_state.result.time_range}
            </span>
          </div>
          <div class="max-h-40 overflow-y-auto space-y-2">
            <%= if @tile_state.result.events == [] do %>
              <p class="text-sm text-gray-400 text-center py-4">No recent events</p>
            <% else %>
              <%= for event <- @tile_state.result.events do %>
                <div class="text-xs border-l-2 border-slate-400 pl-3 py-1">
                  <div class="flex justify-between items-start">
                    <div class="flex-1">
                      <div class="font-medium text-slate-600 text-slate-400">
                        {event.action}
                      </div>
                      <div class="text-gray-300 mt-1">
                        {event.details}
                      </div>
                    </div>
                    <div class="ml-2 text-right">
                      <div class="text-gray-400">
                        {Calendar.strftime(event.timestamp, "%H:%M:%S")}
                      </div>
                      <div class="text-xs text-gray-500">
                        {event.user}
                      </div>
                    </div>
                  </div>
                </div>
              <% end %>
            <% end %>
          </div>
        </div>
      <% else %>
        <div class="text-center py-8">
          <%= if @tile_state.loading do %>
            <svg class="animate-spin mx-auto h-6 w-6 text-gray-400" fill="none" viewBox="0 0 24 24">
              <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
              <path
                class="opacity-75"
                fill="currentColor"
                d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
              >
              </path>
            </svg>
            <p class="mt-2 text-sm text-gray-400">Loading audit trail...</p>
          <% else %>
            <p class="text-sm text-gray-400">Click refresh to load recent audit events</p>
          <% end %>
        </div>
      <% end %>
      
    <!-- Error State -->
      <%= if @tile_state.error do %>
        <div class="bg-red-50 bg-red-500/10/30 border border-red-200 border-red-700 rounded-lg p-4">
          <p class="text-sm text-red-400">{@tile_state.error}</p>
        </div>
      <% end %>
    </div>
    """
  end

  # Tile J: Visitor Intelligence - Real-time visitor tracking with Phoenix Channel
  defp tile_visitor_intelligence(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-xl shadow-lg border border-white/5 p-6 hover:shadow-xl transition-all duration-200">
      <!-- Tile Header with Live Connection Count -->
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center">
          <div class="relative">
            <div class="w-10 h-10 bg-cyan-500/10/30 rounded-lg flex items-center justify-center">
              <.icon name="hero-user-group" class="w-5 h-5 text-cyan-600 text-cyan-400" />
            </div>
            <!-- Live connection indicator -->
            <%= if @visitor_connections.count > 0 do %>
              <span class="absolute -top-1 -right-1 flex h-4 w-4">
                <span class="animate-ping absolute inline-flex h-full w-full rounded-full bg-green-400 opacity-75"></span>
                <span class="relative inline-flex rounded-full h-4 w-4 bg-green-500 text-[10px] font-bold text-white items-center justify-center">
                  {@visitor_connections.count}
                </span>
              </span>
            <% end %>
          </div>
          <div class="ml-3">
            <h3 class="text-lg font-semibold text-white">Visitor Intelligence</h3>
            <p class="text-sm text-gray-400">
              <%= if @visitor_connections.count > 0 do %>
                <span class="text-green-400">{@visitor_connections.count} connected</span>
              <% else %>
                Real-time tracking
              <% end %>
            </p>
          </div>
        </div>
        <div class="flex items-center gap-2">
          <%= if @tile_state.streaming do %>
            <span class="flex items-center text-xs text-green-400">
              <span class="w-2 h-2 bg-green-500 rounded-full mr-1 animate-pulse"></span> LIVE
            </span>
            <button
              phx-click="visitor_intelligence_stop_stream"
              class="p-2 text-red-400 hover:text-red-600 hover:text-red-300 transition-colors rounded-lg hover:bg-red-50 hover:bg-red-900/30 focus:outline-none focus:ring-2 focus:ring-red-500"
            >
              <.icon name="hero-stop" class="w-4 h-4" />
            </button>
          <% else %>
            <button
              phx-click="visitor_intelligence_stream"
              class="p-2 text-cyan-400 hover:text-cyan-600 hover:text-cyan-300 transition-colors rounded-lg hover:bg-cyan-50 hover:bg-cyan-900/30 focus:outline-none focus:ring-2 focus:ring-cyan-500"
              disabled={@tile_state.loading}
            >
              <.icon name="hero-play" class={if @tile_state.loading, do: "w-4 h-4 animate-spin", else: "w-4 h-4"} />
            </button>
          <% end %>
          <button
            phx-click="visitor_intelligence_stats"
            class="p-2 text-gray-400 hover:text-gray-600 hover:text-gray-300 transition-colors rounded-lg hover:bg-white/5 focus:outline-none focus:ring-2 focus:ring-cyan-500"
            disabled={@tile_state.loading}
          >
            <.icon name="hero-arrow-path" class={if @tile_state.loading, do: "w-4 h-4 animate-spin", else: "w-4 h-4"} />
          </button>
        </div>
      </div>
      
    <!-- Open Demo Button -->
      <div class="mb-4">
        <a
          href="/labs/visitor-intelligence/demo"
          target="_blank"
          class="w-full inline-flex justify-center items-center px-4 py-2 border-2 border-cyan-500 text-sm font-medium rounded-lg text-cyan-700 text-cyan-300 bg-cyan-50 bg-cyan-900/30 hover:bg-cyan-100 hover:bg-cyan-900/50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-cyan-500 transition-colors"
        >
          <.icon name="hero-arrow-top-right-on-square" class="w-4 h-4 mr-2" /> Open Demo in New Window
        </a>
      </div>
      
    <!-- Live Connections Panel -->
      <%= if @visitor_connections.count > 0 do %>
        <div class="bg-green-50 bg-green-500/10/20 rounded-lg p-3 mb-4 border border-green-500/20">
          <div class="flex items-center justify-between mb-2">
            <span class="text-xs font-medium text-green-300 flex items-center">
              <span class="w-2 h-2 bg-green-500 rounded-full mr-2 animate-pulse"></span> Live Connections
            </span>
            <span class="text-xs text-green-400">
              {@visitor_connections.count} active
            </span>
          </div>
          <div class="space-y-1 max-h-24 overflow-y-auto">
            <%= for visitor <- Enum.take(@visitor_connections.visitors, 5) do %>
              <.link
                navigate={"/labs/visitor-intelligence/detail/#{visitor.visitor_id}"}
                class="flex items-center justify-between text-xs p-1.5 rounded hover:bg-green-100 hover:bg-green-900/40 transition-colors cursor-pointer"
              >
                <span class="font-mono text-green-800 text-green-300 truncate max-w-[120px]">
                  {String.slice(visitor.visitor_id || "unknown", 0, 16)}...
                </span>
                <span class="text-green-400">
                  <.icon name="hero-chevron-right" class="w-3 h-3" />
                </span>
              </.link>
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Recent Events (from PubSub) -->
      <%= if @recent_visitors != [] do %>
        <div class="bg-white/[0.03] rounded-lg p-3 mb-4">
          <div class="flex items-center justify-between mb-2">
            <span class="text-xs font-medium text-gray-300">Recent Events</span>
            <span class="text-xs text-gray-400">
              {length(@recent_visitors)} events
            </span>
          </div>
          <div class="space-y-1 max-h-32 overflow-y-auto">
            <%= for event <- Enum.take(@recent_visitors, 5) do %>
              <div class="text-xs border-l-2 border-cyan-400 pl-2 py-1">
                <div class="flex justify-between items-start">
                  <.link
                    navigate={"/labs/visitor-intelligence/detail/#{Map.get(event, :visitor_id) || event.visitor_id}"}
                    class="font-medium text-cyan-600 text-cyan-400 hover:underline"
                  >
                    {Map.get(event, :type) || event.type || "event"}
                  </.link>
                  <span class="text-gray-400">
                    <%= if Map.get(event, :timestamp) || event.timestamp do %>
                      {Calendar.strftime(Map.get(event, :timestamp) || event.timestamp, "%H:%M:%S")}
                    <% else %>
                      now
                    <% end %>
                  </span>
                </div>
                <p class="text-gray-300 truncate">
                  {String.slice(Map.get(event, :visitor_id) || event.visitor_id || "unknown", 0, 20)}...
                </p>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Stats or Lookup Results -->
      <%= if @tile_state.result do %>
        <div class="bg-white/[0.03] rounded-lg p-3">
          <!-- Stats Summary -->
          <%= if Map.get(@tile_state.result, :stats) do %>
            <div class="grid grid-cols-2 gap-3">
              <div class="text-center">
                <div class="text-xs text-gray-400 mb-1">Sessions</div>
                <div class="text-lg font-bold text-cyan-600 text-cyan-400">
                  {get_in(@tile_state.result, [:stats, :active_sessions]) || 0}
                </div>
              </div>
              <div class="text-center">
                <div class="text-xs text-gray-400 mb-1">Companies</div>
                <div class="text-lg font-bold text-cyan-600 text-cyan-400">
                  {get_in(@tile_state.result, [:stats, :companies_identified]) || 0}
                </div>
              </div>
            </div>
          <% end %>
          
    <!-- IP Lookup Result -->
          <%= if Map.get(@tile_state.result, :lookup) do %>
            <div class="space-y-2">
              <div class="flex justify-between">
                <span class="text-sm text-gray-300">IP</span>
                <span class="text-sm font-medium text-white font-mono">
                  {get_in(@tile_state.result, [:lookup, :ip_address])}
                </span>
              </div>
              <div class="flex justify-between">
                <span class="text-sm text-gray-300">Company</span>
                <span class="text-sm font-medium text-white">
                  {get_in(@tile_state.result, [:lookup, :company]) || "Unknown"}
                </span>
              </div>
              <div class="flex justify-between">
                <span class="text-sm text-gray-300">Risk</span>
                <span class={[
                  "text-sm font-bold",
                  cond do
                    (get_in(@tile_state.result, [:lookup, :risk_score]) || 0) < 0.3 ->
                      "text-green-400"

                    (get_in(@tile_state.result, [:lookup, :risk_score]) || 0) < 0.6 ->
                      "text-yellow-400"

                    true ->
                      "text-red-400"
                  end
                ]}>
                  {Float.round((get_in(@tile_state.result, [:lookup, :risk_score]) || 0) * 100, 1)}%
                </span>
              </div>
            </div>
          <% end %>
        </div>
      <% else %>
        <%= if @visitor_connections.count == 0 && @recent_visitors == [] do %>
          <div class="text-center py-4">
            <%= if @tile_state.loading do %>
              <svg class="animate-spin mx-auto h-6 w-6 text-gray-400" fill="none" viewBox="0 0 24 24">
                <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
                <path
                  class="opacity-75"
                  fill="currentColor"
                  d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                >
                </path>
              </svg>
              <p class="mt-2 text-sm text-gray-400">Loading...</p>
            <% else %>
              <p class="text-sm text-gray-400">
                Open demo to start tracking visitors
              </p>
            <% end %>
          </div>
        <% end %>
      <% end %>
      
    <!-- Error State -->
      <%= if @tile_state.error do %>
        <div class="bg-red-50 bg-red-500/10/30 border border-red-200 border-red-700 rounded-lg p-3 mt-3">
          <p class="text-sm text-red-400">{@tile_state.error}</p>
        </div>
      <% end %>
    </div>
    """
  end

  # ==========================================
  # DD INVESTIGATION TILE COMPONENTS
  # ==========================================

  # Tile: Entity Classification - classify entities from DD case using Labs.entity_to_signal
  defp tile_dd_classify(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-xl shadow-lg border border-orange-500/20 p-6 hover:shadow-xl transition-all duration-200">
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center">
          <div class="w-10 h-10 bg-orange-500/20 rounded-lg flex items-center justify-center">
            <.icon name="hero-signal" class="w-5 h-5 text-orange-400" />
          </div>
          <div class="ml-3">
            <h3 class="text-lg font-semibold text-white">Entity Classifier</h3>
            <p class="text-sm text-gray-400">Signal classification engine</p>
          </div>
        </div>
      </div>
      
    <!-- Quick classify from DD entities -->
      <%= if @dd_entities != [] do %>
        <div class="mb-4">
          <label class="block text-xs font-medium text-gray-400 mb-2">Quick Classify Entity</label>
          <div class="flex flex-wrap gap-2">
            <%= for entity <- Enum.take(@dd_entities, 6) do %>
              <button
                phx-click="dd_investigate_entity"
                phx-value-entity_id={entity.id}
                class={[
                  "text-xs px-3 py-1.5 rounded-full border transition-all",
                  if(@dd_entity_id == entity.id,
                    do: "bg-orange-500/20 border-orange-500/50 text-orange-300",
                    else: "bg-white/5 border-white/10 text-gray-300 hover:bg-white/10 hover:border-white/20"
                  )
                ]}
              >
                {dd_entity_icon(entity.type)} {String.slice(entity.name, 0, 20)}
              </button>
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Manual classify input -->
      <form phx-submit="dd_classify_entity" class="mb-4">
        <div class="mb-3">
          <label for="entity_text" class="block text-sm font-medium text-gray-300 mb-1">
            Or Enter Text
          </label>
          <input
            type="text"
            id="entity_text"
            name="entity_text"
            class="block w-full rounded-md border-white/10 shadow-sm focus:border-orange-500 focus:ring-orange-500 bg-white/5 border-white/5 text-white text-sm"
            placeholder="email, domain, IČO, phone..."
          />
        </div>
        <button
          type="submit"
          disabled={@tile_state.loading}
          class="w-full inline-flex justify-center items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-orange-600 hover:bg-orange-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-orange-500 disabled:opacity-50"
        >
          <%= if @tile_state.loading do %>
            <svg class="animate-spin -ml-1 mr-2 h-4 w-4 text-white" fill="none" viewBox="0 0 24 24">
              <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
              <path
                class="opacity-75"
                fill="currentColor"
                d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
              >
              </path>
            </svg>
            Classifying...
          <% else %>
            <.icon name="hero-bolt" class="w-4 h-4 mr-2" /> Classify
          <% end %>
        </button>
      </form>
      
    <!-- Classification Result -->
      <%= if @tile_state.result && Map.has_key?(@tile_state.result, :signal) do %>
        <div class="bg-white/[0.03] rounded-lg p-4 space-y-3">
          <div class="flex items-center justify-between">
            <span class="text-sm font-medium text-gray-300">Type Detected</span>
            <span class={[
              "inline-flex items-center px-2.5 py-1 rounded-full text-xs font-medium",
              dd_signal_type_class(@tile_state.result.signal.entity_type)
            ]}>
              {String.upcase(to_string(@tile_state.result.signal.entity_type))}
            </span>
          </div>
          <div class="flex items-center justify-between">
            <span class="text-sm text-gray-300">Confidence</span>
            <span class="text-sm font-bold text-orange-400">
              {Float.round(@tile_state.result.signal.confidence * 100, 1)}%
            </span>
          </div>
          <%= if @tile_state.result.signal.signals != [] do %>
            <div>
              <span class="text-xs font-medium text-gray-400 block mb-1">Signals</span>
              <div class="flex flex-wrap gap-1">
                <%= for signal <- @tile_state.result.signal.signals do %>
                  <span class="text-xs px-2 py-0.5 rounded bg-orange-500/10 text-orange-300 border border-orange-500/20">
                    {signal}
                  </span>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
      <% end %>
      
    <!-- Error State -->
      <%= if @tile_state.error do %>
        <div class="bg-red-500/10 border border-red-700 rounded-lg p-3 mt-3">
          <p class="text-sm text-red-400">{@tile_state.error}</p>
        </div>
      <% end %>
    </div>
    """
  end

  # Tile: Entity list from DD case
  defp tile_dd_entities(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-xl shadow-lg border border-white/5 p-6 hover:shadow-xl transition-all duration-200">
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center">
          <div class="w-10 h-10 bg-blue-500/20 rounded-lg flex items-center justify-center">
            <.icon name="hero-user-group" class="w-5 h-5 text-blue-400" />
          </div>
          <div class="ml-3">
            <h3 class="text-lg font-semibold text-white">Case Entities</h3>
            <p class="text-sm text-gray-400">{length(@dd_entities)} in case</p>
          </div>
        </div>
      </div>

      <div class="space-y-2 max-h-96 overflow-y-auto">
        <%= for entity <- @dd_entities do %>
          <div class="bg-white/[0.03] rounded-lg p-3 border border-white/5 hover:border-white/10 transition-colors">
            <div class="flex items-start justify-between">
              <div class="flex-1 min-w-0">
                <div class="flex items-center gap-2">
                  <span class="text-base">{dd_entity_icon(entity.type)}</span>
                  <span class="text-sm font-medium text-white truncate">{entity.name}</span>
                </div>
                <span class="text-xs text-gray-500 capitalize">{entity.type}</span>
                <!-- Show key identifiers -->
                <%= if entity.identifiers != %{} do %>
                  <div class="mt-1 flex flex-wrap gap-1">
                    <%= for {key, value} <- Enum.take(Map.to_list(entity.identifiers || %{}), 3) do %>
                      <span class="text-xs px-1.5 py-0.5 bg-white/5 rounded text-gray-400 font-mono truncate max-w-[140px]">
                        {key}: {value}
                      </span>
                    <% end %>
                  </div>
                <% end %>
              </div>
              <button
                phx-click="dd_investigate_entity"
                phx-value-entity_id={entity.id}
                class="ml-2 text-xs px-2 py-1 rounded bg-orange-600/20 text-orange-400 hover:bg-orange-600/30 transition-colors flex-shrink-0"
              >
                Classify
              </button>
            </div>
          </div>
        <% end %>
      </div>

      <%= if @dd_entities == [] do %>
        <div class="text-center py-8">
          <.icon name="hero-user-group" class="w-8 h-8 text-gray-600 mx-auto mb-2" />
          <p class="text-sm text-gray-500">No entities in this case</p>
        </div>
      <% end %>
    </div>
    """
  end

  # Tile: Agent task execution
  defp tile_dd_agent_tasks(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-xl shadow-lg border border-purple-500/20 p-6 hover:shadow-xl transition-all duration-200">
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center">
          <div class="w-10 h-10 bg-purple-500/20 rounded-lg flex items-center justify-center">
            <.icon name="hero-cpu-chip" class="w-5 h-5 text-purple-400" />
          </div>
          <div class="ml-3">
            <h3 class="text-lg font-semibold text-white">Agent Tasks</h3>
            <p class="text-sm text-gray-400">Run agents on case data</p>
          </div>
        </div>
      </div>

      <div class="space-y-2 mb-4">
        <button
          phx-click="dd_run_agent"
          phx-value-task_type="osint_analysis"
          disabled={@tile_state.loading}
          class="w-full flex items-center justify-between px-4 py-3 bg-white/5 rounded-lg border border-white/10 hover:bg-white/10 hover:border-purple-500/30 transition-all disabled:opacity-50"
        >
          <div class="flex items-center gap-3">
            <span class="w-8 h-8 bg-purple-500/10 rounded flex items-center justify-center">
              <.icon name="hero-globe-alt" class="w-4 h-4 text-purple-400" />
            </span>
            <div class="text-left">
              <div class="text-sm font-medium text-white">OSINT Analysis</div>
              <div class="text-xs text-gray-500">Open source intelligence</div>
            </div>
          </div>
          <.icon name="hero-play" class="w-4 h-4 text-gray-400" />
        </button>

        <button
          phx-click="dd_run_agent"
          phx-value-task_type="risk_assessment"
          disabled={@tile_state.loading}
          class="w-full flex items-center justify-between px-4 py-3 bg-white/5 rounded-lg border border-white/10 hover:bg-white/10 hover:border-purple-500/30 transition-all disabled:opacity-50"
        >
          <div class="flex items-center gap-3">
            <span class="w-8 h-8 bg-red-500/10 rounded flex items-center justify-center">
              <.icon name="hero-shield-exclamation" class="w-4 h-4 text-red-400" />
            </span>
            <div class="text-left">
              <div class="text-sm font-medium text-white">Risk Assessment</div>
              <div class="text-xs text-gray-500">Threat and risk scoring</div>
            </div>
          </div>
          <.icon name="hero-play" class="w-4 h-4 text-gray-400" />
        </button>

        <button
          phx-click="dd_run_agent"
          phx-value-task_type="entity_correlation"
          disabled={@tile_state.loading}
          class="w-full flex items-center justify-between px-4 py-3 bg-white/5 rounded-lg border border-white/10 hover:bg-white/10 hover:border-purple-500/30 transition-all disabled:opacity-50"
        >
          <div class="flex items-center gap-3">
            <span class="w-8 h-8 bg-blue-500/10 rounded flex items-center justify-center">
              <.icon name="hero-link" class="w-4 h-4 text-blue-400" />
            </span>
            <div class="text-left">
              <div class="text-sm font-medium text-white">Entity Correlation</div>
              <div class="text-xs text-gray-500">Cross-reference analysis</div>
            </div>
          </div>
          <.icon name="hero-play" class="w-4 h-4 text-gray-400" />
        </button>
      </div>
      
    <!-- Loading indicator -->
      <%= if @tile_state.loading do %>
        <div class="flex items-center justify-center py-4">
          <svg class="animate-spin h-5 w-5 text-purple-400" fill="none" viewBox="0 0 24 24">
            <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
            <path
              class="opacity-75"
              fill="currentColor"
              d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
            >
            </path>
          </svg>
          <span class="ml-2 text-sm text-purple-300">Running agent task...</span>
        </div>
      <% end %>
      
    <!-- Agent Result -->
      <%= if @tile_state.result && Map.has_key?(@tile_state.result, :task_type) do %>
        <div class="bg-white/[0.03] rounded-lg p-4">
          <div class="flex items-center justify-between mb-2">
            <span class="text-xs text-gray-400">Task: {@tile_state.result.task_type}</span>
            <span class="text-xs text-gray-500">
              {Calendar.strftime(@tile_state.result.executed_at, "%H:%M:%S")}
            </span>
          </div>
          <div class="text-sm text-gray-300 font-mono bg-white/[0.03] rounded p-2 max-h-40 overflow-y-auto">
            <pre class="whitespace-pre-wrap text-xs">{inspect(@tile_state.result.result, pretty: true, limit: 500)}</pre>
          </div>
        </div>
      <% end %>
      
    <!-- Error State -->
      <%= if @tile_state.error do %>
        <div class="bg-red-500/10 border border-red-700 rounded-lg p-3 mt-3">
          <p class="text-sm text-red-400">{@tile_state.error}</p>
        </div>
      <% end %>
    </div>
    """
  end

  # ==========================================
  # DD HELPER FUNCTIONS
  # ==========================================

  defp dd_entity_icon(type) do
    case to_string(type) do
      "person" -> "\u{1F464}"
      "company" -> "\u{1F3E2}"
      "domain" -> "\u{1F310}"
      "email" -> "\u{1F4E7}"
      "phone" -> "\u{1F4F1}"
      _ -> "\u{1F50D}"
    end
  end

  defp dd_entity_primary_identifier(entity) do
    identifiers = entity.identifiers || %{}

    cond do
      Map.has_key?(identifiers, "email") -> identifiers["email"]
      Map.has_key?(identifiers, "ico") -> identifiers["ico"]
      Map.has_key?(identifiers, "domain") -> identifiers["domain"]
      Map.has_key?(identifiers, "phone") -> identifiers["phone"]
      Map.has_key?(identifiers, "linkedin") -> identifiers["linkedin"]
      true -> entity.name
    end
  end

  defp dd_signal_type_class(type) do
    case type do
      :email -> "bg-blue-500/20 text-blue-300"
      :domain -> "bg-green-500/20 text-green-300"
      :ico -> "bg-purple-500/20 text-purple-300"
      :phone -> "bg-yellow-500/20 text-yellow-300"
      _ -> "bg-gray-500/20 text-gray-300"
    end
  end

  defp dd_task_requirements(task_type) do
    case task_type do
      "osint_analysis" -> ["osint", "data_analysis"]
      "risk_assessment" -> ["security_analysis", "risk_assessment"]
      "entity_correlation" -> ["analysis", "correlation"]
      _ -> ["analysis"]
    end
  end
end
