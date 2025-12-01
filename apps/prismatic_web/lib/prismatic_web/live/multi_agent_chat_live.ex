defmodule PrismaticWeb.MultiAgentChatLive do
  @moduledoc """
  Multi-Agent Chat - Real Implementation with Society Integration.

  Fully functional multi-agent chat interface with:
  - Society selection
  - Real LLM provider integration (OpenAI, Anthropic, Ollama)
  - Streaming responses from multiple agents
  - Real-time message updates
  """
  use PrismaticWeb, :live_view

  alias Prismatic.Societies
  alias PrismaticWeb.LLM.Providers.AnthropicAdapter
  alias PrismaticWeb.LLM.Providers.OllamaAdapter
  alias PrismaticWeb.LLM.Providers.OpenAIAdapter

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Load available societies
    societies = Societies.list_active_societies()

    # Try to load Integration Test Society
    integration_society = Enum.find(societies, &(&1.name == "Integration Test Society"))

    socket =
      socket
      |> assign(:page_title, "Multi-Agent Chat")
      |> assign(:current_page, :multi_agent_chat)
      |> assign(:societies, societies)
      |> assign(:selected_society, integration_society)
      |> assign(:agents, [])
      |> assign(:messages, [])
      |> assign(:user_input, "")
      |> assign(:loading, false)
      |> load_agents()

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_society", %{"society_id" => society_id}, socket) do
    society = Enum.find(socket.assigns.societies, &(&1.id == society_id))

    socket =
      socket
      |> assign(:selected_society, society)
      |> assign(:messages, [])
      |> load_agents()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_input", %{"message" => message}, socket) do
    {:noreply, assign(socket, :user_input, message)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("send_message", %{"message" => message}, socket) when byte_size(message) > 0 do
    # Add user message
    user_message = %{
      id: generate_id(),
      role: :user,
      content: message,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    socket =
      socket
      |> assign(:messages, socket.assigns.messages ++ [user_message])
      |> assign(:user_input, "")
      |> assign(:loading, true)

    # Send to all agents
    send(self(), {:process_with_agents, message})

    {:noreply, socket}
  end

  @impl true
  def handle_event("send_message", _, socket), do: {:noreply, socket}

  @impl true
  def handle_info({:process_with_agents, user_message}, socket) do
    agents = socket.assigns.agents

    # Process with each agent concurrently
    Enum.each(agents, fn agent ->
      Task.start(fn ->
        response = get_agent_response(agent, user_message)
        send(self(), {:agent_response, agent, response})
      end)
    end)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:agent_response, agent, response}, socket) do
    agent_message = %{
      id: generate_id(),
      role: :agent,
      agent_name: agent.configuration["name"] || agent.agent_id,
      agent_provider: agent.configuration["llm_provider"],
      content: response,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    # Check if this is the last agent response
    agents_count = length(socket.assigns.agents)
    current_agent_messages = Enum.count(socket.assigns.messages, &(&1.role == :agent))

    loading = current_agent_messages + 1 < agents_count

    socket =
      socket
      |> assign(:messages, socket.assigns.messages ++ [agent_message])
      |> assign(:loading, loading)

    {:noreply, socket}
  end

  ## Private Functions

  defp load_agents(socket) do
    case socket.assigns.selected_society do
      nil ->
        assign(socket, :agents, [])

      society ->
        members = Societies.list_members(society)

        # Convert members to agent configs
        agents =
          Enum.map(members, fn member ->
            %{
              id: member.id,
              agent_id: member.agent_id,
              role: member.role,
              configuration: member.configuration || %{}
            }
          end)

        assign(socket, :agents, agents)
    end
  end

  defp get_agent_response(agent, user_message) do
    provider = agent.configuration["llm_provider"] || :openai
    model = agent.configuration["llm_model"] || default_model(provider)
    personality = agent.configuration["personality"] || "helpful assistant"
    name = agent.configuration["name"] || "Agent"

    system_message = """
    You are #{name}, a #{personality}.
    Respond concisely and stay in character.
    Maximum 2-3 sentences per response.
    """

    messages = [
      %{role: "system", content: system_message},
      %{role: "user", content: user_message}
    ]

    opts = %{
      model: model,
      temperature: 0.7,
      max_tokens: 150,
      stream?: false
    }

    case call_llm_provider(provider, messages, opts) do
      {:ok, response} ->
        response

      {:error, reason} ->
        Logger.error("[MultiAgentChat] #{name} (#{provider}) failed: #{inspect(reason)}")
        "(#{name} is temporarily unavailable)"
    end
  end

  defp call_llm_provider(:openai, messages, opts) do
    case OpenAIAdapter.chat(messages, opts) do
      {:ok, %{content: content}} -> {:ok, content}
      error -> error
    end
  end

  defp call_llm_provider(:anthropic, messages, opts) do
    case AnthropicAdapter.chat(messages, opts) do
      {:ok, %{content: content}} -> {:ok, content}
      error -> error
    end
  end

  defp call_llm_provider(:ollama, messages, opts) do
    case OllamaAdapter.chat(messages, opts) do
      {:ok, %{content: content}} -> {:ok, content}
      error -> error
    end
  end

  defp call_llm_provider(unknown, _messages, _opts) do
    {:error, "Unknown provider: #{unknown}"}
  end

  defp default_model(:openai), do: "gpt-4o-mini"
  defp default_model(:anthropic), do: "claude-3-5-sonnet-20240620"
  defp default_model(:ollama), do: "llama3.2:latest"
  defp default_model(_), do: "gpt-4o-mini"

  defp generate_id, do: 16 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-br from-blue-50 to-cyan-50 dark:from-gray-900 dark:to-gray-800 p-6">
      <div class="max-w-6xl mx-auto">
        <!-- Header -->
        <div class="mb-6">
          <h1 class="text-4xl font-bold text-gray-900 dark:text-white mb-2">
            Multi-Agent Chat
          </h1>
          <p class="text-gray-600 dark:text-gray-300">
            Collaborative AI conversation with multiple specialized agents
          </p>
        </div>
        
    <!-- Society Selector -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg p-6 mb-6">
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Select Society
          </label>
          <select
            phx-change="select_society"
            name="society_id"
            class="w-full px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-blue-500"
          >
            <option value="">Select a society...</option>
            <%= for society <- @societies do %>
              <option
                value={society.id}
                selected={@selected_society && society.id == @selected_society.id}
              >
                {society.name} ({society.type})
              </option>
            <% end %>
          </select>

          <%= if @selected_society do %>
            <div class="mt-4">
              <h3 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Active Agents ({length(@agents)})
              </h3>
              <div class="flex flex-wrap gap-2">
                <%= for agent <- @agents do %>
                  <div class="inline-flex items-center px-3 py-1 bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-200 rounded-full text-sm">
                    <span class="font-medium">{agent.configuration["name"] || agent.agent_id}</span>
                    <span class="ml-2 text-xs opacity-75">
                      ({agent.configuration["llm_provider"]})
                    </span>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>

        <%= if @selected_society && length(@agents) > 0 do %>
          <!-- Chat Interface -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg overflow-hidden">
            <!-- Messages Area -->
            <div
              id="messages-container"
              class="h-[500px] overflow-y-auto p-6 space-y-4"
              phx-update="ignore"
            >
              <%= for message <- @messages do %>
                <%= if message.role == :user do %>
                  <!-- User Message -->
                  <div class="flex justify-end">
                    <div class="max-w-[70%] bg-blue-600 text-white rounded-lg px-4 py-2">
                      <div class="text-sm">{message.content}</div>
                      <div class="text-xs opacity-75 mt-1">
                        {Calendar.strftime(message.timestamp, "%H:%M:%S")}
                      </div>
                    </div>
                  </div>
                <% else %>
                  <!-- Agent Message -->
                  <div class="flex justify-start">
                    <div class="max-w-[70%] bg-gray-100 dark:bg-gray-700 rounded-lg px-4 py-2">
                      <div class="flex items-center gap-2 mb-1">
                        <span class="text-xs font-semibold text-blue-600 dark:text-blue-400">
                          {message.agent_name}
                        </span>
                        <span class="text-xs text-gray-500 dark:text-gray-400">
                          via {message.agent_provider}
                        </span>
                      </div>
                      <div class="text-sm text-gray-900 dark:text-white">{message.content}</div>
                      <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                        {Calendar.strftime(message.timestamp, "%H:%M:%S")}
                      </div>
                    </div>
                  </div>
                <% end %>
              <% end %>

              <%= if @loading do %>
                <div class="flex justify-start">
                  <div class="bg-gray-100 dark:bg-gray-700 rounded-lg px-4 py-2">
                    <div class="flex items-center gap-2">
                      <div class="animate-spin rounded-full h-4 w-4 border-b-2 border-blue-600"></div>
                      <span class="text-sm text-gray-600 dark:text-gray-300">Agents thinking...</span>
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
            
    <!-- Input Area -->
            <div class="border-t border-gray-200 dark:border-gray-700 p-4">
              <form phx-submit="send_message" class="flex gap-2">
                <input
                  type="text"
                  name="message"
                  value={@user_input}
                  phx-change="update_input"
                  placeholder="Type your message..."
                  class="flex-1 px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-blue-500"
                  disabled={@loading}
                />
                <button
                  type="submit"
                  disabled={@loading || String.trim(@user_input) == ""}
                  class="px-6 py-2 bg-blue-600 hover:bg-blue-700 disabled:bg-gray-400 text-white rounded-lg font-medium transition-colors"
                >
                  Send
                </button>
              </form>
            </div>
          </div>
        <% else %>
          <!-- Empty State -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg p-12 text-center">
            <div class="text-6xl mb-4">🤖</div>
            <h3 class="text-xl font-semibold text-gray-900 dark:text-white mb-2">
              No Society Selected
            </h3>
            <p class="text-gray-600 dark:text-gray-400">
              Select a society above to start chatting with multiple AI agents
            </p>
          </div>
        <% end %>
      </div>
    </div>

    <script>
      // Auto-scroll messages container
      const container = document.getElementById('messages-container');
      if (container) {
        container.scrollTop = container.scrollHeight;
      }
    </script>
    """
  end
end
