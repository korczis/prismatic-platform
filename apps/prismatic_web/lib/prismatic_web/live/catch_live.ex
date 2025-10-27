defmodule PrismaticWeb.CatchLive do
  @moduledoc """
  Prismatic Catch - Epistemological Trust Verification System

  Landing page with real LLM-powered AI assistant for trust score analysis.
  Measures epistemological consistency, not gossip.
  """

  use PrismaticWeb, :live_view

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
        {:ok, content}

      {:ok, response} ->
        Logger.warning("Unexpected LLM response format: #{inspect(response)}")
        {:error, :unexpected_format}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error ->
      Logger.error("LLM API call exception: #{inspect(error)}")
      {:error, :api_exception}
  end

  defp get_llm_config do
    # Get from application config or environment
    %{
      provider: Application.get_env(:prismatic_web, :llm_provider, "openai"),
      model: Application.get_env(:prismatic_web, :llm_model, "gpt-4o-mini")
    }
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
      
    <!-- AI Assistant Chat -->
      <div id="demo" class="py-24">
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
              class="h-96 overflow-y-auto p-6 space-y-4 bg-gray-50 dark:bg-gray-900"
              id="chat-messages"
            >
              <%= for message <- @chat_messages do %>
                <div class={"flex " <> if message.role == :user, do: "justify-end", else: "justify-start"}>
                  <div class={"max-w-3xl rounded-lg px-4 py-3 " <>
                    if message.role == :user do
                      "bg-blue-600 text-white"
                    else
                      "bg-white dark:bg-gray-800 text-gray-900 dark:text-white border border-gray-200 dark:border-gray-700"
                    end}>
                    <div class="text-sm whitespace-pre-wrap">
                      {message.content}
                    </div>
                    <div class="text-xs opacity-70 mt-2">
                      {Calendar.strftime(message.timestamp, "%H:%M")}
                    </div>
                  </div>
                </div>
              <% end %>

              <%= if @chat_loading do %>
                <div class="flex justify-start">
                  <div class="max-w-3xl rounded-lg px-4 py-3 bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700">
                    <div class="flex space-x-2">
                      <div class="w-2 h-2 bg-gray-400 rounded-full animate-bounce"></div>
                      <div
                        class="w-2 h-2 bg-gray-400 rounded-full animate-bounce"
                        style="animation-delay: 0.1s"
                      >
                      </div>
                      <div
                        class="w-2 h-2 bg-gray-400 rounded-full animate-bounce"
                        style="animation-delay: 0.2s"
                      >
                      </div>
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
            
    <!-- Chat Input -->
            <div class="border-t border-gray-200 dark:border-gray-700 p-4 bg-white dark:bg-gray-800">
              <form phx-submit="send_message" class="flex space-x-2">
                <input
                  type="text"
                  name="message"
                  value={@chat_input}
                  placeholder="Zeptejte se na cokoliv..."
                  class="flex-1 block w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:ring-blue-500 focus:border-blue-500 text-sm"
                  disabled={@chat_loading}
                />
                <button
                  type="submit"
                  disabled={@chat_loading}
                  class="inline-flex items-center px-6 py-2 border border-transparent text-sm font-medium rounded-lg shadow-sm text-white bg-gradient-to-r from-blue-600 to-purple-600 hover:from-blue-700 hover:to-purple-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 disabled:opacity-50 disabled:cursor-not-allowed transition-all"
                >
                  <.icon name="hero-paper-airplane" class="w-5 h-5" />
                </button>
              </form>
              <p class="text-xs text-gray-500 dark:text-gray-400 mt-2 text-center">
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
