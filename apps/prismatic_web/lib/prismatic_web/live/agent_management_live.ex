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

  alias PrismaticAgents
  alias PrismaticAgents.Registry

  require Logger

  @refresh_interval :timer.seconds(10)

  ## LiveView Callbacks

  @impl true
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
  def handle_event("show_create_form", _params, socket) do
    {:noreply, assign(socket, show_create_form: true, form_errors: %{})}
  end

  @impl true
  def handle_event("hide_create_form", _params, socket) do
    {:noreply, assign(socket, show_create_form: false, form_errors: %{})}
  end

  @impl true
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
  def handle_event("start_agent", %{"agent_id" => agent_id}, socket) do
    case PrismaticAgents.start_agent(%{
           id: agent_id,
           type: "manual",
           capabilities: ["general"]
         }) do
      {:ok, _pid} ->
        socket =
          socket
          |> load_agents()
          |> put_flash(:info, "Agent #{agent_id} started")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to start agent: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("stop_agent", %{"agent_id" => agent_id}, socket) do
    case PrismaticAgents.stop_agent(agent_id) do
      :ok ->
        socket =
          socket
          |> load_agents()
          |> put_flash(:info, "Agent #{agent_id} stopped")

        {:noreply, socket}

      {:error, :not_found} ->
        {:noreply, put_flash(socket, :error, "Agent not found")}
    end
  end

  @impl true
  def handle_event("delete_agent", %{"agent_id" => agent_id}, socket) do
    case PrismaticAgents.stop_agent(agent_id) do
      :ok ->
        socket =
          socket
          |> load_agents()
          |> put_flash(:info, "Agent #{agent_id} deleted")

        {:noreply, socket}

      {:error, :not_found} ->
        {:noreply, put_flash(socket, :error, "Agent not found")}
    end
  end

  @impl true
  def handle_event("refresh_agents", _params, socket) do
    socket =
      socket
      |> load_agents()
      |> put_flash(:info, "Agents refreshed")

    {:noreply, socket}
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
    {:ok, agents} = PrismaticAgents.list_agents()
    stats = Registry.get_statistics()

    socket
    |> assign(:agents, agents)
    |> assign(:stats, stats)
    |> assign(:last_updated, DateTime.utc_now())
  end

  defp maybe_load_agent_for_edit(socket, nil), do: socket

  defp maybe_load_agent_for_edit(socket, agent_id) do
    case Registry.get_agent_metadata(agent_id) do
      {:ok, metadata} ->
        assign(socket, :agent_for_edit, metadata)

      {:error, :not_found} ->
        socket
        |> assign(:agent_for_edit, nil)
        |> put_flash(:error, "Agent not found")
    end
  end

  defp validate_and_create_agent(params) do
    with {:ok, spec} <- build_agent_spec(params),
         {:ok, pid} <- PrismaticAgents.start_agent(spec) do
      {:ok, pid}
    else
      {:error, reason} -> {:error, %{general: reason}}
    end
  end

  defp build_agent_spec(params) do
    id = String.trim(Map.get(params, "id", ""))
    type = String.trim(Map.get(params, "type", ""))
    capabilities_str = String.trim(Map.get(params, "capabilities", ""))

    capabilities =
      if capabilities_str == "" do
        []
      else
        String.split(capabilities_str, ",") |> Enum.map(&String.trim/1)
      end

    cond do
      id == "" ->
        {:error, "Agent ID is required"}

      type == "" ->
        {:error, "Agent type is required"}

      capabilities == [] ->
        {:error, "At least one capability is required"}

      true ->
        {:ok,
         %{
           id: id,
           type: type,
           capabilities: capabilities,
           config: %{},
           metadata: %{created_via: "web_ui", created_at: DateTime.utc_now()}
         }}
    end
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  defp status_color(:idle), do: "text-green-600 dark:text-green-400"
  defp status_color(:busy), do: "text-blue-600 dark:text-blue-400"
  defp status_color(:error), do: "text-red-600 dark:text-red-400"
  defp status_color(:stopped), do: "text-gray-600 dark:text-gray-400"
  defp status_color(_), do: "text-gray-600 dark:text-gray-400"

  defp status_badge_class(:idle),
    do:
      "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300 text-xs font-medium px-2.5 py-0.5 rounded"

  defp status_badge_class(:busy),
    do:
      "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300 text-xs font-medium px-2.5 py-0.5 rounded"

  defp status_badge_class(:error),
    do:
      "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300 text-xs font-medium px-2.5 py-0.5 rounded"

  defp status_badge_class(_),
    do:
      "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300 text-xs font-medium px-2.5 py-0.5 rounded"

  defp format_datetime(nil), do: "N/A"

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end
end
