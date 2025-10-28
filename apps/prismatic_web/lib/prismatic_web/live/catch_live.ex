defmodule PrismaticWeb.CatchLive do
  @moduledoc """
  Prismatic Catch - Epistemological Trust Verification System

  Landing page with real LLM-powered AI assistant for trust score analysis.
  Measures epistemological consistency, not gossip.
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Components.Flowbite.CircularProgress
  alias PrismaticWeb.LLM.BlackboardBridge
  alias PrismaticWeb.LLM.ProviderManager

  require Logger

  @impl true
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
          timestamp: DateTime.utc_now()
        }
      ])
      |> assign(:chat_input, "")
      |> assign(:chat_loading, false)
      |> assign(:selected_plan, "pro")

    {:ok, socket}
  end

  @impl true
  def handle_event("send_message", %{"message" => message}, socket) when byte_size(message) > 0 do
    # Add user message
    user_message = %{
      role: :user,
      content: message,
      timestamp: DateTime.utc_now()
    }

    # Track chat message event to Blackboard
    track_blackboard_event("chat_message_sent", %{
      message: message,
      message_length: byte_size(message),
      timestamp: DateTime.utc_now()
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

  def handle_event("send_message", _params, socket) do
    {:noreply, socket}
  end

  def handle_event("run_demo", _params, socket) do
    # Track demo started event to Blackboard
    track_blackboard_event("demo_started", %{
      initial_trust_score: 100,
      timestamp: DateTime.utc_now()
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

  def handle_event("select_plan", %{"plan" => plan}, socket) do
    {:noreply, assign(socket, :selected_plan, plan)}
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
      timestamp: DateTime.utc_now()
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
      timestamp: DateTime.utc_now()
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
      timestamp: DateTime.utc_now()
    }

    socket =
      socket
      |> assign(:chat_messages, socket.assigns.chat_messages ++ [error_message])
      |> assign(:chat_loading, false)

    {:noreply, socket}
  end

  # Call real LLM API
  defp call_llm_api(messages) do
    config = get_llm_config()

    # Handle mock/demo mode when no LLM providers are available
    if config.provider == :mock do
      user_question = List.last(messages)["content"] || ""
      mock_response = generate_mock_response(user_question)
      {:ok, mock_response}
    else
      call_real_llm_api(messages, config)
    end
  end

  # Call real LLM API with error handling
  defp call_real_llm_api(messages, config) do
    start_time = System.monotonic_time(:millisecond)

    # Track LLM provider call to Blackboard
    track_blackboard_event("llm_provider_call_started", %{
      provider: config.provider,
      model: config.model,
      message_count: length(messages),
      timestamp: DateTime.utc_now()
    })

    result =
      case ProviderManager.chat(
             config.provider,
             config.model,
             messages,
             %{
               temperature: 0.7,
               max_tokens: 500
             }
           ) do
        {:ok, %{"choices" => [%{"message" => %{"content" => content}} | _]}} ->
          elapsed_time = System.monotonic_time(:millisecond) - start_time

          # Track successful response
          track_blackboard_event("llm_provider_call_completed", %{
            provider: config.provider,
            model: config.model,
            response_length: byte_size(content),
            elapsed_ms: elapsed_time,
            status: :success,
            timestamp: DateTime.utc_now()
          })

          {:ok, content}

        {:ok, response} ->
          Logger.warning("Unexpected LLM response format: #{inspect(response)}")

          track_blackboard_event("llm_provider_call_failed", %{
            provider: config.provider,
            model: config.model,
            reason: :unexpected_format,
            timestamp: DateTime.utc_now()
          })

          {:error, :unexpected_format}

        {:error, reason} = error ->
          track_blackboard_event("llm_provider_call_failed", %{
            provider: config.provider,
            model: config.model,
            reason: reason,
            timestamp: DateTime.utc_now()
          })

          error
      end

    result
  rescue
    error ->
      Logger.error("LLM API call exception: #{inspect(error)}")

      track_blackboard_event("llm_provider_call_exception", %{
        provider: get_llm_config().provider,
        error: inspect(error),
        timestamp: DateTime.utc_now()
      })

      {:error, :api_exception}
  end

  defp get_llm_config do
    # Get from application config or environment with intelligent provider selection
    openai_key = System.get_env("OPENAI_API_KEY")
    openai_configured? = openai_key != nil and byte_size(openai_key) > 20

    # Try providers in order: OpenAI (if configured) → Ollama (local) → Mock (demo)
    cond do
      openai_configured? ->
        %{
          provider: Application.get_env(:prismatic_web, :llm_provider, "openai"),
          model: Application.get_env(:prismatic_web, :llm_model, "gpt-4o-mini")
        }

      ollama_available?() ->
        Logger.info("OpenAI API key not configured, using local Ollama")
        %{provider: "ollama", model: "llama3.1:8b"}

      true ->
        Logger.warning("No LLM providers configured, AI assistant will show helpful message")
        %{provider: :mock, model: :demo}
    end
  end

  # Check if Ollama is available locally
  defp ollama_available? do
    case :httpc.request(:head, {~c"http://localhost:11434", []}, [{:timeout, 500}], []) do
      {:ok, _} -> true
      _ -> false
    end
  end

  # Generate helpful mock responses when no LLM is available (demo mode)
  defp generate_mock_response(user_question) do
    cond do
      String.contains?(String.downcase(user_question), ["cena", "plán", "kolik"]) ->
        """
        **Ceník Prismatic Catch:**

        - **Free**: 3 případy/měsíc, základní analýza
        - **Pro**: 490 Kč/měsíc, neomezené případy, pokročilá analýza
        - **Enterprise**: Individuální cena, dedikovaná podpora

        💡 *Poznámka: AI asistent běží v demo režimu. Pro plnou funkčnost nastavte OPENAI_API_KEY nebo spusťte lokální Ollama.*
        """

      String.contains?(String.downcase(user_question), ["jak", "funguje", "použít"]) ->
        """
        **Jak používat Prismatic Catch:**

        1. Nahrajte důkazy (screenshoty, texty, fotografie)
        2. Systém analyzuje epistemologickou konzistenci
        3. Získejte trust score (0-100%) a detekci rozporů
        4. 4 typy rozporů: Temporální, Logické, Sémantické, Behaviorální

        💡 *AI asistent běží v demo režimu. Připojte LLM provider pro interaktivní asistenci.*
        """

      String.contains?(String.downcase(user_question), ["rozpor", "contradition", "detekce"]) ->
        """
        **Typy detekcí rozporů:**

        - **Temporální**: Časové neshody v tvrzeních
        - **Logické**: Logické protiklady
        - **Sémantické**: Významové rozpory
        - **Behaviorální**: Rozpory mezi slovy a chováním

        Každý rozpor snižuje trust score o 5-15 bodů podle závažnosti.
        """

      true ->
        """
        Vítejte v Prismatic Catch! Mohu vám pomoci s:

        - Informacemi o cenách a plánech
        - Vysvětlením, jak systém funguje
        - Detaily o typech rozporů a analýze

        Položte mi otázku o Prismatic Catch!

        💡 *AI asistent běží v demo režimu (žádný LLM provider není nakonfigurován). Pro plnou AI konverzaci nastavte OPENAI_API_KEY nebo spusťte lokální Ollama server.*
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
      timestamp: DateTime.utc_now(),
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
              <div class="flex items-center">
                <div class="w-12 h-12 bg-white rounded-full flex items-center justify-center mr-4">
                  <.icon name="hero-cpu-chip" class="w-6 h-6 text-blue-600" />
                </div>
                <div>
                  <h3 class="text-xl font-bold text-white">Prismatic Catch AI</h3>
                  <p class="text-blue-100 text-sm">Powered by Real LLM API</p>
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
    </div>
    """
  end
end
