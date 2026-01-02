defmodule PrismaticCompliance.IncidentContext do
  @moduledoc """
  Incident lifecycle management GenServer for compliance monitoring.

  Manages incident creation, state transitions, and resolution tracking.
  Integrates with MonitoringOrchestrator for automatic incident creation.
  """

  use GenServer
  require Logger

  alias PrismaticCompliance.SharedTypes.{Incident, IncidentState, IncidentAction}

  @type incident_id :: String.t()
  @type server :: pid() | atom()

  # Client API

  @doc """
  Starts the IncidentContext GenServer.

  ## Options
    * `:name` - The name to register the server under
    * `:max_incidents` - Maximum number of incidents to keep in memory (default: 1000)
    * `:auto_cleanup_hours` - Hours after which resolved incidents are archived (default: 24)
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

iex> PrismaticCompliance.IncidentContext.start_link(arg_1)
    result

iex> PrismaticCompliance.IncidentContext.start_link(arg_2)
    result

iex> PrismaticCompliance.IncidentContext.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc "Creates a new incident with the given attributes."
  @spec create_incident(server, map()) :: {:ok, Incident.t()} | {:error, term()}
  @doc """
  Creates incident given server and given attrs.

iex> PrismaticCompliance.IncidentContext.create_incident(arg_1, %{})
    {:ok, struct}

iex> PrismaticCompliance.IncidentContext.create_incident(arg_2, %{})
    {:ok, struct}

iex> PrismaticCompliance.IncidentContext.create_incident(arg_3, %{})
    {:ok, struct}
  """
  def create_incident(server, attrs) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:create_incident, attrs}, 10_000)
  end

  @doc "Retrieves an incident by ID."
  @spec get_incident(server, incident_id) :: {:ok, Incident.t()} | {:error, :not_found}
  @doc """
  Gets incident given server and given incident id.

iex> PrismaticCompliance.IncidentContext.get_incident(arg_1, "id_1")
    {:ok, result}

iex> PrismaticCompliance.IncidentContext.get_incident(arg_2, "id_2")
    {:ok, result}

iex> PrismaticCompliance.IncidentContext.get_incident(arg_3, "id_3")
    {:ok, result}
  """
  def get_incident(server, incident_id) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:get_incident, incident_id}, 5_000)
  end

  @doc "Updates an incident's state and adds an action to the timeline."
  @spec update_incident(server, incident_id, IncidentState.t(), map()) :: {:ok, Incident.t()} | {:error, term()}
  @doc """
  Updates incident given server and given incident id and given new state and given action attrs.

iex> PrismaticCompliance.IncidentContext.update_incident(arg_1, "id_1", %{}, %{})
    {:ok, updated}

iex> PrismaticCompliance.IncidentContext.update_incident(arg_2, "id_2", %{}, %{})
    {:ok, updated}

iex> PrismaticCompliance.IncidentContext.update_incident(arg_3, "id_3", %{}, %{})
    {:ok, updated}
  """
  def update_incident(server, incident_id, new_state, action_attrs) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:update_incident, incident_id, new_state, action_attrs}, 10_000)
  end

  @doc "Lists incidents with optional filtering."
  @spec list_incidents(server, keyword()) :: {:ok, [Incident.t()]} | {:error, term()}
  @doc """
  Lists incidents given server.

iex> PrismaticCompliance.IncidentContext.list_incidents(arg_1, arg_1)
    [...]

iex> PrismaticCompliance.IncidentContext.list_incidents(arg_2, arg_2)
    [...]

iex> PrismaticCompliance.IncidentContext.list_incidents(arg_3, arg_3)
    [...]
  """
  def list_incidents(server, opts \\ []) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:list_incidents, opts}, 10_000)
  end

  @doc "Assigns an incident to a user."
  @spec assign_incident(server, incident_id, String.t()) :: {:ok, Incident.t()} | {:error, term()}
  @doc """
  Executes assign incident.

iex> PrismaticCompliance.IncidentContext.assign_incident(arg_1, "id_1", arg_1)
    result

iex> PrismaticCompliance.IncidentContext.assign_incident(arg_2, "id_2", arg_2)
    result

iex> PrismaticCompliance.IncidentContext.assign_incident(arg_3, "id_3", arg_3)
    result
  """
  def assign_incident(server, incident_id, assignee) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:assign_incident, incident_id, assignee}, 5_000)
  end

  @doc "Adds a note to an incident."
  @spec add_note(server, incident_id, String.t()) :: {:ok, Incident.t()} | {:error, term()}
  @doc """
  Adds note given server and given incident id and given note.

iex> PrismaticCompliance.IncidentContext.add_note(arg_1, "id_1", arg_1)
    result

iex> PrismaticCompliance.IncidentContext.add_note(arg_2, "id_2", arg_2)
    result

iex> PrismaticCompliance.IncidentContext.add_note(arg_3, "id_3", arg_3)
    result
  """
  def add_note(server, incident_id, note) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:add_note, incident_id, note}, 5_000)
  end

  @doc "Archives old resolved incidents."
  @spec cleanup_incidents(server) :: {:ok, {integer(), integer()}} | {:error, term()}
  @doc """
  Executes cleanup incidents.

iex> PrismaticCompliance.IncidentContext.cleanup_incidents(arg_1)
    result

iex> PrismaticCompliance.IncidentContext.cleanup_incidents(arg_2)
    result

iex> PrismaticCompliance.IncidentContext.cleanup_incidents(arg_3)
    result
  """
  def cleanup_incidents(server) when is_pid(server) or is_atom(server) do
    GenServer.call(server, :cleanup_incidents, 10_000)
  end

  # GenServer callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

iex> PrismaticCompliance.IncidentContext.init([])
    result

iex> PrismaticCompliance.IncidentContext.init([])
    result

iex> PrismaticCompliance.IncidentContext.init([])
    result
  """
  def init(opts) do
    state = %{
      incidents: %{},
      incident_counter: 0,
      max_incidents: Keyword.get(opts, :max_incidents, 1000),
      auto_cleanup_hours: Keyword.get(opts, :auto_cleanup_hours, 24)
    }

    # Schedule periodic cleanup
    schedule_cleanup()

    Logger.info("IncidentContext started with max_incidents: #{state.max_incidents}")
    {:ok, state}
  end

  @impl true
  def handle_call({:create_incident, attrs}, _from, state) do
    try do
      incident_id = generate_incident_id(state.incident_counter)

      incident = %Incident{
        id: incident_id,
        title: Map.get(attrs, :title, "Untitled Incident"),
        description: Map.get(attrs, :description, ""),
        severity: Map.get(attrs, :severity, :medium),
        source: Map.get(attrs, :source, "manual"),
        source_data: Map.get(attrs, :source_data, %{}),
        state: :open,
        assignee: Map.get(attrs, :assignee),
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now(),
        resolved_at: nil,
        actions: []
      }

      # Add creation action
      creation_action = %IncidentAction{
        id: "action-#{System.unique_integer([:positive])}",
        action_type: :created,
        description: "Incident created",
        performed_by: Map.get(attrs, :created_by, "system"),
        performed_at: incident.created_at,
        metadata: %{initial_attrs: attrs}
      }

      incident = %{incident | actions: [creation_action]}

      new_incidents = Map.put(state.incidents, incident_id, incident)
      new_state = %{state |
        incidents: new_incidents,
        incident_counter: state.incident_counter + 1
      }

      Logger.info("Created incident #{incident_id}: #{incident.title}")
      {:reply, {:ok, incident}, new_state}
    rescue
      error ->
        Logger.error("Failed to create incident: #{Exception.message(error)}")
        {:reply, {:error, :creation_failed}, state}
    end
  end

  @impl true
  def handle_call({:get_incident, incident_id}, _from, state) do
    case Map.get(state.incidents, incident_id) do
      nil ->
        {:reply, {:error, :not_found}, state}
      incident ->
        {:reply, {:ok, incident}, state}
    end
  end

  @impl true
  def handle_call({:update_incident, incident_id, new_state, action_attrs}, _from, state) do
    case Map.get(state.incidents, incident_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      incident ->
        try do
          # Create action for the state change
          action = %IncidentAction{
            id: "action-#{System.unique_integer([:positive])}",
            action_type: Map.get(action_attrs, :action_type, :state_changed),
            description: Map.get(action_attrs, :description, "State changed to #{new_state}"),
            performed_by: Map.get(action_attrs, :performed_by, "system"),
            performed_at: DateTime.utc_now(),
            metadata: Map.get(action_attrs, :metadata, %{previous_state: incident.state, new_state: new_state})
          }

          # Update incident
          resolved_at = if new_state == :resolved and incident.state != :resolved do
            DateTime.utc_now()
          else
            incident.resolved_at
          end

          updated_incident = %{incident |
            state: new_state,
            updated_at: DateTime.utc_now(),
            resolved_at: resolved_at,
            actions: [action | incident.actions]
          }

          new_incidents = Map.put(state.incidents, incident_id, updated_incident)
          new_server_state = %{state | incidents: new_incidents}

          Logger.info("Updated incident #{incident_id}: #{incident.state} -> #{new_state}")
          {:reply, {:ok, updated_incident}, new_server_state}
        rescue
          error ->
            Logger.error("Failed to update incident #{incident_id}: #{Exception.message(error)}")
            {:reply, {:error, :update_failed}, state}
        end
    end
  end

  @impl true
  def handle_call({:list_incidents, opts}, _from, state) do
    try do
      incidents = state.incidents
                  |> Map.values()
                  |> apply_filters(opts)
                  |> sort_incidents(opts)
                  |> limit_incidents(opts)

      {:reply, {:ok, incidents}, state}
    rescue
      error ->
        Logger.error("Failed to list incidents: #{Exception.message(error)}")
        {:reply, {:error, :list_failed}, state}
    end
  end

  @impl true
  def handle_call({:assign_incident, incident_id, assignee}, _from, state) do
    case Map.get(state.incidents, incident_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      incident ->
        action = %IncidentAction{
          id: "action-#{System.unique_integer([:positive])}",
          action_type: :assigned,
          description: "Incident assigned to #{assignee}",
          performed_by: "system",
          performed_at: DateTime.utc_now(),
          metadata: %{previous_assignee: incident.assignee, new_assignee: assignee}
        }

        updated_incident = %{incident |
          assignee: assignee,
          updated_at: DateTime.utc_now(),
          actions: [action | incident.actions]
        }

        new_incidents = Map.put(state.incidents, incident_id, updated_incident)
        new_state = %{state | incidents: new_incidents}

        {:reply, {:ok, updated_incident}, new_state}
    end
  end

  @impl true
  def handle_call({:add_note, incident_id, note}, _from, state) do
    case Map.get(state.incidents, incident_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      incident ->
        action = %IncidentAction{
          id: "action-#{System.unique_integer([:positive])}",
          action_type: :note_added,
          description: note,
          performed_by: "system",
          performed_at: DateTime.utc_now(),
          metadata: %{}
        }

        updated_incident = %{incident |
          updated_at: DateTime.utc_now(),
          actions: [action | incident.actions]
        }

        new_incidents = Map.put(state.incidents, incident_id, updated_incident)
        new_state = %{state | incidents: new_incidents}

        {:reply, {:ok, updated_incident}, new_state}
    end
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

iex> PrismaticCompliance.IncidentContext.handle_call(arg_1, arg_1, %{})
    result

iex> PrismaticCompliance.IncidentContext.handle_call(arg_2, arg_2, %{})
    result

iex> PrismaticCompliance.IncidentContext.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:cleanup_incidents, _from, state) do
    try do
      cutoff_time = DateTime.add(DateTime.utc_now(), -state.auto_cleanup_hours, :hour)

      {kept_incidents, archived_count} =
        Enum.reduce(state.incidents, {%{}, 0}, fn {id, incident}, {kept, archived} ->
          if incident.state == :resolved and
             incident.resolved_at &&
             DateTime.compare(incident.resolved_at, cutoff_time) == :lt do
            # Archive this incident (remove from memory)
            {kept, archived + 1}
          else
            # Keep this incident
            {Map.put(kept, id, incident), archived}
          end
        end)

      new_state = %{state | incidents: kept_incidents}
      total_remaining = map_size(kept_incidents)

      Logger.info("Cleaned up #{archived_count} resolved incidents, #{total_remaining} remaining")
      {:reply, {:ok, {archived_count, total_remaining}}, new_state}
    rescue
      error ->
        Logger.error("Failed to cleanup incidents: #{Exception.message(error)}")
        {:reply, {:error, :cleanup_failed}, state}
    end
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

iex> PrismaticCompliance.IncidentContext.handle_info(:value, %{})
    result

iex> PrismaticCompliance.IncidentContext.handle_info(:value, %{})
    result

iex> PrismaticCompliance.IncidentContext.handle_info(:value, %{})
    result
  """
  def handle_info(:periodic_cleanup, state) do
    # Perform cleanup without blocking caller
    caller_pid = self()
    spawn_link(fn ->
      try do
        GenServer.call(caller_pid, :cleanup_incidents, 10_000)
      rescue
        error ->
          Logger.warning("Periodic cleanup failed: #{Exception.message(error)}")
      end
    end)

    # Schedule next cleanup
    schedule_cleanup()

    {:noreply, state}
  end

  # Private functions

  defp generate_incident_id(counter) do
    date_prefix = DateTime.utc_now() |> DateTime.to_date() |> Date.to_string() |> String.replace("-", "")
    "INC-#{date_prefix}-#{String.pad_leading(to_string(counter), 4, "0")}"
  end

  defp apply_filters(incidents, opts) do
    incidents
    |> filter_by_state(Keyword.get(opts, :state))
    |> filter_by_severity(Keyword.get(opts, :severity))
    |> filter_by_assignee(Keyword.get(opts, :assignee))
    |> filter_by_source(Keyword.get(opts, :source))
    |> filter_by_date_range(Keyword.get(opts, :created_after), Keyword.get(opts, :created_before))
  end

  defp filter_by_state(incidents, nil), do: incidents
  defp filter_by_state(incidents, state), do: Enum.filter(incidents, &(&1.state == state))

  defp filter_by_severity(incidents, nil), do: incidents
  defp filter_by_severity(incidents, severity), do: Enum.filter(incidents, &(&1.severity == severity))

  defp filter_by_assignee(incidents, nil), do: incidents
  defp filter_by_assignee(incidents, assignee), do: Enum.filter(incidents, &(&1.assignee == assignee))

  defp filter_by_source(incidents, nil), do: incidents
  defp filter_by_source(incidents, source), do: Enum.filter(incidents, &(&1.source == source))

  defp filter_by_date_range(incidents, nil, nil), do: incidents
  defp filter_by_date_range(incidents, created_after, created_before) do
    Enum.filter(incidents, fn incident ->
      after_check = if created_after, do: DateTime.compare(incident.created_at, created_after) != :lt, else: true
      before_check = if created_before, do: DateTime.compare(incident.created_at, created_before) != :gt, else: true
      after_check and before_check
    end)
  end

  defp sort_incidents(incidents, opts) do
    sort_by = Keyword.get(opts, :sort_by, :created_at)
    sort_order = Keyword.get(opts, :sort_order, :desc)

    case sort_by do
      :created_at ->
        Enum.sort(incidents, fn a, b ->
          compare_result = DateTime.compare(a.created_at, b.created_at)
          if sort_order == :desc, do: compare_result == :gt, else: compare_result == :lt
        end)

      :updated_at ->
        Enum.sort(incidents, fn a, b ->
          compare_result = DateTime.compare(a.updated_at, b.updated_at)
          if sort_order == :desc, do: compare_result == :gt, else: compare_result == :lt
        end)

      :severity ->
        severity_order = [:critical, :high, :medium, :low, :info]
        Enum.sort(incidents, fn a, b ->
          a_index = Enum.find_index(severity_order, &(&1 == a.severity)) || 999
          b_index = Enum.find_index(severity_order, &(&1 == b.severity)) || 999
          if sort_order == :desc, do: a_index < b_index, else: a_index > b_index
        end)

      _ ->
        incidents
    end
  end

  defp limit_incidents(incidents, opts) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    incidents
    |> Enum.drop(offset)
    |> Enum.take(limit)
  end

  defp schedule_cleanup do
    # Clean up every hour
    Process.send_after(self(), :periodic_cleanup, :timer.hours(1))
  end
end
