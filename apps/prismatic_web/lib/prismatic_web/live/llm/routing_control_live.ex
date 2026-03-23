# TACH:PROPERTY_OK - LiveView UI module, not a pure function
defmodule PrismaticWeb.LLM.RoutingControlLive do
  @moduledoc """
  LLM Control Surface & Routing Inspector

  Poskytuje kompletní řízení LLM volání s trasováním rozhodnutí.

  ## Funkce:
  - Selector routeru/agentů s real-time selekce
  - Panel "decision trace" s přesnými pravidly rozhodnutí
  - Přepínač fallbacků pro error handling
  - Náhled kontextu/blackboardu s live aktualizacemi
  - Telemetry eventy [:prismatic, :llm, :route]

  ## UI komponenty:
  - Router/Agent selector dropdown s health statusem
  - Decision trace panel s timeline a reasoning
  - Fallback configuration switcher
  - Context/blackboard preview s JSON viewer
  - Request/response inspection tools

  ## Telemetry:
  Emituje eventy pro každou router operaci:
  - [:prismatic, :llm, :route, :start] - před routing decision
  - [:prismatic, :llm, :route, :stop] - po úspěšném routingu
  - [:prismatic, :llm, :route, :error] - při chybě routingu
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.AsyncResult
  alias Prismatic.LLM.ProviderRegistry
  alias Prismatic.LLM.Router

  require Logger

  @update_interval 2_000
  @default_model "gpt-4"

  # LiveView Lifecycle

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to LLM routing events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm:routing")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm:health")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:updates")

      # Schedule periodic provider health updates
      :timer.send_interval(@update_interval, self(), :refresh_providers)
    end

    socket =
      socket
      |> assign(:page_title, "LLM Control Surface")
      |> assign(:selected_router_strategy, :cost_optimized)
      |> assign(:selected_provider, :auto)
      |> assign(:fallback_enabled, true)
      |> assign(:fallback_providers, [:anthropic, :openai])
      |> assign(:prompt_text, "")
      |> assign(:decision_trace, [])
      |> assign(:context_preview, %{})
      |> assign(:blackboard_preview, %{})
      |> assign(:routing_result, AsyncResult.loading())
      |> assign(:provider_health, %{})
      |> assign(:available_strategies, [
        {:cost_optimized, "Cost Optimized - Balance cost vs capability"},
        {:performance, "Performance - Fastest response"},
        {:capability, "Capability - Best model for task"},
        {:load_balanced, "Load Balanced - Even distribution"},
        {:random, "Random - Testing mode"}
      ])

    socket =
      try do
        load_initial_data(socket)
      rescue
        e ->
          Logger.warning("RoutingControlLive mount data load failed: #{inspect(e)}")
          socket |> assign(:provider_health, %{}) |> assign(:context_preview, %{}) |> assign(:blackboard_preview, %{})
      end

    {:ok, socket}
  end

  # Event Handlers

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_prompt", %{"prompt" => prompt}, socket) do
    {:noreply, assign(socket, :prompt_text, prompt)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_strategy", %{"strategy" => strategy_str}, socket) do
    strategy = safe_to_routing_strategy_atom(strategy_str)

    socket =
      socket
      |> assign(:selected_router_strategy, strategy)
      |> add_decision_trace_entry("Strategy changed to #{strategy}")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_provider", %{"provider" => provider_str}, socket) do
    provider = safe_to_llm_provider_atom(provider_str)

    socket =
      socket
      |> assign(:selected_provider, provider)
      |> add_decision_trace_entry("Provider manually set to #{provider}")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_fallback", _params, socket) do
    current = socket.assigns.fallback_enabled

    socket =
      socket
      |> assign(:fallback_enabled, !current)
      |> add_decision_trace_entry("Fallback #{if current, do: "disabled", else: "enabled"}")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_fallback_providers", %{"providers" => provider_list}, socket) do
    providers = provider_list |> String.split(",") |> Enum.map(&String.to_existing_atom/1)

    socket =
      socket
      |> assign(:fallback_providers, providers)
      |> add_decision_trace_entry("Fallback providers set to #{inspect(providers)}")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_routing", _params, socket) do
    %{
      prompt_text: prompt,
      selected_router_strategy: strategy,
      selected_provider: provider,
      fallback_enabled: fallback,
      fallback_providers: fallback_providers
    } = socket.assigns

    if String.trim(prompt) == "" do
      socket = put_flash(socket, :error, "Zadejte prompt pro testování routingu")
      {:noreply, socket}
    else
      # Clear previous results
      socket =
        socket
        |> assign(:routing_result, AsyncResult.loading())
        |> assign(:decision_trace, [])
        |> clear_flash()

      # Execute routing asynchronously
      send(self(), {:execute_route_test, prompt, strategy, provider, fallback, fallback_providers})

      {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_trace", _params, socket) do
    {:noreply, assign(socket, :decision_trace, [])}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_context", _params, socket) do
    {:noreply, load_context_and_blackboard(socket)}
  end

  # Info handlers

  @impl true
  def handle_info(:refresh_providers, socket) do
    {:noreply, load_provider_health(socket)}
  end

  @impl true
  def handle_info({:execute_route_test, prompt, strategy, provider, fallback, fallback_providers}, socket) do
    # Emit telemetry start
    telemetry_start = System.monotonic_time()

    :telemetry.execute([:prismatic, :llm, :route, :start], %{system_time: telemetry_start}, %{
      strategy: strategy,
      provider: provider,
      fallback_enabled: fallback,
      prompt_length: String.length(prompt)
    })

    socket = add_decision_trace_entry(socket, "🚀 Starting routing decision process")

    # Build request
    request = %{
      messages: [%{role: :user, content: prompt}],
      model: @default_model,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      context: %{session_id: "control-surface-test"}
    }

    socket = add_decision_trace_entry(socket, "📦 Built request with #{length(request.messages)} message(s)")

    # Execute routing logic
    routing_opts = build_routing_options(provider, fallback, fallback_providers)

    case Router.route_request(request, routing_opts) do
      {:ok, selected_provider} ->
        telemetry_duration = System.monotonic_time() - telemetry_start

        # Emit success telemetry
        :telemetry.execute(
          [:prismatic, :llm, :route, :stop],
          %{
            duration: telemetry_duration
          },
          %{
            strategy: strategy,
            selected_provider: selected_provider,
            fallback_used: false
          }
        )

        # Get routing reasoning
        complexity = Router.estimate_complexity(request)
        {:ok, estimated_cost} = Router.estimate_cost(request, selected_provider)

        result = %{
          provider: selected_provider,
          strategy: strategy,
          complexity: complexity,
          estimated_cost: estimated_cost,
          reasoning: build_routing_reasoning(request, selected_provider, strategy),
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }

        socket =
          socket
          |> assign(:routing_result, AsyncResult.ok(result))
          |> add_decision_trace_entry("✅ Selected provider: #{selected_provider}")
          |> add_decision_trace_entry("💰 Estimated cost: $#{estimated_cost}")
          |> add_decision_trace_entry("🧠 Complexity: #{complexity}")

        {:noreply, socket}

      {:error, reason} ->
        telemetry_duration = System.monotonic_time() - telemetry_start

        # Emit error telemetry
        :telemetry.execute(
          [:prismatic, :llm, :route, :error],
          %{
            duration: telemetry_duration
          },
          %{
            strategy: strategy,
            error: reason,
            fallback_enabled: fallback
          }
        )

        # Try fallback if enabled
        socket =
          if fallback && !Enum.empty?(fallback_providers) do
            socket
            |> add_decision_trace_entry("⚠️ Primary routing failed: #{reason}")
            |> add_decision_trace_entry("🔄 Trying fallback providers: #{inspect(fallback_providers)}")
            |> try_fallback_providers(request, fallback_providers)
          else
            socket
            |> assign(:routing_result, AsyncResult.failed(socket.assigns.routing_result, reason))
            |> add_decision_trace_entry("❌ Routing failed: #{reason}")
          end

        {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:provider_health_update, health_data}, socket) do
    {:noreply, assign(socket, :provider_health, health_data)}
  end

  @impl true
  def handle_info({:blackboard_update, blackboard_data}, socket) do
    {:noreply, assign(socket, :blackboard_preview, blackboard_data)}
  end

  # Private functions

  defp load_initial_data(socket) do
    socket
    |> load_provider_health()
    |> load_context_and_blackboard()
  end

  defp load_provider_health(socket) do
    health_data =
      case ProviderRegistry.health_check_all() do
        {:ok, health} -> health
        _ -> %{}
      end

    assign(socket, :provider_health, health_data)
  end

  defp load_context_and_blackboard(socket) do
    # Load context preview
    context = %{
      session_count: get_active_sessions_count(),
      cache_size: get_context_cache_size(),
      last_updated: DateTime.truncate(DateTime.utc_now(), :second)
    }

    # Load blackboard preview (if available)
    blackboard = get_blackboard_preview()

    socket
    |> assign(:context_preview, context)
    |> assign(:blackboard_preview, blackboard)
  end

  defp build_routing_options(provider, fallback, fallback_providers) do
    base_opts = [strategy: :cost_optimized]

    opts =
      if provider == :auto do
        base_opts
      else
        Keyword.put(base_opts, :preferred_provider, provider)
      end

    if fallback do
      Keyword.put(opts, :fallback_providers, fallback_providers)
    else
      opts
    end
  end

  defp build_routing_reasoning(request, selected_provider, strategy) do
    complexity = Router.estimate_complexity(request)

    case strategy do
      :cost_optimized ->
        "Cost optimization selected #{selected_provider} for #{complexity} complexity request"

      :performance ->
        "Performance routing selected #{selected_provider} with lowest latency"

      :capability ->
        "Capability matching selected #{selected_provider} for required features"

      :load_balanced ->
        "Load balancing selected #{selected_provider} to distribute workload"

      :random ->
        "Random selection chose #{selected_provider} for testing"
    end
  end

  defp try_fallback_providers(socket, request, [provider | remaining_providers]) do
    case Router.route_request(request, strategy: :capability, preferred_provider: provider) do
      {:ok, selected_provider} ->
        result = %{
          provider: selected_provider,
          strategy: :fallback,
          complexity: Router.estimate_complexity(request),
          # Fallback cost handling
          estimated_cost: 0.0,
          reasoning: "Fallback routing succeeded with #{selected_provider}",
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }

        socket
        |> assign(:routing_result, AsyncResult.ok(result))
        |> add_decision_trace_entry("✅ Fallback succeeded with #{selected_provider}")

      {:error, _reason} ->
        socket = add_decision_trace_entry(socket, "❌ Fallback provider #{provider} failed")

        if Enum.empty?(remaining_providers) do
          socket
          |> assign(:routing_result, AsyncResult.failed(socket.assigns.routing_result, "All fallback providers failed"))
          |> add_decision_trace_entry("💥 All fallback options exhausted")
        else
          try_fallback_providers(socket, request, remaining_providers)
        end
    end
  end

  defp add_decision_trace_entry(socket, message) do
    entry = %{
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      message: message
    }

    # Keep last 20 entries
    trace = Enum.take([entry | socket.assigns.decision_trace], 20)
    assign(socket, :decision_trace, trace)
  end

  # Helper functions for data fetching

  defp get_active_sessions_count do
    # Real implementation would check registry
    :rand.uniform(25) + 5
  end

  defp get_context_cache_size do
    # Real implementation would check ETS tables
    "#{:rand.uniform(500) + 100}MB"
  end

  defp get_blackboard_preview do
    # Real implementation would fetch from blackboard
    if :rand.uniform(2) == 1 do
      %{
        active_agents: [:agent_1, :agent_2],
        tasks_queued: :rand.uniform(10),
        last_coordination:
          DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-:rand.uniform(300), :second)
      }
    else
      %{}
    end
  end

  defp format_provider_name(provider) do
    provider
    |> Atom.to_string()
    |> String.split("_")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp provider_health_class(health) do
    if Map.get(health, :healthy, false) do
      "text-green-500"
    else
      "text-red-500"
    end
  end

  defp provider_health_icon(health) do
    if Map.get(health, :healthy, false) do
      "✅"
    else
      "❌"
    end
  end

  defp complexity_color(:simple), do: "bg-green-500/10 text-green-300"
  defp complexity_color(:moderate), do: "bg-yellow-500/10 text-yellow-300"
  defp complexity_color(:complex), do: "bg-red-500/10 text-red-300"

  # Memory Safety: LLM routing atom whitelists
  @known_routing_strategies MapSet.new([
                              :round_robin,
                              :load_balanced,
                              :priority,
                              :failover,
                              :random,
                              :weighted,
                              :latency_based,
                              :cost_based,
                              :capability_based,
                              :hybrid,
                              :manual
                            ])

  @known_llm_providers MapSet.new([
                         :openai,
                         :anthropic,
                         :ollama,
                         :lmstudio,
                         :openrouter,
                         :azure,
                         :google,
                         :cohere,
                         :huggingface,
                         :replicate,
                         :together,
                         :perplexity,
                         :claude
                       ])

  defp safe_to_routing_strategy_atom(strategy_str) when is_binary(strategy_str) do
    strategy_atom = String.to_existing_atom(strategy_str)

    if MapSet.member?(@known_routing_strategies, strategy_atom) do
      strategy_atom
    else
      Logger.error("LLM Routing: Unknown routing strategy rejected",
        routing_strategy: strategy_str,
        error_id: "LLM_UNKNOWN_ROUTING_STRATEGY",
        fallback: :round_robin,
        action: "Add strategy to @known_routing_strategies whitelist if legitimate"
      )

      # Safe fallback
      :round_robin
    end
  rescue
    ArgumentError ->
      Logger.error("LLM Routing: Unknown routing strategy atom rejected: #{strategy_str}")
      :round_robin
  end

  defp safe_to_routing_strategy_atom(_), do: :round_robin

  defp safe_to_llm_provider_atom(provider_str) when is_binary(provider_str) do
    provider_atom = String.to_existing_atom(provider_str)

    if MapSet.member?(@known_llm_providers, provider_atom) do
      provider_atom
    else
      Logger.error("LLM Routing: Unknown LLM provider rejected",
        llm_provider: provider_str,
        error_id: "LLM_UNKNOWN_PROVIDER",
        fallback: :openai,
        action: "Add provider to @known_llm_providers whitelist if legitimate"
      )

      # Safe fallback
      :openai
    end
  rescue
    ArgumentError ->
      Logger.error("LLM Routing: Unknown LLM provider atom rejected: #{provider_str}")
      :openai
  end

  defp safe_to_llm_provider_atom(_), do: :openai
end
