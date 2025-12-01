defmodule PrismaticWeb.AgentManagementLive do
  @moduledoc """
  Agent Management Dashboard - Lifecycle Operations.

  Provides comprehensive agent lifecycle management:
  - Create new agents with specifications
  - Configure existing agents
  - Start/stop/restart agents
  - Delete agents
  - Bulk operations
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Contexts.AgentManagement

  require Logger

  @refresh_interval to_timeout(second: 10)

  ## LiveView Callbacks

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.AgentPubSub, "agent:updates")
      schedule_refresh()
    end

    socket =
      socket
      |> assign(:page_title, "Agent Management")
      |> assign(:selected_action, nil)
      |> assign(:selected_agent, nil)
      |> assign(:show_create_form, false)
      |> assign(:show_edit_form, false)
      |> assign(:form_errors, %{})
      |> load_agents()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _uri, socket) do
    action = Map.get(params, "action")
    agent_id = Map.get(params, "agent_id")

    socket =
      socket
      |> assign(:selected_action, action)
      |> assign(:selected_agent, agent_id)
      |> maybe_load_agent_for_edit(agent_id)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("show_create_form", _params, socket) do
    {:noreply, assign(socket, show_create_form: true, form_errors: %{})}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("hide_create_form", _params, socket) do
    {:noreply, assign(socket, show_create_form: false, form_errors: %{})}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_agent", params, socket) do
    case validate_and_create_agent(params) do
      {:ok, _pid} ->
        socket =
          socket
          |> load_agents()
          |> assign(show_create_form: false, form_errors: %{})
          |> put_flash(:info, "Agent created successfully")

        {:noreply, socket}

      {:error, errors} ->
        {:noreply, assign(socket, form_errors: errors)}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_agent", %{"agent_id" => agent_id}, socket) do
    case AgentManagement.update_agent_status(agent_id, "active") do
      {:ok, _agent} ->
        socket =
          socket
          |> load_agents()
          |> put_flash(:info, "Agent #{agent_id} activated")

        {:noreply, socket}

      {:error, :not_found} ->
        {:noreply, put_flash(socket, :error, "Agent not found")}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Failed to activate agent")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stop_agent", %{"agent_id" => agent_id}, socket) do
    case AgentManagement.update_agent_status(agent_id, "idle") do
      {:ok, _agent} ->
        socket =
          socket
          |> load_agents()
          |> put_flash(:info, "Agent #{agent_id} stopped")

        {:noreply, socket}

      {:error, :not_found} ->
        {:noreply, put_flash(socket, :error, "Agent not found")}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Failed to stop agent")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("delete_agent", %{"agent_id" => agent_id}, socket) do
    case AgentManagement.delete_agent_by_id(agent_id) do
      {:ok, _deleted_agent} ->
        socket =
          socket
          |> load_agents()
          |> put_flash(:info, "Agent deleted successfully")

        {:noreply, socket}

      {:error, :not_found} ->
        {:noreply, put_flash(socket, :error, "Agent not found")}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Failed to delete agent")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_agents", _params, socket) do
    socket =
      socket
      |> load_agents()
      |> put_flash(:info, "Agents refreshed")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("sync_claude_agents", _params, socket) do
    case AgentManagement.sync_claude_agents() do
      %{successful: successful, failed: failed, skipped: skipped} ->
        message = "Sync completed: #{successful} created/updated, #{failed} failed, #{skipped} skipped"

        socket =
          socket
          |> load_agents()
          |> put_flash(:info, message)

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Sync failed: #{reason}")}
    end
  end

  @impl true
  def handle_info(:refresh, socket) do
    schedule_refresh()
    {:noreply, load_agents(socket)}
  end

  @impl true
  def handle_info({:agent_update, _data}, socket) do
    {:noreply, load_agents(socket)}
  end

  ## Private Functions

  defp load_agents(socket) do
    agents = AgentManagement.list_agents()
    stats = AgentManagement.get_agent_stats()

    socket
    |> assign(:agents, agents)
    |> assign(:stats, stats)
    |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
  end

  defp maybe_load_agent_for_edit(socket, nil), do: socket

  defp maybe_load_agent_for_edit(socket, agent_id) do
    case AgentManagement.get_agent(agent_id) do
      {:ok, agent} ->
        assign(socket, :agent_for_edit, agent)

      {:error, :not_found} ->
        socket
        |> assign(:agent_for_edit, nil)
        |> put_flash(:error, "Agent not found")
    end
  end

  defp validate_and_create_agent(params) do
    case AgentManagement.validate_agent_params(params) do
      :ok ->
        attrs = %{
          agent_key: String.trim(params["agent_key"]),
          name: String.trim(params["name"]),
          type: String.trim(params["type"]),
          status: "active",
          version: params["version"] || "1.0.0",
          capabilities: parse_capabilities(params["capabilities"]),
          configuration: parse_configuration(params["configuration"]),
          metadata: %{
            created_via: "web_ui",
            created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
            description: params["description"]
          },
          specialization_domain: params["specialization_domain"],
          hierarchy_level: String.to_integer(params["hierarchy_level"] || "0"),
          health_score: 1.0,
          last_health_check_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

        AgentManagement.create_agent(attrs)

      {:error, errors} ->
        {:error, %{general: Enum.join(errors, ", ")}}
    end
  end

  defp parse_capabilities(nil), do: %{}
  defp parse_capabilities(""), do: %{}

  defp parse_capabilities(capabilities_str) do
    capabilities_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&(&1 != ""))
    |> Map.new(&{&1, true})
  end

  defp parse_configuration(nil), do: %{}
  defp parse_configuration(""), do: %{}

  defp parse_configuration(config_str) do
    Jason.decode!(config_str)
  rescue
    _ -> %{"raw_config" => config_str}
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  @doc false
  defp status_badge_class(:idle),
    do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300 text-xs font-medium px-2.5 py-0.5 rounded"

  defp status_badge_class(:busy),
    do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300 text-xs font-medium px-2.5 py-0.5 rounded"

  defp status_badge_class(:error),
    do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300 text-xs font-medium px-2.5 py-0.5 rounded"

  defp status_badge_class(_),
    do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300 text-xs font-medium px-2.5 py-0.5 rounded"

  defp format_datetime(nil), do: "N/A"

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end
end
