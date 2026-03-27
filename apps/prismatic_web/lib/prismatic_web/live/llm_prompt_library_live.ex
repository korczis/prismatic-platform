# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticWeb.LlmPromptLibraryLive do
  @moduledoc """
  LLM Prompt Library LiveView - Browse, search, and execute prompts with real-time streaming.

  Features:
  - Browse 27k+ OSINT source-based prompts from Meilisearch
  - Search and filter prompts by category, country, type
  - Select LLM provider (OpenAI, Anthropic, Ollama, LM Studio)
  - Fill prompt variables/placeholders dynamically
  - Execute prompts with real-time streaming responses
  - Track usage, cost, and performance metrics
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias Prismatic.Storage.Meilisearch.Adapter, as: PrismaticStorageMeilisearch

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates (defensive)
      try do
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm_prompt_library")
      rescue
        _ -> :ok
      end
    end

    socket =
      socket
      |> assign(:page_title, "Prompt Library")
      |> assign(:loading, false)
      |> assign(:error, nil)
      # Search and filters
      |> assign(:search_query, "")
      |> assign(:selected_country, "all")
      |> assign(:selected_category, "all")
      |> assign(:prompts, [])
      |> assign(:total_prompts, 0)
      |> assign(:page, 1)
      |> assign(:per_page, 20)
      # Selected prompt
      |> assign(:selected_prompt, nil)
      |> assign(:prompt_variables, %{})
      |> assign(:rendered_prompt, "")
      # LLM provider settings
      |> assign(:selected_provider, "ollama")
      |> assign(:selected_model, "llama3")
      |> assign(:providers, get_available_providers())
      # Execution state
      |> assign(:executing, false)
      |> assign(:response, "")
      |> assign(:streaming, false)
      |> assign(:execution_stats, %{
        start_time: nil,
        end_time: nil,
        tokens_used: 0,
        cost: 0.0,
        duration_ms: 0
      })
      # UI state
      |> assign(:show_advanced, false)
      |> assign(:show_response_panel, false)

    {:ok, load_prompts(socket)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> assign(:page, 1)
      |> load_prompts()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_country", %{"country" => country}, socket) do
    socket =
      socket
      |> assign(:selected_country, country)
      |> assign(:page, 1)
      |> load_prompts()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_category", %{"category" => category}, socket) do
    socket =
      socket
      |> assign(:selected_category, category)
      |> assign(:page, 1)
      |> load_prompts()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_prompt", %{"id" => prompt_id}, socket) do
    prompt = Enum.find(socket.assigns.prompts, &(&1["id"] == prompt_id))

    socket =
      socket
      |> assign(:selected_prompt, prompt)
      |> assign(:prompt_variables, extract_variables(prompt))
      |> assign(:rendered_prompt, render_prompt_preview(prompt, %{}))
      |> assign(:show_response_panel, false)
      |> assign(:response, "")

    {:noreply, socket}
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("update_variable", %{"name" => name, "value" => value}, socket) do
    variables = Map.put(socket.assigns.prompt_variables, name, value)

    socket =
      socket
      |> assign(:prompt_variables, variables)
      |> assign(:rendered_prompt, render_prompt_preview(socket.assigns.selected_prompt, variables))

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_provider", %{"provider" => provider}, socket) do
    models = get_models_for_provider(provider)

    socket =
      socket
      |> assign(:selected_provider, provider)
      |> assign(:selected_model, List.first(models) || "")

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_model", %{"model" => model}, socket) do
    {:noreply, assign(socket, :selected_model, model)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_prompt", _params, socket) do
    if socket.assigns.selected_prompt && socket.assigns.selected_provider && socket.assigns.selected_model do
      socket =
        socket
        |> assign(:executing, true)
        |> assign(:streaming, true)
        |> assign(:response, "")
        |> assign(:show_response_panel, true)
        |> assign(:execution_stats, %{
          socket.assigns.execution_stats
          | start_time: DateTime.truncate(DateTime.utc_now(), :second)
        })

      # Start async execution
      send(self(), :execute_prompt_async)

      {:noreply, socket}
    else
      {:noreply, put_flash(socket, :error, "Please select a prompt, provider, and model")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_response", _params, socket) do
    socket =
      socket
      |> assign(:response, "")
      |> assign(:show_response_panel, false)
      |> assign(:executing, false)
      |> assign(:streaming, false)

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("page_change", %{"page" => page}, socket) do
    {page_num, _} = Integer.parse(page)

    socket =
      socket
      |> assign(:page, page_num)
      |> load_prompts()

    {:noreply, socket}
  end

  @impl true
  def handle_info(:execute_prompt_async, socket) do
    # Execute the prompt with the selected provider
    rendered_prompt = socket.assigns.rendered_prompt
    provider = socket.assigns.selected_provider
    model = socket.assigns.selected_model

    # Simulate streaming response (replace with actual LLM provider call)
    Task.async(fn ->
      simulate_streaming_response(rendered_prompt, provider, model)
    end)

    {:noreply, socket}
  end

  # Handle standard stream chunk
  def handle_info({_ref, {:stream_chunk, chunk}}, socket) do
    socket = update(socket, :response, &(&1 <> chunk))
    {:noreply, socket}
  end

  # Handle standard stream complete
  def handle_info({_ref, :stream_complete}, socket) do
    complete_stream(socket)
  end

  # Handle nested reference stream complete (the problematic case)
  def handle_info({_outer_ref, {_inner_ref, :stream_complete}}, socket) do
    complete_stream(socket)
  end

  # Handle stream errors
  def handle_info({_ref, {:error, reason}}, socket) do
    Logger.warning("LLM stream error: #{inspect(reason)}")

    socket =
      socket
      |> assign(:executing, false)
      |> assign(:streaming, false)
      |> put_flash(:error, "Stream error: #{inspect(reason)}")

    {:noreply, socket}
  end

  # Handle process down
  def handle_info({:DOWN, _ref, :process, _pid, reason}, socket) do
    Logger.debug("LLM process down: #{inspect(reason)}")

    socket =
      socket
      |> assign(:executing, false)
      |> assign(:streaming, false)

    {:noreply, socket}
  end

  # Handle stream timeout
  def handle_info({:stream_timeout, _ref}, socket) do
    Logger.warning("LLM stream timeout")

    socket =
      socket
      |> assign(:executing, false)
      |> assign(:streaming, false)
      |> put_flash(:error, "Stream timeout - please try again")

    {:noreply, socket}
  end

  # Catch-all for unknown messages to prevent crashes
  def handle_info(unknown_msg, socket) do
    Logger.warning("LLM LiveView received unknown message: #{inspect(unknown_msg, limit: 200)}")

    # Emit telemetry for monitoring
    :telemetry.execute([:llm, :stream, :unknown], %{count: 1}, %{
      message: inspect(unknown_msg, limit: 200),
      module: __MODULE__
    })

    {:noreply, socket}
  end

  # Helper function to complete stream
  defp complete_stream(socket) do
    end_time = DateTime.truncate(DateTime.utc_now(), :second)
    start_time = socket.assigns.execution_stats.start_time
    duration_ms = if start_time, do: DateTime.diff(end_time, start_time, :millisecond), else: 0

    # Calculate tokens and cost (simplified)
    tokens_used = estimate_tokens(socket.assigns.response)
    cost = calculate_cost(tokens_used, socket.assigns.selected_provider)

    socket =
      socket
      |> assign(:executing, false)
      |> assign(:streaming, false)
      |> update(
        :execution_stats,
        &Map.merge(&1, %{
          end_time: end_time,
          duration_ms: duration_ms,
          tokens_used: tokens_used,
          cost: cost
        })
      )

    # Emit telemetry
    :telemetry.execute(
      [:llm, :stream, :complete],
      %{
        duration_ms: duration_ms,
        tokens_used: tokens_used,
        cost: cost
      },
      %{
        provider: socket.assigns.selected_provider,
        model: socket.assigns.selected_model
      }
    )

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <!-- Header -->
      <div class="bg-white/[0.03] shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-white">
                🎯 Prompt Library
              </h1>
              <p class="mt-2 text-sm text-gray-400">
                Browse and execute {@total_prompts} OSINT-based prompts with real-time streaming
              </p>
            </div>
            <div class="flex items-center space-x-4">
              <!-- Provider Selection -->
              <select
                phx-change="select_provider"
                name="provider"
                class="px-4 py-2 border border-white/10 rounded-lg bg-white/[0.03] text-white"
              >
                <option value="ollama" selected={@selected_provider == "ollama"}>🦙 Ollama</option>
                <option value="openai" selected={@selected_provider == "openai"}>🤖 OpenAI</option>
                <option value="anthropic" selected={@selected_provider == "anthropic"}>
                  🧠 Anthropic
                </option>
                <option value="lmstudio" selected={@selected_provider == "lmstudio"}>
                  💻 LM Studio
                </option>
              </select>
              
    <!-- Model Selection -->
              <select
                phx-change="select_model"
                name="model"
                class="px-4 py-2 border border-white/10 rounded-lg bg-white/[0.03] text-white"
              >
                <%= for model <- get_models_for_provider(@selected_provider) do %>
                  <option value={model} selected={@selected_model == model}>{model}</option>
                <% end %>
              </select>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <!-- Left Panel: Prompt Browser -->
          <div class="lg:col-span-1 space-y-6">
            <!-- Search and Filters -->
            <div class="bg-white/[0.03] rounded-lg shadow p-6">
              <h2 class="text-lg font-semibold text-white mb-4">
                🔍 Search & Filter
              </h2>
              
    <!-- Search Input -->
              <div class="mb-4">
                <input
                  type="text"
                  phx-change="search"
                  phx-debounce="300"
                  name="query"
                  value={@search_query}
                  placeholder="Search prompts..."
                  class="w-full px-4 py-2 border border-white/10 rounded-lg bg-white/[0.03] text-white"
                />
              </div>
              
    <!-- Country Filter -->
              <div class="mb-4">
                <label class="block text-sm font-medium text-gray-300 mb-2">
                  Country
                </label>
                <select
                  phx-change="filter_country"
                  name="country"
                  class="w-full px-4 py-2 border border-white/10 rounded-lg bg-white/[0.03] text-white"
                >
                  <option value="all">All Countries</option>
                  <%= for country <- get_countries() do %>
                    <option value={country} selected={@selected_country == country}>{country}</option>
                  <% end %>
                </select>
              </div>
              
    <!-- Category Filter -->
              <div>
                <label class="block text-sm font-medium text-gray-300 mb-2">
                  Category
                </label>
                <select
                  phx-change="filter_category"
                  name="category"
                  class="w-full px-4 py-2 border border-white/10 rounded-lg bg-white/[0.03] text-white"
                >
                  <option value="all">All Categories</option>
                  <%= for category <- get_categories() do %>
                    <option value={category} selected={@selected_category == category}>
                      {category}
                    </option>
                  <% end %>
                </select>
              </div>
            </div>
            
    <!-- Prompt List -->
            <div class="bg-white/[0.03] rounded-lg shadow overflow-hidden">
              <div class="p-4 border-b border-white/5">
                <h3 class="font-semibold text-white">
                  Available Prompts ({@total_prompts})
                </h3>
              </div>
              <div class="max-h-[600px] overflow-y-auto">
                <%= for prompt <- @prompts do %>
                  <button
                    phx-click="select_prompt"
                    phx-value-id={prompt["id"]}
                    class={[
                      "w-full text-left p-4 border-b border-white/5 hover:bg-white/5 transition-colors",
                      @selected_prompt && @selected_prompt["id"] == prompt["id"] &&
                        "bg-blue-50 bg-blue-500/20"
                    ]}
                  >
                    <div class="font-medium text-white text-sm">
                      {prompt["source_name"]}
                    </div>
                    <div class="text-xs text-gray-400 mt-1">
                      {prompt["country_code"]} • {prompt["category_name"] ||
                        "Category #{prompt["category_id"]}"}
                    </div>
                  </button>
                <% end %>
              </div>
              
    <!-- Pagination -->
              <%= if @total_prompts > @per_page do %>
                <div class="p-4 border-t border-white/5 flex justify-between items-center">
                  <button
                    phx-click="page_change"
                    phx-value-page={@page - 1}
                    disabled={@page == 1}
                    class="px-4 py-2 text-sm font-medium text-gray-300 bg-white/[0.03] border border-white/10 rounded-lg hover:bg-white/5 disabled:opacity-50 disabled:cursor-not-allowed"
                  >
                    Previous
                  </button>
                  <span class="text-sm text-gray-400">
                    Page {@page} of {ceil(@total_prompts / @per_page)}
                  </span>
                  <button
                    phx-click="page_change"
                    phx-value-page={@page + 1}
                    disabled={@page >= ceil(@total_prompts / @per_page)}
                    class="px-4 py-2 text-sm font-medium text-gray-300 bg-white/[0.03] border border-white/10 rounded-lg hover:bg-white/5 disabled:opacity-50 disabled:cursor-not-allowed"
                  >
                    Next
                  </button>
                </div>
              <% end %>
            </div>
          </div>
          
    <!-- Center & Right Panel: Prompt Editor and Response -->
          <div class="lg:col-span-2 space-y-6">
            <%= if @selected_prompt do %>
              <!-- Prompt Details -->
              <div class="bg-white/[0.03] rounded-lg shadow p-6">
                <h2 class="text-lg font-semibold text-white mb-4">
                  📝 Selected Prompt
                </h2>
                <div class="space-y-4">
                  <div>
                    <h3 class="font-medium text-white">
                      {@selected_prompt["source_name"]}
                    </h3>
                    <p class="text-sm text-gray-400 mt-1">
                      {@selected_prompt["country_name"]} • {@selected_prompt["category_name"] ||
                        "Category #{@selected_prompt["category_id"]}"}
                    </p>
                  </div>
                  
    <!-- Variable Inputs -->
                  <%= if map_size(@prompt_variables) > 0 do %>
                    <div class="border-t border-white/5 pt-4">
                      <h4 class="text-sm font-medium text-gray-300 mb-3">
                        Variables
                      </h4>
                      <%= for {var_name, var_value} <- @prompt_variables do %>
                        <div class="mb-3">
                          <label class="block text-sm font-medium text-gray-300 mb-1">
                            {var_name}
                          </label>
                          <input
                            type="text"
                            phx-change="update_variable"
                            phx-debounce="300"
                            name="name"
                            value={var_name}
                            class="hidden"
                          />
                          <input
                            type="text"
                            phx-change="update_variable"
                            phx-debounce="300"
                            name="value"
                            value={var_value}
                            placeholder={"Enter " <> var_name}
                            class="w-full px-4 py-2 border border-white/10 rounded-lg bg-white/[0.03] text-white"
                          />
                        </div>
                      <% end %>
                    </div>
                  <% end %>
                  
    <!-- Rendered Prompt Preview -->
                  <div class="border-t border-white/5 pt-4">
                    <h4 class="text-sm font-medium text-gray-300 mb-2">
                      Preview
                    </h4>
                    <div class="bg-gray-950 rounded-lg p-4 font-mono text-sm text-gray-200 whitespace-pre-wrap">
                      {@rendered_prompt}
                    </div>
                  </div>
                  
    <!-- Execute Button -->
                  <div class="border-t border-white/5 pt-4">
                    <button
                      phx-click="execute_prompt"
                      disabled={@executing}
                      class="w-full px-6 py-3 bg-blue-600 hover:bg-blue-700 text-white font-medium rounded-lg transition-colors disabled:opacity-50 disabled:cursor-not-allowed"
                    >
                      <%= if @executing do %>
                        <span class="flex items-center justify-center">
                          <svg
                            class="animate-spin -ml-1 mr-3 h-5 w-5 text-white"
                            xmlns="http://www.w3.org/2000/svg"
                            fill="none"
                            viewBox="0 0 24 24"
                          >
                            <circle
                              class="opacity-25"
                              cx="12"
                              cy="12"
                              r="10"
                              stroke="currentColor"
                              stroke-width="4"
                            >
                            </circle>
                            <path
                              class="opacity-75"
                              fill="currentColor"
                              d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                            >
                            </path>
                          </svg>
                          Executing...
                        </span>
                      <% else %>
                        🚀 Execute Prompt
                      <% end %>
                    </button>
                  </div>
                </div>
              </div>
              
    <!-- Response Panel -->
              <%= if @show_response_panel do %>
                <div class="bg-white/[0.03] rounded-lg shadow p-6">
                  <div class="flex items-center justify-between mb-4">
                    <h2 class="text-lg font-semibold text-white">
                      💬 Response
                    </h2>
                    <button
                      phx-click="clear_response"
                      class="px-4 py-2 text-sm font-medium text-gray-300 hover:bg-white/5 rounded-lg"
                    >
                      Clear
                    </button>
                  </div>
                  
    <!-- Response Content -->
                  <div class="bg-gray-950 rounded-lg p-4 min-h-[200px] max-h-[600px] overflow-y-auto">
                    <%= if @streaming do %>
                      <div class="flex items-center text-blue-400 mb-2">
                        <svg
                          class="animate-spin h-4 w-4 mr-2"
                          xmlns="http://www.w3.org/2000/svg"
                          fill="none"
                          viewBox="0 0 24 24"
                        >
                          <circle
                            class="opacity-25"
                            cx="12"
                            cy="12"
                            r="10"
                            stroke="currentColor"
                            stroke-width="4"
                          >
                          </circle>
                          <path
                            class="opacity-75"
                            fill="currentColor"
                            d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                          >
                          </path>
                        </svg>
                        <span class="text-sm">Streaming response...</span>
                      </div>
                    <% end %>
                    <div class="prose prose-invert max-w-none">
                      {@response}
                    </div>
                  </div>
                  
    <!-- Execution Stats -->
                  <%= if @execution_stats.end_time do %>
                    <div class="mt-4 grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4 pt-4 border-t border-white/5">
                      <div>
                        <div class="text-xs text-gray-400">Duration</div>
                        <div class="text-sm font-medium text-white">
                          {@execution_stats.duration_ms}ms
                        </div>
                      </div>
                      <div>
                        <div class="text-xs text-gray-400">Tokens</div>
                        <div class="text-sm font-medium text-white">
                          {@execution_stats.tokens_used}
                        </div>
                      </div>
                      <div>
                        <div class="text-xs text-gray-400">Cost</div>
                        <div class="text-sm font-medium text-white">
                          ${Float.round(@execution_stats.cost, 4)}
                        </div>
                      </div>
                      <div>
                        <div class="text-xs text-gray-400">Provider</div>
                        <div class="text-sm font-medium text-white">
                          {String.capitalize(@selected_provider)}
                        </div>
                      </div>
                    </div>
                  <% end %>
                </div>
              <% end %>
            <% else %>
              <!-- No Prompt Selected -->
              <div class="bg-white/[0.03] rounded-lg shadow p-12 text-center">
                <div class="text-gray-400 text-gray-500 mb-4">
                  <svg class="mx-auto h-16 w-16" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                    />
                  </svg>
                </div>
                <h3 class="text-lg font-medium text-white mb-2">
                  No Prompt Selected
                </h3>
                <p class="text-gray-400">
                  Select a prompt from the list to get started
                </p>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private Functions

  defp load_prompts(socket) do
    query_params = build_query_params(socket)

    case search_meilisearch(query_params) do
      {:ok, results} ->
        hits = results["hits"] || []
        total = results["estimatedTotalHits"] || length(hits)

        if hits == [] do
          load_fallback_prompts(socket)
        else
          socket
          |> assign(:prompts, hits)
          |> assign(:total_prompts, total)
          |> assign(:loading, false)
        end

      {:error, reason} ->
        Logger.warning("[LlmPromptLibrary] Meilisearch load failed: #{inspect(reason)}, using fallback")
        load_fallback_prompts(socket)
    end
  end

  defp load_fallback_prompts(socket) do
    # Try PromptLibraryContext first (also uses Meilisearch but different index)
    context_prompts =
      try do
        PrismaticWeb.Contexts.PromptLibraryContext.list_prompts(limit: socket.assigns.per_page)
      rescue
        _ -> []
      end

    prompts =
      if context_prompts == [] do
        # Final fallback: built-in demo prompts (no external dependency)
        builtin_demo_prompts()
      else
        Enum.map(context_prompts, fn p ->
          %{
            "id" => Map.get(p, :id, ""),
            "title" => Map.get(p, :title, "Untitled"),
            "description" => Map.get(p, :description, ""),
            "category" => Map.get(p, :category, "general"),
            "content" => Map.get(p, :content, ""),
            "tags" => Map.get(p, :tags, []),
            "prompt_type" => Map.get(p, :prompt_type, "system"),
            "complexity" => Map.get(p, :complexity, "basic")
          }
        end)
      end

    socket
    |> assign(:prompts, prompts)
    |> assign(:total_prompts, length(prompts))
    |> assign(:loading, false)
  end

  defp builtin_demo_prompts do
    [
      %{
        "id" => "system-intelligence-persona",
        "title" => "System Intelligence Persona",
        "description" =>
          "Advanced system prompt for AI-powered intelligence analysis with structured reasoning and evidence-based conclusions.",
        "category" => "system",
        "content" =>
          "You are an expert intelligence analyst. Analyze the provided information using structured analytical techniques. Present findings with confidence levels and supporting evidence.",
        "tags" => ["system", "intelligence", "analysis"],
        "prompt_type" => "system",
        "complexity" => "advanced"
      },
      %{
        "id" => "osint-signal-synthesis",
        "title" => "OSINT Signal Synthesis",
        "description" =>
          "Multi-source OSINT signal correlation and synthesis for threat intelligence and due diligence.",
        "category" => "osint",
        "content" =>
          "Analyze the following OSINT signals from multiple sources. Correlate findings, identify patterns, assess reliability of each source, and produce a synthesized intelligence brief with confidence ratings.",
        "tags" => ["osint", "intelligence", "correlation"],
        "prompt_type" => "template",
        "complexity" => "advanced"
      },
      %{
        "id" => "due-diligence-entity-profile",
        "title" => "Due Diligence Entity Profile",
        "description" =>
          "Comprehensive entity profiling for M&A due diligence with risk assessment and red flag detection.",
        "category" => "investigation",
        "content" =>
          "Create a comprehensive due diligence profile for {{entity_name}}. Include: ownership structure, financial indicators, legal history, regulatory compliance, media presence, and risk assessment with red flag indicators.",
        "tags" => ["dd", "investigation", "risk", "compliance"],
        "prompt_type" => "template",
        "complexity" => "advanced"
      },
      %{
        "id" => "code-review-security",
        "title" => "Security-Focused Code Review",
        "description" =>
          "Systematic security review of code changes with OWASP Top 10 and Elixir-specific vulnerability detection.",
        "category" => "development",
        "content" =>
          "Review the following code for security vulnerabilities. Check for: SQL injection, XSS, CSRF, insecure deserialization, broken authentication, sensitive data exposure, and Elixir-specific issues (atom exhaustion, unsafe binary_to_term, bare rescue).",
        "tags" => ["security", "code-review", "owasp"],
        "prompt_type" => "template",
        "complexity" => "intermediate"
      },
      %{
        "id" => "threat-hunting-playbook",
        "title" => "Advanced Threat Hunting",
        "description" =>
          "Structured threat hunting methodology with hypothesis-driven investigation and IOC correlation.",
        "category" => "investigation",
        "content" =>
          "Execute a threat hunting investigation for {{threat_type}}. Follow the hypothesis-driven approach: 1) Form hypothesis based on threat intelligence, 2) Collect and analyze relevant data, 3) Test hypothesis against evidence, 4) Document findings and IOCs, 5) Recommend mitigations.",
        "tags" => ["threat-hunting", "security", "investigation"],
        "prompt_type" => "template",
        "complexity" => "advanced"
      },
      %{
        "id" => "social-media-collection",
        "title" => "Social Media OSINT Collection",
        "description" =>
          "Systematic social media intelligence collection with platform-specific techniques and ethical guidelines.",
        "category" => "osint",
        "content" =>
          "Conduct social media OSINT collection for {{target}}. Cover: LinkedIn professional profile, Twitter/X activity patterns, Facebook public data, GitHub repositories and contributions. Apply ethical collection guidelines and document all sources.",
        "tags" => ["osint", "social-media", "collection"],
        "prompt_type" => "template",
        "complexity" => "intermediate"
      }
    ]
  end

  defp build_query_params(socket) do
    filters = []

    filters =
      if socket.assigns.selected_country == "all" do
        filters
      else
        ["country_code = \"#{socket.assigns.selected_country}\"" | filters]
      end

    filters =
      if socket.assigns.selected_category == "all" do
        filters
      else
        ["category_id = \"#{socket.assigns.selected_category}\"" | filters]
      end

    filter_string = if filters != [], do: Enum.join(filters, " AND ")

    %{
      q: socket.assigns.search_query,
      filter: filter_string,
      limit: socket.assigns.per_page,
      offset: (socket.assigns.page - 1) * socket.assigns.per_page
    }
  end

  defp search_meilisearch(params) do
    config = Application.get_env(:prismatic, :meilisearch, [])

    adapter =
      PrismaticStorageMeilisearch.new(
        host: Keyword.get(config, :host, "http://localhost:7700"),
        api_key: Keyword.get(config, :api_key),
        index_name: "prompt_library"
      )

    PrismaticStorageMeilisearch.search(adapter, params.q || "",
      limit: params.limit,
      offset: params.offset,
      filter: params.filter
    )
  rescue
    e ->
      Logger.warning("[LlmPromptLibrary] Meilisearch unavailable: #{inspect(e)}")
      {:error, :meilisearch_unavailable}
  end

  defp extract_variables(prompt) do
    # Extract {{variable}} placeholders from prompt content
    content = prompt["content"] || ""
    regex = ~r/\{\{(\w+)\}\}/

    regex
    |> Regex.scan(content)
    |> Map.new(fn [_, var] -> {var, ""} end)
  end

  defp render_prompt_preview(prompt, variables) do
    content = prompt["content"] || ""

    # Replace {{variables}} with actual values
    Enum.reduce(variables, content, fn {var, value}, acc ->
      String.replace(acc, "{{#{var}}}", value)
    end)
  end

  defp get_available_providers do
    ["ollama", "openai", "anthropic", "lmstudio"]
  end

  defp get_models_for_provider("ollama"), do: ["llama3", "mistral", "codellama", "phi"]
  defp get_models_for_provider("openai"), do: ["gpt-4", "gpt-4-turbo", "gpt-3.5-turbo"]
  defp get_models_for_provider("anthropic"), do: ["claude-3-opus", "claude-3-sonnet", "claude-3-haiku"]
  defp get_models_for_provider("lmstudio"), do: ["local-model"]
  defp get_models_for_provider(_), do: []

  defp get_countries do
    ["CZ", "SK", "PL", "DE", "GB", "US", "FR", "IT", "ES", "NL", "BE", "AT", "CH"]
  end

  defp get_categories do
    ["01", "02", "03", "04", "05", "06"]
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_streaming_response(prompt, provider, model) do
    # Simulate streaming (replace with actual provider call)
    response_text = """
    This is a simulated response for your prompt.

    Provider: #{provider}
    Model: #{model}

    Prompt: #{String.slice(prompt, 0..200)}...

    This would be replaced with actual streaming response from the selected LLM provider.
    """

    # Simulate chunked streaming
    chunks = String.split(response_text, " ")

    Enum.each(chunks, fn chunk ->
      # ARCHER SUPREME FIX: Replace blocking Process.sleep with async receive/after
      # This prevents blocking LiveView processes during streaming simulation
      receive do
        {:cancel_stream} -> :cancelled
      after
        50 -> send(self(), {make_ref(), {:stream_chunk, chunk <> " "}})
      end
    end)

    send(self(), {make_ref(), :stream_complete})
  end

  defp estimate_tokens(text) do
    # Rough estimate: ~4 characters per token
    text |> String.length() |> div(4)
  end

  # ~$0.02 per 1k tokens
  defp calculate_cost(tokens, "openai"), do: tokens * 0.00002
  # ~$0.01 per 1k tokens
  defp calculate_cost(tokens, "anthropic"), do: tokens * 0.00001
  # Free for Ollama/LM Studio
  defp calculate_cost(_tokens, _provider), do: 0.0
end
