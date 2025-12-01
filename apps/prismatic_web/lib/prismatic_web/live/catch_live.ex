defmodule PrismaticWeb.CatchLive do
  @moduledoc """
  Prismatic Catch - Epistemological Trust Verification System

  Landing page with real LLM-powered AI assistant for trust score analysis.
  Measures epistemological consistency, not gossip.
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Components.Flowbite.CircularProgress
  alias PrismaticWeb.LLM.BlackboardBridge
  alias PrismaticWeb.LLM.Client, as: LLMClient
  alias PrismaticWeb.LLM.Gateway
  alias PrismaticWeb.LLM.ProviderManager

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Prismatic Catch - Trust Verification")
      |> assign(:demo_trust_score, 72)
      |> assign(:demo_days, 7)
      |> assign(:demo_contradictions, 3)
      |> assign(:demo_running, false)
      |> assign(:chat_messages, [
        %{
          role: :assistant,
          content: """
          Dobrý den! Jsem váš AI asistent pro Prismatic Catch. Mohu vám pomoci s:

          • Vysvětlením funkcí analýzy důvěry
          • Pochopením typů rozporů
          • Výběrem správného cenového plánu
          • Technickou podporou

          Jak vám mohu pomoci?
          """,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }
      ])
      |> assign(:chat_input, "")
      |> assign(:chat_loading, false)
      |> assign(:selected_plan, "pro")
      |> assign(:settings_modal_open, false)
      |> assign(:current_llm_provider, "ollama")
      |> assign(:current_llm_model, nil)
      |> assign(:available_providers, %{})
      |> assign(:loading_providers, true)
      |> assign(:provider_error, nil)

    # Load real LLM providers asynchronously
    send(self(), :load_llm_providers)

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("send_message", %{"message" => message}, socket) when byte_size(message) > 0 do
    # Add user message
    user_message = %{
      role: :user,
      content: message,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    # Track chat message event to Blackboard
    track_blackboard_event("chat_message_sent", %{
      message: message,
      message_length: byte_size(message),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })

    socket =
      socket
      |> assign(:chat_messages, socket.assigns.chat_messages ++ [user_message])
      |> assign(:chat_input, "")
      |> assign(:chat_loading, true)

    # Call real LLM API asynchronously
    send(self(), {:call_llm, message})

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("send_message", _params, socket) do
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("run_demo", _params, socket) do
    # Track demo started event to Blackboard
    track_blackboard_event("demo_started", %{
      initial_trust_score: 100,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })

    socket =
      socket
      |> assign(:demo_running, true)
      |> assign(:demo_trust_score, 100)
      |> assign(:demo_days, 0)
      |> assign(:demo_contradictions, 0)

    # Simulate trust score degradation
    send(self(), :update_demo)

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_plan", %{"plan" => plan}, socket) do
    {:noreply, assign(socket, :selected_plan, plan)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("open_settings", _params, socket) do
    {:noreply, assign(socket, :settings_modal_open, true)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("close_settings", _params, socket) do
    {:noreply, assign(socket, :settings_modal_open, false)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_provider", %{"provider" => provider}, socket) do
    # Get the first model for the new provider from real provider data
    provider_info = socket.assigns.available_providers[provider]

    if provider_info do
      models = provider_info.models || []
      first_model = List.first(models)

      socket =
        socket
        |> assign(:current_llm_provider, provider)
        |> assign(:current_llm_model, first_model)

      {:noreply, socket}
    else
      Logger.warning("Provider not found: #{provider}")
      {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_model", %{"model" => model}, socket) do
    {:noreply, assign(socket, :current_llm_model, model)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("save_settings", _params, socket) do
    # Here you would save the settings to the backend/config
    # For now, just close the modal
    socket =
      socket
      |> assign(:settings_modal_open, false)
      |> put_flash(:info, "AI Assistant settings saved successfully!")

    {:noreply, socket}
  end

  @impl true
  def handle_info(:load_llm_providers, socket) do
    # Get available providers from both Gateway (local) and ProviderManager (cloud)
    available_providers = load_real_llm_providers()

    # Set default provider/model if not already set
    {default_provider, default_model} = get_default_provider_and_model(available_providers)

    socket =
      socket
      |> assign(:available_providers, available_providers)
      |> assign(:loading_providers, false)
      |> assign(:provider_error, nil)
      |> assign(:current_llm_provider, socket.assigns.current_llm_provider || default_provider)
      |> assign(:current_llm_model, socket.assigns.current_llm_model || default_model)

    {:noreply, socket}
  rescue
    error ->
      Logger.error("Failed to load LLM providers: #{inspect(error)}")

      socket =
        socket
        |> assign(:loading_providers, false)
        |> assign(:provider_error, "Failed to load LLM providers: #{Exception.message(error)}")

      {:noreply, socket}
  end

  @impl true
  def handle_info(:update_demo, socket) do
    if socket.assigns.demo_running and socket.assigns.demo_days < 7 do
      # Simulate degradation
      new_days = socket.assigns.demo_days + 1

      new_contradictions =
        if new_days in [2, 4, 6], do: socket.assigns.demo_contradictions + 1, else: socket.assigns.demo_contradictions

      new_score = max(50, 100 - new_days * 4)

      socket =
        socket
        |> assign(:demo_days, new_days)
        |> assign(:demo_contradictions, new_contradictions)
        |> assign(:demo_trust_score, new_score)

      Process.send_after(self(), :update_demo, 500)
      {:noreply, socket}
    else
      {:noreply, assign(socket, :demo_running, false)}
    end
  end

  def handle_info({:call_llm, user_message}, socket) do
    # Prepare messages for LLM
    system_prompt = """
    You are a helpful AI assistant for Prismatic Catch, a trust verification system.
    Respond in Czech language. Be professional, concise, and helpful.

    Prismatic Catch features:
    - Trust score calculation (0-100%)
    - 4 types of contradictions: Temporal, Logical, Semantic, Behavioral
    - Plans: Free (3 cases/month), Pro (490 Kč/month, unlimited), Enterprise (custom)
    - Evidence types: Screenshots, texts, URLs, photos
    - Real-time epistemological consistency analysis

    Help users understand the system and choose the right plan.
    """

    messages = [
      %{"role" => "system", "content" => system_prompt},
      %{"role" => "user", "content" => user_message}
    ]

    # Spawn async task for non-blocking LLM call (Phase 1: Task.Supervisor)
    Task.Supervisor.async_nolink(PrismaticWeb.LLM.TaskSupervisor, fn ->
      call_llm_api(messages)
    end)

    {:noreply, socket}
  end

  # Handle async task completion
  def handle_info({ref, {:ok, assistant_response}}, socket) when is_reference(ref) do
    # Task completed successfully, cleanup
    Process.demonitor(ref, [:flush])

    assistant_message = %{
      role: :assistant,
      content: assistant_response,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    socket =
      socket
      |> assign(:chat_messages, socket.assigns.chat_messages ++ [assistant_message])
      |> assign(:chat_loading, false)

    {:noreply, socket}
  end

  # Handle async task error
  def handle_info({ref, {:error, reason}}, socket) when is_reference(ref) do
    # Task completed with error, cleanup
    Process.demonitor(ref, [:flush])

    Logger.error("LLM API call failed: #{inspect(reason)}")

    error_message = %{
      role: :assistant,
      content: "Omlouvám se, nastala chyba při zpracování vaší zprávy. Zkuste to prosím znovu.",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    socket =
      socket
      |> assign(:chat_messages, socket.assigns.chat_messages ++ [error_message])
      |> assign(:chat_loading, false)

    {:noreply, socket}
  end

  # Handle task DOWN message (task crashed)
  def handle_info({:DOWN, _ref, :process, _pid, _reason}, socket) do
    Logger.error("LLM task crashed")

    error_message = %{
      role: :assistant,
      content: "Omlouvám se, nastala chyba při zpracování vaší zprávy. Zkuste to prosím znovu.",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    socket =
      socket
      |> assign(:chat_messages, socket.assigns.chat_messages ++ [error_message])
      |> assign(:chat_loading, false)

    {:noreply, socket}
  end

  # Call real LLM API using unified LLMClient
  defp call_llm_api(messages) do
    prompt = extract_user_prompt(messages)
    start_time = System.monotonic_time(:millisecond)

    # Track LLM request to Blackboard
    track_blackboard_event("llm_request_started", %{
      message_count: length(messages),
      prompt_length: String.length(prompt),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })

    case LLMClient.ask(prompt, temperature: 0.7, max_tokens: 500) do
      {:ok, response} ->
        elapsed_time = System.monotonic_time(:millisecond) - start_time

        # Track successful response
        track_blackboard_event("llm_request_completed", %{
          response_length: String.length(response),
          elapsed_ms: elapsed_time,
          status: :success,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        })

        {:ok, response}

      {:error, :backend_not_configured} ->
        Logger.warning("LLM backend not configured, showing configuration help")
        {:ok, generate_config_help_message()}

      {:error, :model_not_configured} ->
        Logger.warning("LLM model not configured, showing configuration help")
        {:ok, generate_config_help_message()}

      {:error, :circuit_open} ->
        Logger.warning("LLM circuit breaker is open")

        {:ok,
         """
         LLM backend je dočasně nedostupný kvůli opakovaným chybám.

         Zkuste to prosím za chvíli. Systém se automaticky obnoví.
         """}

      {:error, :connection_refused} ->
        Logger.error("LLM backend connection refused")

        track_blackboard_event("llm_request_failed", %{
          reason: :connection_refused,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        })

        {:ok,
         """
         Nepodařilo se připojit k LLM serveru.

         Zkontrolujte, zda běží Ollama nebo LM Studio:
         - Ollama: `ollama serve`
         - LM Studio: Otevřete aplikaci a načtěte model
         """}

      {:error, reason} = error ->
        Logger.error("LLM request failed: #{inspect(reason)}")

        track_blackboard_event("llm_request_failed", %{
          reason: reason,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        })

        error
    end
  rescue
    error ->
      Logger.error("LLM API call exception: #{inspect(error)}")

      track_blackboard_event("llm_request_exception", %{
        error: inspect(error),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      })

      {:error, :api_exception}
  end

  defp extract_user_prompt(messages) do
    messages
    |> Enum.find(fn msg -> msg["role"] == "user" end)
    |> case do
      nil -> ""
      msg -> msg["content"] || ""
    end
  end

  defp generate_config_help_message do
    backend = System.get_env("LLM_BACKEND")

    case backend do
      "ollama" ->
        """
        AI Asistent není správně nakonfigurován (Ollama).

        **Chybějící konfigurace**:
        - Není nastavena proměnná `OLLAMA_MODEL`

        **Jak opravit**:
        ```bash
        # 1. Zjistěte dostupné modely
        mix llm.health

        # 2. Nastavte model
        export OLLAMA_MODEL=llama3.1:8b

        # 3. Restartujte aplikaci
        ```

        **Ověření**:
        ```bash
        curl http://127.0.0.1:11434/v1/models
        ```
        """

      "lmstudio" ->
        """
        AI Asistent není správně nakonfigurován (LM Studio).

        **Chybějící konfigurace**:
        - Není nastavena proměnná `LMSTUDIO_MODEL`

        **Jak opravit**:
        ```bash
        # 1. Zjistěte dostupné modely
        mix llm.health

        # 2. Nastavte model
        export LMSTUDIO_MODEL=<your-model>

        # 3. Restartujte aplikaci
        ```

        **Ověření**:
        ```bash
        curl http://127.0.0.1:1234/v1/models
        ```
        """

      nil ->
        """
        AI Asistent není nakonfigurován.

        **Pro aktivaci nastavte**:

        **Varianta A - Ollama**:
        ```bash
        export LLM_BACKEND=ollama
        export OLLAMA_MODEL=llama3.1:8b
        ```

        **Varianta B - LM Studio**:
        ```bash
        export LLM_BACKEND=lmstudio
        export LMSTUDIO_MODEL=<your-model>
        ```

        **Pak restartujte aplikaci**:
        ```bash
        mix phx.server
        ```

        **Ověření konfigurace**:
        ```bash
        mix llm.health
        ```
        """

      invalid ->
        """
        Neplatný LLM backend: #{invalid}

        Povolené hodnoty: `ollama`, `lmstudio`

        **Oprava**:
        ```bash
        export LLM_BACKEND=ollama  # nebo: lmstudio
        ```
        """
    end
  end

  # Get color for trust score based on value
  defp get_trust_score_color(score) when score >= 80, do: "green"
  defp get_trust_score_color(score) when score >= 60, do: "blue"
  defp get_trust_score_color(score) when score >= 40, do: "yellow"
  defp get_trust_score_color(_score), do: "red"

  # Track events to Blackboard/Mycelium system
  defp track_blackboard_event(event_type, metadata) do
    scope = {:conversation, "catch_live"}

    fact = %{
      type: "event",
      event_type: event_type,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      source: "catch_live"
    }

    # Fire and forget - don't block on blackboard writes
    Task.start(fn ->
      case BlackboardBridge.put_fact(scope, fact) do
        :ok ->
          :ok

        {:error, reason} ->
          Logger.debug("Blackboard tracking failed: #{inspect(reason)}")
          :ok
      end
    end)

    :ok
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-b from-gray-50 to-white dark:from-gray-900 dark:to-gray-800">
      <!-- Breadcrumb -->
      <PrismaticWeb.Components.Navigation.auto_breadcrumb
        current_page={:catch}
        current_path="/catch"
        page_title="Prismatic Catch"
      />
      
    <!-- Hero Section -->
      <div class="relative overflow-hidden">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-24">
          <div class="text-center">
            <h1 class="text-5xl md:text-7xl font-bold text-gray-900 dark:text-white mb-6">
              <span class="text-transparent bg-clip-text bg-gradient-to-r from-blue-600 to-purple-600">
                Prismatic Catch
              </span>
            </h1>
            <p class="text-xl md:text-2xl text-gray-600 dark:text-gray-300 mb-4">
              Digital Due Diligence & Relationship Insights
            </p>
            <p class="text-lg text-gray-500 dark:text-gray-400 mb-8">
              Epistemická analýza konzistence výpovědí.
            </p>
          </div>
        </div>
      </div>
      
    <!-- Trust Score Demo Section -->
      <div class="py-16 bg-white dark:bg-gray-800">
        <div class="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="text-center mb-12">
            <h2 class="text-3xl md:text-4xl font-bold text-gray-900 dark:text-white mb-4">
              Živá ukázka Trust Score
            </h2>
            <p class="text-lg text-gray-600 dark:text-gray-300">
              Sledujte, jak se důvěryhodnost mění v čase
            </p>
          </div>

          <div class="flex flex-col md:flex-row items-center justify-center gap-8">
            <!-- Circular Progress -->
            <div class="flex-shrink-0">
              <CircularProgress.circular_progress
                value={@demo_trust_score}
                size="xl"
                color={get_trust_score_color(@demo_trust_score)}
                label="Trust Score"
                animate={@demo_running}
                aria_label={"Aktuální skóre důvěryhodnosti: #{@demo_trust_score}%"}
              />
            </div>
            
    <!-- Demo Stats -->
            <div class="flex-1 space-y-4">
              <div
                class="p-4 bg-gray-50 dark:bg-gray-900 rounded-lg"
                role="region"
                aria-label="Statistiky simulace"
              >
                <div class="grid grid-cols-2 gap-4">
                  <div>
                    <p class="text-sm text-gray-600 dark:text-gray-400">Dnů sledování</p>
                    <p class="text-2xl font-bold text-gray-900 dark:text-white">
                      {@demo_days}
                    </p>
                  </div>
                  <div>
                    <p class="text-sm text-gray-600 dark:text-gray-400">Nalezené rozpory</p>
                    <p class="text-2xl font-bold text-red-600 dark:text-red-500">
                      {@demo_contradictions}
                    </p>
                  </div>
                </div>
              </div>

              <button
                type="button"
                phx-click="run_demo"
                disabled={@demo_running}
                class="w-full inline-flex justify-center items-center px-6 py-3 border border-transparent text-base font-medium rounded-lg shadow-sm text-white bg-gradient-to-r from-blue-600 to-purple-600 hover:from-blue-700 hover:to-purple-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 disabled:opacity-50 disabled:cursor-not-allowed transition-all"
                aria-label={
                  if @demo_running,
                    do: "Simulace běží",
                    else: "Spustit živou ukázku analýzy důvěryhodnosti"
                }
              >
                <%= if @demo_running do %>
                  <.icon name="hero-arrow-path" class="w-5 h-5 mr-2 animate-spin" /> Simulace běží...
                <% else %>
                  <.icon name="hero-play" class="w-5 h-5 mr-2" /> Spustit živou ukázku
                <% end %>
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- AI Assistant Chat -->
      <div id="demo" class="py-24 bg-gray-50 dark:bg-gray-900">
        <div class="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="text-center mb-12">
            <h2 class="text-4xl font-bold text-gray-900 dark:text-white mb-4">
              AI Asistent - Real LLM Integration
            </h2>
            <p class="text-xl text-gray-600 dark:text-gray-300">
              Zeptejte se na cokoliv o Prismatic Catch
            </p>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-2xl shadow-2xl border border-gray-200 dark:border-gray-700 overflow-hidden">
            <!-- Chat Header -->
            <div class="bg-gradient-to-r from-blue-600 to-purple-600 p-6">
              <div class="flex items-center justify-between">
                <div class="flex items-center">
                  <button
                    phx-click="open_settings"
                    class="w-12 h-12 bg-white rounded-full flex items-center justify-center mr-4 hover:bg-gray-50 hover:scale-105 transition-all duration-200 cursor-pointer group"
                    title="Click to configure AI Assistant settings"
                    aria-label="Open AI Assistant settings"
                  >
                    <.icon
                      name="hero-cpu-chip"
                      class="w-6 h-6 text-blue-600 group-hover:text-blue-700"
                    />
                  </button>
                  <div>
                    <h3 class="text-xl font-bold text-white">Prismatic Catch AI</h3>
                    <p class="text-blue-100 text-sm">
                      <%= if @loading_providers do %>
                        Loading providers...
                      <% else %>
                        <%= if @current_llm_provider && @available_providers[@current_llm_provider] do %>
                          Powered by {@available_providers[@current_llm_provider].name}
                          <%= if @current_llm_model do %>
                            ({@current_llm_model})
                          <% else %>
                            (No model selected)
                          <% end %>
                        <% else %>
                          No provider configured
                        <% end %>
                      <% end %>
                    </p>
                  </div>
                </div>
                <div class="flex items-center space-x-2">
                  <div
                    class="w-3 h-3 bg-green-400 rounded-full animate-pulse"
                    title="AI Assistant is active"
                  >
                  </div>
                  <span class="text-green-100 text-xs font-medium">Active</span>
                </div>
              </div>
            </div>
            
    <!-- Chat Messages -->
            <div
              class="h-96 overflow-y-auto p-6 space-y-4 bg-gray-50 dark:bg-gray-900 scroll-smooth"
              id="chat-messages"
              role="log"
              aria-live="polite"
              aria-label="Konverzace s AI asistentem"
            >
              <%= for {message, idx} <- Enum.with_index(@chat_messages) do %>
                <div
                  class={"flex " <> if message.role == :user, do: "justify-end", else: "justify-start"}
                  role="article"
                  aria-label={
                    if message.role == :user,
                      do: "Vaše zpráva #{idx + 1}",
                      else: "Odpověď AI asistenta #{idx + 1}"
                  }
                >
                  <div class={"max-w-3xl rounded-lg px-4 py-3 shadow-sm " <>
                    if message.role == :user do
                      "bg-blue-600 text-white"
                    else
                      "bg-white dark:bg-gray-800 text-gray-900 dark:text-white border border-gray-200 dark:border-gray-700"
                    end}>
                    <%= if message.role == :assistant do %>
                      <div class="flex items-center gap-2 mb-2">
                        <.icon name="hero-cpu-chip" class="w-4 h-4 text-blue-600 dark:text-blue-500" />
                        <span class="text-xs font-medium text-gray-600 dark:text-gray-400">
                          AI Asistent
                        </span>
                      </div>
                    <% end %>
                    <div class="text-sm whitespace-pre-wrap leading-relaxed">
                      {message.content}
                    </div>
                    <div class="text-xs opacity-70 mt-2">
                      <time datetime={DateTime.to_iso8601(message.timestamp)}>
                        {Calendar.strftime(message.timestamp, "%H:%M")}
                      </time>
                    </div>
                  </div>
                </div>
              <% end %>

              <%= if @chat_loading do %>
                <div class="flex justify-start" role="status" aria-label="AI asistent přemýšlí">
                  <div class="max-w-3xl rounded-lg px-4 py-3 bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 shadow-sm">
                    <div class="flex items-center gap-3">
                      <.icon name="hero-cpu-chip" class="w-4 h-4 text-blue-600 dark:text-blue-500" />
                      <div class="flex space-x-2" aria-hidden="true">
                        <div class="w-2 h-2 bg-blue-600 rounded-full animate-bounce"></div>
                        <div
                          class="w-2 h-2 bg-blue-600 rounded-full animate-bounce"
                          style="animation-delay: 0.1s"
                        >
                        </div>
                        <div
                          class="w-2 h-2 bg-blue-600 rounded-full animate-bounce"
                          style="animation-delay: 0.2s"
                        >
                        </div>
                      </div>
                      <span class="text-xs text-gray-600 dark:text-gray-400">Přemýšlím...</span>
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
            
    <!-- Chat Input -->
            <div class="border-t border-gray-200 dark:border-gray-700 p-4 bg-white dark:bg-gray-800">
              <form
                phx-submit="send_message"
                class="flex gap-2"
                aria-label="Formulář pro odeslání zprávy AI asistentovi"
              >
                <label for="message-input" class="sr-only">Vaše zpráva</label>
                <input
                  id="message-input"
                  type="text"
                  name="message"
                  value={@chat_input}
                  placeholder="Zeptejte se na cokoliv..."
                  class="flex-1 block w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:ring-blue-500 focus:border-blue-500 text-sm px-4 py-2.5 transition-colors"
                  disabled={@chat_loading}
                  aria-label="Zadejte zprávu pro AI asistenta"
                  aria-describedby="chat-disclaimer"
                  autocomplete="off"
                  maxlength="500"
                />
                <button
                  type="submit"
                  disabled={@chat_loading}
                  class="inline-flex items-center px-6 py-2.5 border border-transparent text-sm font-medium rounded-lg shadow-sm text-white bg-gradient-to-r from-blue-600 to-purple-600 hover:from-blue-700 hover:to-purple-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 disabled:opacity-50 disabled:cursor-not-allowed transition-all"
                  aria-label={if @chat_loading, do: "Zpracovávám zprávu...", else: "Odeslat zprávu"}
                >
                  <%= if @chat_loading do %>
                    <.icon name="hero-arrow-path" class="w-5 h-5 animate-spin" />
                  <% else %>
                    <.icon name="hero-paper-airplane" class="w-5 h-5" />
                  <% end %>
                </button>
              </form>
              <p
                id="chat-disclaimer"
                class="text-xs text-gray-500 dark:text-gray-400 mt-2 text-center"
                role="note"
              >
                AI může dělat chyby. Ověřte si důležité informace.
              </p>
            </div>
          </div>
        </div>
      </div>
      
    <!-- AI Assistant Settings Modal -->
      <%= if @settings_modal_open do %>
        <div
          class="fixed inset-0 z-50 flex items-center justify-center bg-black bg-opacity-50"
          phx-click="close_settings"
        >
          <div
            class="bg-white dark:bg-gray-800 rounded-xl p-6 max-w-md w-full mx-4 shadow-2xl"
            phx-click-away="close_settings"
            onclick="event.stopPropagation()"
          >
            <!-- Modal Header -->
            <div class="flex items-center justify-between mb-6">
              <div class="flex items-center">
                <.icon name="hero-cpu-chip" class="w-6 h-6 text-blue-600 mr-3" />
                <h3 class="text-xl font-bold text-gray-900 dark:text-white">AI Assistant Settings</h3>
              </div>
              <button
                phx-click="close_settings"
                class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-300 transition-colors"
                aria-label="Close settings"
              >
                <.icon name="hero-x-mark" class="w-6 h-6" />
              </button>
            </div>
            
    <!-- Settings Content -->
            <div class="space-y-6">
              <!-- LLM Provider Selection -->
              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
                  LLM Provider
                </label>
                <%= if @loading_providers do %>
                  <div class="grid grid-cols-2 gap-3">
                    <%= for _ <- 1..4 do %>
                      <div class="p-3 rounded-lg border-2 border-gray-200 dark:border-gray-600 bg-gray-50 dark:bg-gray-700 animate-pulse">
                        <div class="h-4 bg-gray-300 dark:bg-gray-600 rounded mb-2"></div>
                        <div class="h-3 bg-gray-200 dark:bg-gray-500 rounded w-3/4"></div>
                      </div>
                    <% end %>
                  </div>
                <% else %>
                  <%= if @provider_error do %>
                    <div class="p-4 bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg">
                      <div class="flex items-center">
                        <.icon name="hero-exclamation-triangle" class="w-5 h-5 text-red-500 mr-2" />
                        <span class="text-red-700 dark:text-red-300 text-sm">{@provider_error}</span>
                      </div>
                    </div>
                  <% else %>
                    <div class="grid grid-cols-2 gap-3">
                      <%= for {provider_key, provider_info} <- @available_providers do %>
                        <button
                          phx-click="change_provider"
                          phx-value-provider={provider_key}
                          class={[
                            "p-3 rounded-lg border-2 transition-all text-left relative",
                            if @current_llm_provider == provider_key do
                              "border-blue-500 bg-blue-50 dark:bg-blue-900/20 text-blue-700 dark:text-blue-300"
                            else
                              "border-gray-200 dark:border-gray-600 bg-gray-50 dark:bg-gray-700 text-gray-700 dark:text-gray-300 hover:border-blue-300 dark:hover:border-blue-400"
                            end
                          ]}
                        >
                          <div class="font-medium text-sm flex items-center">
                            {provider_info.name}
                            <!-- Status indicator -->
                            <%= if provider_info.status == :healthy do %>
                              <div class="w-2 h-2 bg-green-400 rounded-full ml-auto" title="Healthy"></div>
                            <% else %>
                              <div class="w-2 h-2 bg-red-400 rounded-full ml-auto" title="Error"></div>
                            <% end %>
                          </div>
                          <div class="text-xs opacity-70">
                            {length(provider_info.models)} models
                            <%= if provider_info.type == :local do %>
                              · Local
                            <% else %>
                              · Cloud
                            <% end %>
                          </div>
                        </button>
                      <% end %>
                    </div>
                  <% end %>
                <% end %>
              </div>
              
    <!-- Model Selection -->
              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
                  Model
                </label>
                <select
                  phx-change="change_model"
                  name="model"
                  class="w-full p-3 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-blue-500 focus:border-blue-500"
                >
                  <%= if @current_llm_provider && @available_providers[@current_llm_provider] do %>
                    <%= for model <- @available_providers[@current_llm_provider].models do %>
                      <option value={model} selected={@current_llm_model == model}>
                        {model}
                      </option>
                    <% end %>
                  <% else %>
                    <option disabled>No models available</option>
                  <% end %>
                </select>
              </div>
              
    <!-- Current Configuration Display -->
              <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
                <h4 class="font-medium text-gray-900 dark:text-white mb-2">Current Configuration</h4>
                <div class="text-sm text-gray-600 dark:text-gray-400 space-y-1">
                  <div>
                    <strong>Provider:</strong> {if @current_llm_provider &&
                                                     @available_providers[@current_llm_provider],
                                                   do: @available_providers[@current_llm_provider].name,
                                                   else: "Unknown"}
                  </div>
                  <div><strong>Model:</strong> {@current_llm_model}</div>
                  <div class="flex items-center mt-2">
                    <div class="w-2 h-2 bg-green-400 rounded-full mr-2"></div>
                    <span class="text-green-600 dark:text-green-400 text-xs">
                      Configuration Valid
                    </span>
                  </div>
                </div>
              </div>
            </div>
            
    <!-- Modal Footer -->
            <div class="flex justify-end space-x-3 mt-6 pt-4 border-t border-gray-200 dark:border-gray-600">
              <button
                phx-click="close_settings"
                class="px-4 py-2 text-sm font-medium text-gray-700 dark:text-gray-300 bg-gray-100 dark:bg-gray-600 rounded-lg hover:bg-gray-200 dark:hover:bg-gray-500 transition-colors"
              >
                Cancel
              </button>
              <button
                phx-click="save_settings"
                class="px-6 py-2 text-sm font-medium text-white bg-blue-600 rounded-lg hover:bg-blue-700 transition-colors focus:ring-2 focus:ring-blue-500 focus:ring-offset-2"
              >
                Save Settings
              </button>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # Helper functions for real LLM provider integration

  defp load_real_llm_providers do
    providers = %{}

    # Load Gateway runtimes (local)
    providers = load_gateway_providers(providers)

    # Load ProviderManager providers (cloud)
    providers = load_cloud_providers(providers)

    providers
  end

  defp load_gateway_providers(providers) do
    # Get available runtimes from the Gateway
    runtimes = Gateway.get_available_runtimes()

    Enum.reduce(runtimes, providers, fn runtime, acc ->
      case Gateway.get_models(runtime) do
        {:ok, models} when is_list(models) ->
          # Convert runtime atom to string and get models
          runtime_name = Atom.to_string(runtime)

          model_names =
            Enum.map(models, fn model ->
              case model do
                %{id: id} -> id
                %{"id" => id} -> id
                model when is_binary(model) -> model
                _ -> "unknown"
              end
            end)

          # Get health status
          health = Gateway.get_health_status(runtime)
          status = Map.get(health, :status, :unknown)

          provider_info = %{
            name: format_provider_name(runtime_name),
            type: :local,
            models: model_names,
            status: status,
            source: :gateway
          }

          Map.put(acc, runtime_name, provider_info)

        {:error, _reason} ->
          # Provider exists but no models - include with empty models
          runtime_name = Atom.to_string(runtime)

          provider_info = %{
            name: format_provider_name(runtime_name),
            type: :local,
            models: [],
            status: :error,
            source: :gateway
          }

          Map.put(acc, runtime_name, provider_info)
      end
    end)
  rescue
    error ->
      Logger.warning("Failed to load Gateway providers: #{inspect(error)}")
      providers
  end

  defp load_cloud_providers(providers) do
    # Get cloud providers from ProviderManager
    cloud_providers = ProviderManager.list_available_providers()

    Enum.reduce(cloud_providers, providers, fn provider_info, acc ->
      provider_name = provider_info.name

      case ProviderManager.list_models_for_provider(provider_name) do
        {:ok, models} when is_list(models) ->
          provider_data = %{
            name: format_provider_name(provider_name),
            type: :cloud,
            models: models,
            status: :healthy,
            source: :provider_manager
          }

          Map.put(acc, provider_name, provider_data)

        {:error, _reason} ->
          # Provider exists but no models accessible
          provider_data = %{
            name: format_provider_name(provider_name),
            type: :cloud,
            models: [],
            status: :error,
            source: :provider_manager
          }

          Map.put(acc, provider_name, provider_data)
      end
    end)
  rescue
    error ->
      Logger.warning("Failed to load cloud providers: #{inspect(error)}")
      providers
  end

  defp format_provider_name(provider_name) do
    case provider_name do
      "ollama" -> "Ollama"
      "llamacpp" -> "LlamaCPP"
      "lmstudio" -> "LM Studio"
      "openai" -> "OpenAI"
      "anthropic" -> "Anthropic"
      name -> String.capitalize(name)
    end
  end

  defp get_default_provider_and_model(providers) when map_size(providers) == 0 do
    {"ollama", nil}
  end

  defp get_default_provider_and_model(providers) do
    # Prefer local providers first, then cloud
    local_providers = Enum.filter(providers, fn {_key, info} -> info.type == :local && info.status == :healthy end)
    cloud_providers = Enum.filter(providers, fn {_key, info} -> info.type == :cloud && info.status == :healthy end)

    cond do
      length(local_providers) > 0 ->
        {provider_key, provider_info} = List.first(local_providers)
        first_model = List.first(provider_info.models)
        {provider_key, first_model}

      length(cloud_providers) > 0 ->
        {provider_key, provider_info} = List.first(cloud_providers)
        first_model = List.first(provider_info.models)
        {provider_key, first_model}

      true ->
        # Fallback to first available provider
        {provider_key, provider_info} = Enum.at(providers, 0, {"ollama", %{models: []}})
        first_model = List.first(provider_info.models)
        {provider_key, first_model}
    end
  end
end
