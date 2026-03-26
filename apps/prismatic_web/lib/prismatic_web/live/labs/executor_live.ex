defmodule PrismaticWeb.Labs.ExecutorLive do
  @moduledoc """
  Interactive Agent & Command Executor - integrated with Labs.

  Provides a real-time interactive interface for:
  - Browsing and searching AIAD agents (400+) and commands (210+)
  - Executing agents with task parameters
  - Executing commands with arguments
  - Viewing execution results with timing and status

  All execution flows through real backend systems:
  - `PrismaticAgents.Tooling.AgentDiscovery.discover/1` for agent discovery
  - `Prismatic.Commands.list_all/0` for command listing
  - `Prismatic.Autonomous.AIADOrchestrator` for command execution
  - `PrismaticAgents` for agent task execution
  """

  use PrismaticWeb, :live_view

  require Logger

  @impl true
  @doc false
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    agents = load_agents()
    commands = load_commands()

    socket =
      socket
      |> assign(:page_title, "Labs - Agent & Command Executor")
      |> assign(:current_page, :labs)
      |> assign(:active_tab, :agents)
      |> assign(:search_query, "")
      |> assign(:agents, agents)
      |> assign(:commands, commands)
      |> assign(:filtered_agents, agents)
      |> assign(:filtered_commands, commands)
      |> assign(:selected_item, nil)
      |> assign(:execution_state, :idle)
      |> assign(:execution_result, nil)
      |> assign(:execution_error, nil)
      |> assign(:execution_start, nil)
      |> assign(:execution_duration_ms, nil)
      |> assign(:task_input, "")
      |> assign(:command_args, "")

    {:ok, socket}
  end

  @impl true
  @doc false
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  # Tab switching
  @impl true
  # Memory Safety: Whitelist for tab atom conversion
  @known_tabs ~w(agents commands)a

  # Memory Safety: Whitelist for item type atom conversion
  @known_item_types ~w(agent command)a

  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    tab_atom = safe_to_tab_atom(tab)

    socket =
      socket
      |> assign(:active_tab, tab_atom)
      |> assign(:selected_item, nil)
      |> assign(:search_query, "")
      |> assign(:execution_state, :idle)
      |> assign(:execution_result, nil)
      |> assign(:execution_error, nil)
      |> assign(:filtered_agents, socket.assigns.agents)
      |> assign(:filtered_commands, socket.assigns.commands)

    {:noreply, socket}
  end

  # Search filtering
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    query_lower = String.downcase(String.trim(query))

    socket =
      socket
      |> assign(:search_query, query)
      |> filter_items(query_lower)

    {:noreply, socket}
  end

  # Select an agent or command
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_item", %{"id" => id, "type" => type}, socket) do
    item =
      case type do
        "agent" ->
          Enum.find(socket.assigns.agents, fn a -> a.id == id end)

        "command" ->
          Enum.find(socket.assigns.commands, fn c -> c.id == id end)
      end

    socket =
      socket
      |> assign(:selected_item, item && Map.put(item, :item_type, safe_to_item_type_atom(type)))
      |> assign(:execution_state, :idle)
      |> assign(:execution_result, nil)
      |> assign(:execution_error, nil)
      |> assign(:task_input, "")
      |> assign(:command_args, "")

    {:noreply, socket}
  end

  # Deselect
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("deselect", _params, socket) do
    socket =
      socket
      |> assign(:selected_item, nil)
      |> assign(:execution_state, :idle)
      |> assign(:execution_result, nil)
      |> assign(:execution_error, nil)

    {:noreply, socket}
  end

  # Execute agent task
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_agent", %{"task" => task}, socket) do
    if String.trim(task) == "" do
      {:noreply, put_flash(socket, :error, "Please enter a task description")}
    else
      socket =
        socket
        |> assign(:execution_state, :running)
        |> assign(:execution_result, nil)
        |> assign(:execution_error, nil)
        |> assign(:execution_start, System.monotonic_time(:millisecond))
        |> assign(:task_input, task)

      send(self(), {:execute_agent_task, socket.assigns.selected_item, task})
      {:noreply, socket}
    end
  end

  # Execute command
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_command", %{"args" => args}, socket) do
    socket =
      socket
      |> assign(:execution_state, :running)
      |> assign(:execution_result, nil)
      |> assign(:execution_error, nil)
      |> assign(:execution_start, System.monotonic_time(:millisecond))
      |> assign(:command_args, args)

    send(self(), {:execute_command, socket.assigns.selected_item, args})
    {:noreply, socket}
  end

  # Clear results
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_results", _params, socket) do
    socket =
      socket
      |> assign(:execution_state, :idle)
      |> assign(:execution_result, nil)
      |> assign(:execution_error, nil)
      |> assign(:execution_duration_ms, nil)

    {:noreply, socket}
  end

  # Async agent execution
  @impl true
  @doc false
  @spec handle_info(term(), Phoenix.LiveView.Socket.t()) :: {:noreply, Phoenix.LiveView.Socket.t()}
  def handle_info({:execute_agent_task, agent, task}, socket) do
    start = socket.assigns.execution_start
    agent_id = agent.id

    result =
      try do
        task_spec = %{
          type: "interactive_execution",
          data: %{
            task: task,
            source: "labs_executor",
            agent_id: agent_id
          }
        }

        PrismaticAgents.execute_task(agent_id, task_spec)
      rescue
        e -> {:error, Exception.message(e)}
      catch
        :exit, reason -> {:error, "Process exited: #{inspect(reason)}"}
      end

    duration = System.monotonic_time(:millisecond) - start

    socket =
      case result do
        {:ok, data} ->
          socket
          |> assign(:execution_state, :completed)
          |> assign(:execution_result, data)
          |> assign(:execution_duration_ms, duration)

        {:error, reason} ->
          socket
          |> assign(:execution_state, :error)
          |> assign(:execution_error, format_error(reason))
          |> assign(:execution_duration_ms, duration)
      end

    {:noreply, socket}
  end

  @doc false
  @spec handle_info(term(), Phoenix.LiveView.Socket.t()) :: {:noreply, Phoenix.LiveView.Socket.t()}
  def handle_info({:execute_command, command, args}, socket) do
    start = socket.assigns.execution_start
    command_name = command.id

    result =
      try do
        Prismatic.Autonomous.AIADOrchestrator.execute_command(command_name, String.split(args))
      rescue
        e -> {:error, Exception.message(e)}
      catch
        :exit, reason -> {:error, "Process exited: #{inspect(reason)}"}
      end

    duration = System.monotonic_time(:millisecond) - start

    socket =
      case result do
        {:ok, data} ->
          socket
          |> assign(:execution_state, :completed)
          |> assign(:execution_result, data)
          |> assign(:execution_duration_ms, duration)

        {:error, reason} ->
          socket
          |> assign(:execution_state, :error)
          |> assign(:execution_error, format_error(reason))
          |> assign(:execution_duration_ms, duration)
      end

    {:noreply, socket}
  end

  @doc false
  @spec handle_info(term(), Phoenix.LiveView.Socket.t()) :: {:noreply, Phoenix.LiveView.Socket.t()}
  def handle_info(_msg, socket), do: {:noreply, socket}

  # ============================================================================
  # Render
  # ============================================================================

  @impl true
  @doc false
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 p-6" data-test="labs-executor-live">
      <%!-- Header --%>
      <div class="max-w-7xl mx-auto mb-8">
        <div class="flex items-center justify-between">
          <div>
            <div class="flex items-center gap-3 mb-2">
              <.link navigate="/labs" class="text-gray-400 hover:text-white transition-colors">
                <.icon name="hero-arrow-left" class="w-5 h-5" />
              </.link>
              <h1 class="text-3xl font-bold text-white">Agent & Command Executor</h1>
            </div>
            <p class="text-gray-400">
              Browse, select, and execute AIAD agents and commands interactively.
            </p>
          </div>
          <div class="flex items-center gap-4 text-sm text-gray-400">
            <div class="flex items-center gap-2">
              <.icon name="hero-cpu-chip" class="w-4 h-4 text-blue-400" />
              <span>{length(@agents)} agents</span>
            </div>
            <div class="flex items-center gap-2">
              <.icon name="hero-command-line" class="w-4 h-4 text-purple-400" />
              <span>{length(@commands)} commands</span>
            </div>
          </div>
        </div>
      </div>

      <div class="max-w-7xl mx-auto">
        <%!-- Tabs --%>
        <div class="flex items-center gap-1 mb-6 border-b border-gray-800">
          <button
            phx-click="switch_tab"
            phx-value-tab="agents"
            class={"px-4 py-3 text-sm font-medium transition-colors border-b-2 #{if @active_tab == :agents, do: "text-blue-400 border-blue-400", else: "text-gray-400 border-transparent hover:text-gray-300"}"}
            data-test="tab-agents"
          >
            <.icon name="hero-cpu-chip" class="w-4 h-4 inline mr-1" /> Agents
          </button>
          <button
            phx-click="switch_tab"
            phx-value-tab="commands"
            class={"px-4 py-3 text-sm font-medium transition-colors border-b-2 #{if @active_tab == :commands, do: "text-purple-400 border-purple-400", else: "text-gray-400 border-transparent hover:text-gray-300"}"}
            data-test="tab-commands"
          >
            <.icon name="hero-command-line" class="w-4 h-4 inline mr-1" /> Commands
          </button>
        </div>

        <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <%!-- Left panel: Search + List --%>
          <div class="lg:col-span-1">
            <%!-- Search bar --%>
            <div class="mb-4">
              <form phx-change="search" phx-submit="search">
                <div class="relative">
                  <.icon
                    name="hero-magnifying-glass"
                    class="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-500"
                  />
                  <input
                    type="text"
                    name="query"
                    value={@search_query}
                    placeholder={"Search #{@active_tab}..."}
                    class="w-full bg-gray-900 border border-gray-700 rounded-lg pl-10 pr-4 py-2.5 text-sm text-white placeholder-gray-500 focus:ring-blue-500 focus:border-blue-500"
                    phx-debounce="200"
                    data-test="search-input"
                  />
                </div>
              </form>
            </div>

            <%!-- Items list --%>
            <div
              class="space-y-1 max-h-[calc(100vh-280px)] overflow-y-auto pr-1"
              data-test="items-list"
            >
              <%= if @active_tab == :agents do %>
                <%= for agent <- @filtered_agents do %>
                  <button
                    phx-click="select_item"
                    phx-value-id={agent.id}
                    phx-value-type="agent"
                    class={"w-full text-left px-3 py-2.5 rounded-lg transition-colors #{if @selected_item && @selected_item.id == agent.id, do: "bg-blue-600/20 border border-blue-500/30", else: "hover:bg-gray-800 border border-transparent"}"}
                    data-test={"agent-item-#{agent.id}"}
                  >
                    <div class="flex items-center gap-2">
                      <.icon name="hero-cpu-chip" class="w-4 h-4 text-blue-400 flex-shrink-0" />
                      <span class="text-sm text-white font-mono truncate">{agent.id}</span>
                    </div>
                    <%= if Map.get(agent, :name) && agent.name != agent.id do %>
                      <p class="text-xs text-gray-500 mt-0.5 ml-6 truncate">{agent.name}</p>
                    <% end %>
                  </button>
                <% end %>
                <%= if @filtered_agents == [] do %>
                  <div class="text-center py-8 text-gray-500 text-sm">
                    No agents found matching "{@search_query}"
                  </div>
                <% end %>
              <% else %>
                <%= for command <- @filtered_commands do %>
                  <button
                    phx-click="select_item"
                    phx-value-id={command.id}
                    phx-value-type="command"
                    class={"w-full text-left px-3 py-2.5 rounded-lg transition-colors #{if @selected_item && @selected_item.id == command.id, do: "bg-purple-600/20 border border-purple-500/30", else: "hover:bg-gray-800 border border-transparent"}"}
                    data-test={"command-item-#{command.id}"}
                  >
                    <div class="flex items-center gap-2">
                      <.icon
                        name="hero-command-line"
                        class="w-4 h-4 text-purple-400 flex-shrink-0"
                      />
                      <span class="text-sm text-white font-mono">{command.name}</span>
                    </div>
                    <p class="text-xs text-gray-500 mt-0.5 ml-6">{command.source}</p>
                  </button>
                <% end %>
                <%= if @filtered_commands == [] do %>
                  <div class="text-center py-8 text-gray-500 text-sm">
                    No commands found matching "{@search_query}"
                  </div>
                <% end %>
              <% end %>
            </div>
          </div>

          <%!-- Right panel: Detail + Execution --%>
          <div class="lg:col-span-2">
            <%= if @selected_item do %>
              <div class="space-y-4">
                <%!-- Selected item info --%>
                <div class="bg-gray-900 rounded-lg border border-gray-800 p-5">
                  <div class="flex items-center justify-between mb-4">
                    <div class="flex items-center gap-3">
                      <div class={"w-10 h-10 rounded-lg flex items-center justify-center #{if @selected_item.item_type == :agent, do: "bg-blue-600/20", else: "bg-purple-600/20"}"}>
                        <.icon
                          name={
                            if @selected_item.item_type == :agent,
                              do: "hero-cpu-chip",
                              else: "hero-command-line"
                          }
                          class={"w-5 h-5 #{if @selected_item.item_type == :agent, do: "text-blue-400", else: "text-purple-400"}"}
                        />
                      </div>
                      <div>
                        <h3 class="text-lg font-semibold text-white font-mono">
                          {if @selected_item.item_type == :command, do: "/#{@selected_item.id}", else: @selected_item.id}
                        </h3>
                        <p class="text-xs text-gray-500">
                          {String.capitalize(to_string(@selected_item.item_type))} &bull; {Map.get(
                            @selected_item,
                            :source,
                            "aiad"
                          )}
                        </p>
                      </div>
                    </div>
                    <button
                      phx-click="deselect"
                      class="text-gray-500 hover:text-white transition-colors"
                    >
                      <.icon name="hero-x-mark" class="w-5 h-5" />
                    </button>
                  </div>

                  <%!-- Metadata --%>
                  <div class="grid grid-cols-1 sm:grid-cols-2 gap-4 text-sm">
                    <%= if Map.get(@selected_item, :name) do %>
                      <div>
                        <span class="text-gray-500">Name:</span>
                        <span class="text-gray-300 ml-2">{@selected_item.name}</span>
                      </div>
                    <% end %>
                    <%= if Map.get(@selected_item, :path) do %>
                      <div>
                        <span class="text-gray-500">Path:</span>
                        <span class="text-gray-300 ml-2 font-mono text-xs">{@selected_item.path}</span>
                      </div>
                    <% end %>
                    <%= if Map.get(@selected_item, :capabilities) do %>
                      <div class="col-span-2">
                        <span class="text-gray-500">Capabilities:</span>
                        <div class="flex flex-wrap gap-1 mt-1">
                          <%= for cap <- @selected_item.capabilities do %>
                            <span class="px-2 py-0.5 bg-blue-600/20 text-blue-300 text-xs rounded">
                              {cap}
                            </span>
                          <% end %>
                        </div>
                      </div>
                    <% end %>
                    <%= if Map.get(@selected_item, :domains) do %>
                      <div class="col-span-2">
                        <span class="text-gray-500">Domains:</span>
                        <div class="flex flex-wrap gap-1 mt-1">
                          <%= for domain <- @selected_item.domains do %>
                            <span class="px-2 py-0.5 bg-green-600/20 text-green-300 text-xs rounded">
                              {domain}
                            </span>
                          <% end %>
                        </div>
                      </div>
                    <% end %>
                  </div>
                </div>

                <%!-- Execution form --%>
                <div class="bg-gray-900 rounded-lg border border-gray-800 p-5">
                  <h4 class="text-sm font-semibold text-white mb-3">
                    <.icon name="hero-play" class="w-4 h-4 inline mr-1" /> Execute
                  </h4>

                  <%= if @selected_item.item_type == :agent do %>
                    <form phx-submit="execute_agent">
                      <div class="space-y-3">
                        <div>
                          <label class="text-xs text-gray-400 block mb-1">Task Description</label>
                          <textarea
                            name="task"
                            rows="3"
                            placeholder="Describe the task for this agent..."
                            class="w-full bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm text-white placeholder-gray-500 focus:ring-blue-500 focus:border-blue-500"
                            data-test="task-input"
                          ><%= @task_input %></textarea>
                        </div>
                        <button
                          type="submit"
                          disabled={@execution_state == :running}
                          class={"px-4 py-2 rounded-lg text-sm font-medium transition-colors #{if @execution_state == :running, do: "bg-gray-700 text-gray-400 cursor-not-allowed", else: "bg-blue-600 hover:bg-blue-700 text-white"}"}
                          data-test="execute-button"
                        >
                          <%= if @execution_state == :running do %>
                            <.icon
                              name="hero-arrow-path"
                              class="w-4 h-4 inline mr-1 animate-spin"
                            /> Running...
                          <% else %>
                            <.icon name="hero-play" class="w-4 h-4 inline mr-1" /> Execute Agent
                          <% end %>
                        </button>
                      </div>
                    </form>
                  <% else %>
                    <form phx-submit="execute_command">
                      <div class="space-y-3">
                        <div>
                          <label class="text-xs text-gray-400 block mb-1">
                            Arguments (space-separated)
                          </label>
                          <input
                            type="text"
                            name="args"
                            value={@command_args}
                            placeholder="arg1 arg2 ..."
                            class="w-full bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm text-white placeholder-gray-500 focus:ring-purple-500 focus:border-purple-500"
                            data-test="args-input"
                          />
                        </div>
                        <button
                          type="submit"
                          disabled={@execution_state == :running}
                          class={"px-4 py-2 rounded-lg text-sm font-medium transition-colors #{if @execution_state == :running, do: "bg-gray-700 text-gray-400 cursor-not-allowed", else: "bg-purple-600 hover:bg-purple-700 text-white"}"}
                          data-test="execute-button"
                        >
                          <%= if @execution_state == :running do %>
                            <.icon
                              name="hero-arrow-path"
                              class="w-4 h-4 inline mr-1 animate-spin"
                            /> Running...
                          <% else %>
                            <.icon name="hero-play" class="w-4 h-4 inline mr-1" /> Execute Command
                          <% end %>
                        </button>
                      </div>
                    </form>
                  <% end %>
                </div>

                <%!-- Results --%>
                <%= if @execution_state in [:completed, :error] do %>
                  <div
                    class={"bg-gray-900 rounded-lg border p-5 #{if @execution_state == :completed, do: "border-green-500/30", else: "border-red-500/30"}"}
                    data-test="execution-result"
                  >
                    <div class="flex items-center justify-between mb-3">
                      <div class="flex items-center gap-2">
                        <%= if @execution_state == :completed do %>
                          <.icon name="hero-check-circle" class="w-5 h-5 text-green-400" />
                          <span class="text-sm font-semibold text-green-400">Completed</span>
                        <% else %>
                          <.icon name="hero-exclamation-triangle" class="w-5 h-5 text-red-400" />
                          <span class="text-sm font-semibold text-red-400">Error</span>
                        <% end %>
                        <%= if @execution_duration_ms do %>
                          <span class="text-xs text-gray-500">
                            ({format_duration(@execution_duration_ms)})
                          </span>
                        <% end %>
                      </div>
                      <button
                        phx-click="clear_results"
                        class="text-gray-500 hover:text-white text-xs transition-colors"
                      >
                        Clear
                      </button>
                    </div>

                    <%= if @execution_state == :completed do %>
                      <pre class="bg-gray-950 rounded p-3 text-xs text-gray-300 font-mono overflow-x-auto max-h-96 overflow-y-auto whitespace-pre-wrap"><%= format_result(@execution_result) %></pre>
                    <% else %>
                      <div class="bg-red-950/30 rounded p-3 text-sm text-red-300">
                        {@execution_error}
                      </div>
                    <% end %>
                  </div>
                <% end %>
              </div>
            <% else %>
              <%!-- Empty state --%>
              <div class="flex items-center justify-center h-96 bg-gray-900 rounded-lg border border-gray-800">
                <div class="text-center">
                  <.icon
                    name={
                      if @active_tab == :agents,
                        do: "hero-cpu-chip",
                        else: "hero-command-line"
                    }
                    class="w-12 h-12 text-gray-700 mx-auto mb-4"
                  />
                  <h3 class="text-lg font-medium text-gray-500 mb-1">
                    Select {if @active_tab == :agents, do: "an agent", else: "a command"}
                  </h3>
                  <p class="text-sm text-gray-600">
                    Choose from the list to view details and execute interactively
                  </p>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp load_agents do
    case PrismaticAgents.Tooling.AgentDiscovery.discover(%{}) do
      {:ok, agents} ->
        agents
        |> Enum.sort_by(& &1.agent_id)
        |> Enum.map(fn a ->
          %{
            id: a.agent_id,
            name: Map.get(a, :name, a.agent_id),
            capabilities: Map.get(a, :capabilities, []),
            domains: Map.get(a, :domains, []),
            type: Map.get(a, :type, "agent"),
            source: :aiad
          }
        end)

      {:error, _} ->
        []
    end
  rescue
    _ -> []
  end

  defp load_commands do
    Enum.sort_by(Prismatic.Commands.list_all(), & &1.id)
  rescue
    _ -> []
  end

  defp filter_items(socket, "") do
    socket
    |> assign(:filtered_agents, socket.assigns.agents)
    |> assign(:filtered_commands, socket.assigns.commands)
  end

  defp filter_items(socket, query) do
    filtered_agents =
      Enum.filter(socket.assigns.agents, fn agent ->
        id_match = String.contains?(String.downcase(agent.id), query)
        name_match = String.contains?(String.downcase(Map.get(agent, :name, "")), query)

        cap_match =
          Enum.any?(Map.get(agent, :capabilities, []), fn cap ->
            String.contains?(String.downcase(cap), query)
          end)

        id_match || name_match || cap_match
      end)

    filtered_commands =
      Enum.filter(socket.assigns.commands, fn cmd ->
        String.contains?(String.downcase(cmd.id), query) ||
          String.contains?(String.downcase(Map.get(cmd, :name, "")), query)
      end)

    socket
    |> assign(:filtered_agents, filtered_agents)
    |> assign(:filtered_commands, filtered_commands)
  end

  defp format_error(error) when is_binary(error), do: error
  defp format_error({:unknown_command, cmd}), do: "Unknown command: #{cmd}"
  defp format_error(:not_found), do: "Agent not found or not running"
  defp format_error(:orchestrator_not_available), do: "AIAD Orchestrator is not available"
  defp format_error(error), do: inspect(error)

  defp format_result(result) when is_binary(result), do: result
  defp format_result(result) when is_map(result), do: Jason.encode!(result, pretty: true)
  defp format_result(result), do: inspect(result, pretty: true, limit: :infinity)

  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1000, 1)}s"
  defp format_duration(ms), do: "#{div(ms, 60_000)}m #{rem(div(ms, 1000), 60)}s"

  defp safe_to_tab_atom(tab) when is_binary(tab) do
    tab_atoms = Enum.into(@known_tabs, %{}, fn a -> {Atom.to_string(a), a} end)
    Map.get(tab_atoms, tab, :agents)
  end

  defp safe_to_item_type_atom(type) when is_binary(type) do
    type_atoms = Enum.into(@known_item_types, %{}, fn a -> {Atom.to_string(a), a} end)
    Map.get(type_atoms, type, :agent)
  end
end
