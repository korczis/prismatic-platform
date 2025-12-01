defmodule PrismaticWeb.Societies.SocietyLive do
  @moduledoc """
  IRC-like LiveView for Society investigation rooms.

  Provides real-time chat interface with:
  - Live message streaming via Phoenix.PubSub
  - Agent status updates and role badges
  - Slash command execution
  - Progress tracking visualization
  - Snapshot and replay capabilities

  ## Architecture

  Subscribes to `society:<society_id>` PubSub topic and handles 11 event types:
  - `:society_started` - Society initialization
  - `:agent_joined` - Agent assignment
  - `:message_sent` - Chat message
  - `:command_executed` - Slash command result
  - `:progress_updated` - Workflow progress
  - `:snapshot_created` - State snapshot
  - `:society_paused` - Society paused
  - `:society_resumed` - Society resumed
  - `:society_completed` - Society completed
  - `:agent_status_changed` - Agent status update
  - `:ir_loaded` - LLM-IR workflow loaded

  ## Usage

      # Route configuration
      live "/societies/:society_id", SocietyLive, :show

      # Access: http://localhost:4000/societies/uuid-123

  """

  use PrismaticWeb, :live_view
  use PrismaticWeb.Components.DashboardComponents

  alias Prismatic.Catch.Society.Instance, as: SocietyInstance

  require Logger

  # Require authentication for society access
  on_mount {PrismaticWeb.AuthHooks, :require_authenticated_user}

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"society_id" => society_id}, _session, socket) do
    if connected?(socket) do
      # Subscribe to society-specific events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "society:#{society_id}")
      Logger.debug("Subscribed to society:#{society_id}")

      # Load initial data from Society.Instance GenServer
      initial_state =
        case Registry.lookup(Prismatic.SocietyRegistry, society_id) do
          [{pid, _}] ->
            case SocietyInstance.get_state(pid) do
              {:ok, state} -> state
              {:error, _reason} -> nil
            end

          [] ->
            nil
        end

      socket =
        socket
        |> assign(:page_title, "Society Investigation Room")
        |> assign(:current_page, :societies)
        |> assign(:society_id, society_id)
        |> assign(:society, initial_state)
        |> assign(:messages, Map.get(initial_state, :chat_buffer, []))
        |> assign(:agents, Map.get(initial_state, :agents, %{}))
        |> assign(:status, Map.get(initial_state, :status, :initializing))
        |> assign(:progress, 0)
        |> assign(:command_input, "")
        |> assign(:command_history, [])
        |> assign(:history_index, -1)
        |> assign(:loading, false)
        |> assign(:error, nil)

      {:ok, socket}
    else
      socket =
        socket
        |> assign(:society_id, society_id)
        |> assign(:loading, true)

      {:ok, socket}
    end
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  ## Event Handlers - User Actions

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("send_message", %{"message" => content}, socket) do
    content = String.trim(content)

    socket =
      if String.starts_with?(content, "/") do
        # Slash command
        handle_slash_command(content, socket)
      else
        # Regular chat message
        send_chat_message(content, socket)
      end

    {:noreply, assign(socket, :command_input, "")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_input", %{"value" => value}, socket) do
    {:noreply, assign(socket, :command_input, value)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("navigate_history", %{"direction" => "up"}, socket) do
    history = socket.assigns.command_history
    index = socket.assigns.history_index

    new_index = min(index + 1, length(history) - 1)

    command =
      if new_index >= 0 and new_index < length(history) do
        Enum.at(history, new_index)
      else
        ""
      end

    socket =
      socket
      |> assign(:history_index, new_index)
      |> assign(:command_input, command)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("navigate_history", %{"direction" => "down"}, socket) do
    history = socket.assigns.command_history
    index = socket.assigns.history_index

    new_index = max(index - 1, -1)

    command =
      if new_index >= 0 do
        Enum.at(history, new_index)
      else
        ""
      end

    socket =
      socket
      |> assign(:history_index, new_index)
      |> assign(:command_input, command)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_state", _params, socket) do
    society_id = socket.assigns.society_id

    socket =
      case Registry.lookup(Prismatic.SocietyRegistry, society_id) do
        [{pid, _}] ->
          case SocietyInstance.get_state(pid) do
            {:ok, state} ->
              socket
              |> assign(:society, state)
              |> assign(:agents, state.agents)
              |> assign(:status, state.status)
              |> put_flash(:info, "State refreshed")

            {:error, reason} ->
              put_flash(socket, :error, "Failed to refresh: #{inspect(reason)}")
          end

        [] ->
          put_flash(socket, :error, "Society instance not running")
      end

    {:noreply, socket}
  end

  ## PubSub Event Handlers

  @impl true
  def handle_info({:society_started, society_id, metadata}, socket) do
    Logger.info("Society started: #{society_id}")

    socket =
      socket
      |> assign(:status, :active)
      |> add_system_message("Society started: #{Map.get(metadata, :name, society_id)}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:agent_joined, _society_id, agent_id, role}, socket) do
    Logger.info("Agent joined: #{agent_id} (#{role})")

    agent_info = %{
      id: agent_id,
      role: role,
      status: :active,
      joined_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    socket =
      socket
      |> update(:agents, fn agents -> Map.put(agents, agent_id, agent_info) end)
      |> add_system_message("Agent #{agent_id} joined as #{role}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:message_sent, _society_id, message}, socket) do
    socket =
      update(socket, :messages, fn messages ->
        Enum.take([message | messages], 100)
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:command_executed, _society_id, command, result}, socket) do
    Logger.info("Command executed: #{command} -> #{inspect(result)}")

    result_text =
      case result do
        {:ok, data} -> "Command succeeded: #{inspect(data)}"
        {:error, reason} -> "Command failed: #{inspect(reason)}"
      end

    socket = add_system_message(socket, result_text)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:progress_updated, _society_id, progress}, socket) do
    {:noreply, assign(socket, :progress, progress)}
  end

  @impl true
  def handle_info({:snapshot_created, _society_id, snapshot_id}, socket) do
    socket = add_system_message(socket, "Snapshot created: #{snapshot_id}")
    {:noreply, socket}
  end

  @impl true
  def handle_info({:society_paused, _society_id, reason}, socket) do
    socket =
      socket
      |> assign(:status, :paused)
      |> add_system_message("Society paused: #{reason}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:society_resumed, _society_id}, socket) do
    socket =
      socket
      |> assign(:status, :active)
      |> add_system_message("Society resumed")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:society_completed, _society_id, summary}, socket) do
    socket =
      socket
      |> assign(:status, :completed)
      |> add_system_message("Society completed: #{summary}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:agent_status_changed, _society_id, agent_id, new_status}, socket) do
    socket =
      update(socket, :agents, fn agents ->
        Map.update(agents, agent_id, %{}, fn agent ->
          Map.put(agent, :status, new_status)
        end)
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:ir_loaded, _society_id, ir}, socket) do
    socket =
      socket
      |> assign(:ir, ir)
      |> add_system_message("LLM-IR workflow loaded: #{ir.name}")

    {:noreply, socket}
  end

  ## Private Functions - Slash Commands

  defp handle_slash_command(content, socket) do
    [command | args] = String.split(content, " ", parts: 2)
    command = String.downcase(command)
    args = if args == [], do: %{}, else: parse_args(List.first(args))

    society_id = socket.assigns.society_id

    # Add to command history
    socket =
      update(socket, :command_history, fn history ->
        Enum.take([content | history], 50)
      end)

    case Registry.lookup(Prismatic.SocietyRegistry, society_id) do
      [{pid, _}] ->
        result =
          case command do
            "/investigate" -> SocietyInstance.execute_command(pid, :investigate, args)
            "/assign" -> SocietyInstance.execute_command(pid, :assign_agent, args)
            "/snapshot" -> SocietyInstance.execute_command(pid, :create_snapshot, args)
            "/pause" -> SocietyInstance.pause(pid, Map.get(args, :reason) || "user request")
            "/resume" -> SocietyInstance.resume(pid)
            "/status" -> get_status(pid)
            "/help" -> {:ok, help_text()}
            _ -> {:error, "Unknown command: #{command}"}
          end

        socket =
          case result do
            {:ok, data} ->
              add_system_message(socket, "#{command} succeeded: #{inspect(data)}")

            {:error, reason} ->
              socket
              |> assign(:error, reason)
              |> add_system_message("#{command} failed: #{inspect(reason)}", :error)
          end

        socket

      [] ->
        socket
        |> assign(:error, "Society instance not running")
        |> add_system_message("Error: Society instance not running", :error)
    end
  end

  defp send_chat_message(content, socket) do
    society_id = socket.assigns.society_id

    # Get authenticated user ID from socket assigns
    user_id = socket.assigns.current_user.id

    message_params = %{
      sender_type: :user,
      sender_id: "user-#{user_id}",
      content: content,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    case Registry.lookup(Prismatic.SocietyRegistry, society_id) do
      [{pid, _}] ->
        case SocietyInstance.send_message(pid, message_params) do
          {:ok, _message_id} ->
            socket

          {:error, reason} ->
            socket
            |> assign(:error, reason)
            |> put_flash(:error, "Failed to send message: #{inspect(reason)}")
        end

      [] ->
        socket
        |> assign(:error, "Society instance not running")
        |> put_flash(:error, "Society instance not running")
    end
  end

  defp add_system_message(socket, content, type \\ :info) do
    message = %{
      id: Ecto.UUID.generate(),
      sender_type: :system,
      sender_id: "system",
      content: content,
      type: type,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    update(socket, :messages, fn messages ->
      Enum.take([message | messages], 100)
    end)
  end

  # Safe argument parsing with whitelist
  @allowed_arg_keys ~w(name type status mode debug timeout retries)a
  @allowed_arg_strings Enum.map(@allowed_arg_keys, &Atom.to_string/1)

  defp parse_args(args_string) do
    # Simple key=value parser with atom whitelist
    args_string
    |> String.split()
    |> Enum.reduce(%{}, fn pair, acc ->
      case String.split(pair, "=", parts: 2) do
        [key, value] ->
          # Only allow whitelisted keys to prevent memory exhaustion
          if key in @allowed_arg_strings do
            Map.put(acc, String.to_existing_atom(key), value)
          else
            # Unknown keys are kept as strings
            Map.put(acc, key, value)
          end

        _ ->
          acc
      end
    end)
  end

  defp get_status(pid) do
    case SocietyInstance.get_state(pid) do
      {:ok, state} ->
        {:ok,
         %{
           status: state.status,
           agents: map_size(state.agents),
           messages: length(state.chat_buffer),
           uptime: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(state.started_at)
         }}

      error ->
        error
    end
  end

  defp help_text do
    """
    Available commands:
    /investigate <params> - Start investigation workflow
    /assign agent_id=<id> role=<role> - Assign agent to task
    /snapshot name=<name> - Create state snapshot
    /pause [reason=<reason>] - Pause society
    /resume - Resume paused society
    /status - Get current status
    /help - Show this help
    """
  end

  ## Template

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="flex h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Agent Sidebar -->
      <.agent_sidebar agents={@agents} />
      
    <!-- Main Chat Area -->
      <div class="flex-1 flex flex-col">
        <!-- Header -->
        <.chat_header
          society_id={@society_id}
          status={@status}
          progress={@progress}
          on_refresh={JS.push("refresh_state")}
        />
        
    <!-- Messages -->
        <div
          id="chat-messages"
          class="flex-1 overflow-y-auto p-4 space-y-4"
          phx-hook="AutoScroll"
        >
          <%= for message <- Enum.reverse(@messages) do %>
            <.message_bubble message={message} />
          <% end %>
        </div>
        
    <!-- Input Area -->
        <.chat_input
          value={@command_input}
          on_send={JS.push("send_message")}
          on_update={JS.push("update_input")}
          placeholder="Type a message or /command..."
        />
      </div>
      
    <!-- Progress Panel (if IR loaded) -->
      <%= if @ir do %>
        <.progress_panel ir={@ir} progress={@progress} />
      <% end %>
    </div>
    """
  end

  ## UI Components

  defp agent_sidebar(assigns) do
    ~H"""
    <div class="w-64 bg-white dark:bg-gray-800 border-r border-gray-200 dark:border-gray-700 flex flex-col">
      <div class="p-4 border-b border-gray-200 dark:border-gray-700">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
          Agents
        </h2>
        <p class="text-sm text-gray-500 dark:text-gray-400">
          {map_size(@agents)} active
        </p>
      </div>

      <div class="flex-1 overflow-y-auto p-4 space-y-3">
        <%= if map_size(@agents) == 0 do %>
          <p class="text-sm text-gray-500 dark:text-gray-400 text-center py-8">
            No agents assigned
          </p>
        <% else %>
          <%= for {agent_id, agent} <- @agents do %>
            <.agent_card agent_id={agent_id} agent={agent} />
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  defp agent_card(assigns) do
    ~H"""
    <div class="p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
      <div class="flex items-center justify-between mb-2">
        <span class="text-sm font-medium text-gray-900 dark:text-white">
          {@agent_id}
        </span>
        <.agent_status_badge status={Map.get(@agent, :status, :unknown)} />
      </div>

      <.role_badge role={Map.get(@agent, :role, :unknown)} />

      <%= if Map.get(@agent, :domain) do %>
        <div class="mt-2">
          <span class="text-xs px-2 py-1 bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300 rounded">
            {@agent.domain}
          </span>
        </div>
      <% end %>
    </div>
    """
  end

  defp agent_status_badge(assigns) do
    {color, label} =
      case assigns.status do
        :active -> {"green", "Active"}
        :idle -> {"yellow", "Idle"}
        :busy -> {"blue", "Busy"}
        :offline -> {"gray", "Offline"}
        :error -> {"red", "Error"}
        _ -> {"gray", "Unknown"}
      end

    assigns = assigns |> assign(:color, color) |> assign(:label, label)

    ~H"""
    <span class={"inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-#{@color}-100 text-#{@color}-800 dark:bg-#{@color}-900 dark:text-#{@color}-300"}>
      {@label}
    </span>
    """
  end

  defp role_badge(assigns) do
    {color, icon} =
      case assigns.role do
        :coordinator -> {"blue", "🎯"}
        :analyst -> {"purple", "📊"}
        :specialist -> {"green", "🎓"}
        :researcher -> {"yellow", "🔍"}
        _ -> {"gray", "🤖"}
      end

    assigns = assigns |> assign(:color, color) |> assign(:icon, icon)

    ~H"""
    <span class={"inline-flex items-center px-2 py-1 rounded text-xs font-medium bg-#{@color}-100 text-#{@color}-800 dark:bg-#{@color}-900 dark:text-#{@color}-300"}>
      {@icon} {@role |> to_string() |> String.capitalize()}
    </span>
    """
  end

  defp chat_header(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700 p-4">
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-xl font-bold text-gray-900 dark:text-white">
            Society Investigation Room
          </h1>
          <p class="text-sm text-gray-500 dark:text-gray-400">
            ID: {@society_id}
          </p>
        </div>

        <div class="flex items-center space-x-4">
          <.society_status_badge status={@status} />

          <%= if @progress > 0 do %>
            <div class="flex items-center space-x-2">
              <span class="text-sm text-gray-600 dark:text-gray-400">
                Progress: {@progress}%
              </span>
              <div class="w-32 h-2 bg-gray-200 dark:bg-gray-700 rounded-full">
                <div
                  class="h-2 bg-blue-600 dark:bg-blue-500 rounded-full transition-all"
                  style={"width: #{@progress}%"}
                >
                </div>
              </div>
            </div>
          <% end %>

          <button
            phx-click={@on_refresh}
            class="p-2 text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200"
            title="Refresh"
          >
            <.icon name="hero-arrow-path" class="w-5 h-5" />
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp society_status_badge(assigns) do
    {color, label} =
      case assigns.status do
        :active -> {"green", "Active"}
        :paused -> {"yellow", "Paused"}
        :completed -> {"blue", "Completed"}
        :failed -> {"red", "Failed"}
        :cancelled -> {"gray", "Cancelled"}
        _ -> {"gray", "Initializing"}
      end

    assigns = assigns |> assign(:color, color) |> assign(:label, label)

    ~H"""
    <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-#{@color}-100 text-#{@color}-800 dark:bg-#{@color}-900 dark:text-#{@color}-300"}>
      {@label}
    </span>
    """
  end

  defp message_bubble(assigns) do
    ~H"""
    <div class={[
      "flex",
      if(Map.get(@message, :sender_type) == :user, do: "justify-end", else: "justify-start")
    ]}>
      <div class={[
        "max-w-xl px-4 py-2 rounded-lg",
        case Map.get(@message, :sender_type) do
          :user -> "bg-blue-600 text-white"
          :system -> "bg-gray-200 dark:bg-gray-700 text-gray-900 dark:text-gray-100"
          :agent -> "bg-green-100 dark:bg-green-900 text-gray-900 dark:text-gray-100"
          _ -> "bg-gray-100 dark:bg-gray-800 text-gray-900 dark:text-gray-100"
        end
      ]}>
        <div class="flex items-center space-x-2 mb-1">
          <span class="text-xs font-medium opacity-75">
            {format_sender(@message)}
          </span>
          <span class="text-xs opacity-50">
            {format_timestamp(Map.get(@message, :timestamp))}
          </span>
        </div>
        <p class="text-sm">{Map.get(@message, :content)}</p>
      </div>
    </div>
    """
  end

  defp chat_input(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 border-t border-gray-200 dark:border-gray-700 p-4">
      <form phx-submit={@on_send} class="flex space-x-2">
        <input
          id="society-chat-input"
          type="text"
          name="message"
          value={@value}
          phx-change={@on_update}
          phx-hook="CommandInput"
          placeholder={@placeholder}
          class="flex-1 px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg focus:ring-2 focus:ring-blue-500 dark:bg-gray-700 dark:text-white"
          autocomplete="off"
        />
        <button
          type="submit"
          class="px-6 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 focus:ring-2 focus:ring-blue-500"
        >
          Send
        </button>
      </form>
      <p class="text-xs text-gray-500 dark:text-gray-400 mt-2">
        Type /help for available commands
      </p>
    </div>
    """
  end

  defp progress_panel(assigns) do
    ~H"""
    <div class="w-80 bg-white dark:bg-gray-800 border-l border-gray-200 dark:border-gray-700 flex flex-col">
      <div class="p-4 border-b border-gray-200 dark:border-gray-700">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
          Workflow Progress
        </h2>
        <p class="text-sm text-gray-500 dark:text-gray-400">
          {@ir.name}
        </p>
      </div>

      <div class="flex-1 overflow-y-auto p-4">
        <div class="space-y-3">
          <%= for {step, index} <- Enum.with_index(@ir.steps || []) do %>
            <.progress_step step={step} index={index} current_progress={@progress} />
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp progress_step(assigns) do
    step_progress = assigns.index * (100 / max(length(assigns.ir.steps || []), 1))
    completed = assigns.current_progress >= step_progress

    assigns = assign(assigns, :completed, completed)

    ~H"""
    <div class={[
      "p-3 rounded-lg border",
      if(@completed,
        do: "bg-green-50 border-green-200 dark:bg-green-900 dark:border-green-700",
        else: "bg-gray-50 border-gray-200 dark:bg-gray-700 dark:border-gray-600"
      )
    ]}>
      <div class="flex items-center space-x-2">
        <%= if @completed do %>
          <.icon name="hero-check-circle" class="w-5 h-5 text-green-600 dark:text-green-400" />
        <% else %>
          <div class="w-5 h-5 rounded-full border-2 border-gray-300 dark:border-gray-600"></div>
        <% end %>
        <span class="text-sm font-medium text-gray-900 dark:text-white">
          {Map.get(@step, :name, "Step #{@index + 1}")}
        </span>
      </div>
    </div>
    """
  end

  ## Helper Functions

  defp format_sender(message) do
    case Map.get(message, :sender_type) do
      :user -> "You"
      :system -> "System"
      :agent -> Map.get(message, :sender_id) || "Agent"
      _ -> "Unknown"
    end
  end

  defp format_timestamp(nil), do: ""

  defp format_timestamp(timestamp) do
    case DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(timestamp, :second) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> Calendar.strftime(timestamp, "%Y-%m-%d %H:%M")
    end
  end
end
