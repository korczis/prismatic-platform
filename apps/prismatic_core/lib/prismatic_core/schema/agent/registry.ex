defmodule PrismaticCore.Schema.Agent.Registry do
  @moduledoc """
  Core schema for Agent Registry shared across the Prismatic Platform.

  This schema defines the structure for agent registry entries, which track
  available agents, their capabilities, status, and coordination metadata
  across the distributed agent system.

  ## Fields

  - `id` - Unique identifier (UUID)
  - `name` - Agent name
  - `type` - Agent type/role
  - `capabilities` - List of agent capabilities
  - `status` - Current agent status
  - `node` - Node where agent is running
  - `pid` - Process ID (if local)
  - `metadata` - Additional agent metadata

  ## Agent Status

  - `:active` - Agent is running and available
  - `:busy` - Agent is currently executing a task
  - `:idle` - Agent is available but not active
  - `:error` - Agent encountered an error
  - `:stopped` - Agent is stopped

  ## Usage

      agent = %PrismaticCore.Schema.Agent.Registry{
        name: "osint-analyst-001",
        type: :osint_specialist,
        capabilities: ["web_scraping", "data_analysis", "report_generation"],
        status: :active,
        node: Node.self(),
        metadata: %{
          specialty: "financial_intelligence",
          max_concurrent_tasks: 3
        }
      }

  """

  use Ecto.Schema
  import Ecto.Changeset

  @type agent_status :: :active | :busy | :idle | :error | :stopped
  @type capability :: String.t()

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          type: String.t(),
          capabilities: [capability()],
          status: agent_status(),
          node: String.t(),
          pid: String.t() | nil,
          last_heartbeat: NaiveDateTime.t() | nil,
          metadata: map(),
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__]}
  @primary_key {:id, :binary_id, autogenerate: true}

  schema "agent_registry" do
    field(:name, :string)
    field(:type, :string)
    field(:capabilities, {:array, :string}, default: [])
    field(:status, Ecto.Enum, values: [:active, :busy, :idle, :error, :stopped], default: :idle)
    field(:node, :string)
    field(:pid, :string)
    field(:last_heartbeat, :utc_datetime_usec)
    field(:metadata, :map, default: %{})

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for an agent registry entry.

  ## Parameters

    - `agent` - Agent struct (can be empty for creation)
    - `attrs` - Attributes to change

  ## Returns

    - Ecto changeset

  ## Examples

      changeset = PrismaticCore.Schema.Agent.Registry.changeset(%PrismaticCore.Schema.Agent.Registry{}, %{
        name: "data-analyst-001",
        type: "data_analyst",
        capabilities: ["sql_analysis", "visualization"],
        status: :active
      })

  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticCore.Schema.Agent.Registry.changeset(arg_1, %{})
    result

    iex> PrismaticCore.Schema.Agent.Registry.changeset(arg_2, %{})
    result

    iex> PrismaticCore.Schema.Agent.Registry.changeset(arg_3, %{})
    result
  """
  def changeset(agent, attrs) do
    agent
    |> cast(attrs, [
      :name,
      :type,
      :capabilities,
      :status,
      :node,
      :pid,
      :last_heartbeat,
      :metadata
    ])
    |> validate_required([:name, :type])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:type, min: 1, max: 100)
    |> validate_capabilities()
    |> validate_node_format()
    |> validate_metadata()
    |> unique_constraint([:name, :node])
    |> trim_fields()
  end

  @doc """
  Creates a changeset for updating agent status.

  ## Parameters

    - `agent` - Existing agent struct
    - `status` - New status
    - `heartbeat` - Heartbeat timestamp (defaults to now)

  ## Returns

    - Ecto changeset

  """
  @spec status_changeset(t(), agent_status(), NaiveDateTime.t() | nil) :: Ecto.Changeset.t()
  @doc """
  Executes status changeset.

    iex> PrismaticCore.Schema.Agent.Registry.status_changeset(arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.Agent.Registry.status_changeset(arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.Agent.Registry.status_changeset(arg_3, arg_3, arg_3)
    result
  """
  def status_changeset(agent, status, heartbeat \\ nil) do
    heartbeat = heartbeat || DateTime.utc_now() |> DateTime.truncate(:second)

    agent
    |> cast(%{status: status, last_heartbeat: heartbeat}, [:status, :last_heartbeat])
    |> validate_required([:status, :last_heartbeat])
  end

  @doc """
  Creates a changeset for agent heartbeat updates.

  ## Parameters

    - `agent` - Existing agent struct
    - `timestamp` - Heartbeat timestamp (defaults to now)

  ## Returns

    - Ecto changeset

  """
  @spec heartbeat_changeset(t(), NaiveDateTime.t() | nil) :: Ecto.Changeset.t()
  @doc """
  Executes heartbeat changeset.

    iex> PrismaticCore.Schema.Agent.Registry.heartbeat_changeset(arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.Agent.Registry.heartbeat_changeset(arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.Agent.Registry.heartbeat_changeset(arg_3, arg_3)
    result
  """
  def heartbeat_changeset(agent, timestamp \\ nil) do
    timestamp = timestamp || DateTime.utc_now() |> DateTime.truncate(:second)

    agent
    |> cast(%{last_heartbeat: timestamp}, [:last_heartbeat])
    |> validate_required([:last_heartbeat])
  end

  @doc """
  Registers a new agent.

  ## Parameters

    - `name` - Agent name
    - `type` - Agent type
    - `pid` - Process ID
    - `opts` - Options (capabilities, metadata, etc.)

  ## Returns

    - Agent registration changeset

  """
  @spec register(String.t(), String.t(), pid(), keyword()) :: Ecto.Changeset.t()
  @doc """
  Executes register.

    iex> PrismaticCore.Schema.Agent.Registry.register("name_1", arg_1, "id_1", arg_1)
    result

    iex> PrismaticCore.Schema.Agent.Registry.register("name_2", arg_2, "id_2", arg_2)
    result

    iex> PrismaticCore.Schema.Agent.Registry.register("name_3", arg_3, "id_3", arg_3)
    result
  """
  def register(name, type, pid, opts \\ []) when is_pid(pid) do
    attrs = %{
      name: name,
      type: type,
      pid: inspect(pid),
      node: to_string(Node.self()),
      status: :active,
      capabilities: Keyword.get(opts, :capabilities, []),
      metadata: Keyword.get(opts, :metadata, %{}),
      last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    changeset(%__MODULE__{}, attrs)
  end

  @doc """
  Creates a deterministic UUID for an agent based on name and node.

  ## Parameters

    - `name` - Agent name
    - `node` - Node name

  ## Returns

    - UUID string

  """
  @spec deterministic_id(String.t(), String.t()) :: String.t()
  @doc """
  Executes deterministic id.

    iex> PrismaticCore.Schema.Agent.Registry.deterministic_id("name_1", arg_1)
    result

    iex> PrismaticCore.Schema.Agent.Registry.deterministic_id("name_2", arg_2)
    result

    iex> PrismaticCore.Schema.Agent.Registry.deterministic_id("name_3", arg_3)
    result
  """
  def deterministic_id(name, node) do
    PrismaticCore.Utils.UUID.from_agent(name, node)
  end

  @doc """
  Checks if an agent is considered alive based on heartbeat.

  ## Parameters

    - `agent` - Agent struct
    - `timeout_seconds` - Timeout in seconds (default: 60)

  ## Returns

    - Boolean indicating if agent is alive

  """
  @spec alive?(t(), integer()) :: boolean()
  def alive?(agent, timeout_seconds \\ 60)

  def alive?(%__MODULE__{last_heartbeat: nil}, _timeout), do: false

  def alive?(%__MODULE__{last_heartbeat: heartbeat}, timeout_seconds) do
    cutoff = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-timeout_seconds, :second)
    DateTime.compare(heartbeat, cutoff) == :gt
  end

  @doc """
  Gets all available agent statuses.

  ## Returns

    - List of status atoms

  """
  @spec statuses() :: [agent_status()]
  def statuses do
    [:active, :busy, :idle, :error, :stopped]
  end

  @doc """
  Filters agents by capability.

  ## Parameters

    - `agents` - List of agent structs
    - `capability` - Required capability

  ## Returns

    - List of agents with the capability

  """
  @spec with_capability([t()], capability()) :: [t()]
  @doc """
  Returns with capability given agents and given capability.

    iex> PrismaticCore.Schema.Agent.Registry.with_capability(arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.Agent.Registry.with_capability(arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.Agent.Registry.with_capability(arg_3, arg_3)
    result
  """
  def with_capability(agents, capability) when is_list(agents) and is_binary(capability) do
    Enum.filter(agents, fn agent ->
      capability in agent.capabilities
    end)
  end

  @doc """
  Filters agents by status.

  ## Parameters

    - `agents` - List of agent structs
    - `status` - Required status

  ## Returns

    - List of agents with the status

  """
  @spec with_status([t()], agent_status()) :: [t()]
  @doc """
  Returns with status given agents and given status.

    iex> PrismaticCore.Schema.Agent.Registry.with_status(arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.Agent.Registry.with_status(arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.Agent.Registry.with_status(arg_3, arg_3)
    result
  """
  def with_status(agents, status) when is_list(agents) do
    Enum.filter(agents, fn agent ->
      agent.status == status
    end)
  end

  @doc """
  Filters agents by type.

  ## Parameters

    - `agents` - List of agent structs
    - `type` - Required type

  ## Returns

    - List of agents of the type

  """
  @spec with_type([t()], String.t()) :: [t()]
  @doc """
  Returns with type given agents and given type.

    iex> PrismaticCore.Schema.Agent.Registry.with_type(arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.Agent.Registry.with_type(arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.Agent.Registry.with_type(arg_3, arg_3)
    result
  """
  def with_type(agents, type) when is_list(agents) and is_binary(type) do
    Enum.filter(agents, fn agent ->
      agent.type == type
    end)
  end

  @doc """
  Counts agents by status.

  ## Parameters

    - `agents` - List of agent structs

  ## Returns

    - Map of status -> count

  """
  @spec count_by_status([t()]) :: %{agent_status() => integer()}
  @doc """
  Counts by status given agents.

    iex> PrismaticCore.Schema.Agent.Registry.count_by_status(arg_1)
    1

    iex> PrismaticCore.Schema.Agent.Registry.count_by_status(arg_2)
    2

    iex> PrismaticCore.Schema.Agent.Registry.count_by_status(arg_3)
    3
  """
  def count_by_status(agents) when is_list(agents) do
    agents
    |> Enum.group_by(& &1.status)
    |> Enum.map(fn {status, agent_list} -> {status, length(agent_list)} end)
    |> Map.new()
  end

  # Private helper functions

  defp trim_fields(changeset) do
    changeset
    |> trim_field(:name)
    |> trim_field(:type)
    |> trim_field(:node)
  end

  defp trim_field(changeset, field) do
    case get_change(changeset, field) do
      nil -> changeset
      value when is_binary(value) -> put_change(changeset, field, String.trim(value))
      _ -> changeset
    end
  end

  defp validate_capabilities(changeset) do
    validate_change(changeset, :capabilities, fn :capabilities, capabilities ->
      case capabilities do
        [] -> []  # Empty list is allowed
        list when is_list(list) ->
          if Enum.all?(list, &is_binary/1) do
            []
          else
            [capabilities: "all capabilities must be strings"]
          end
        _ -> [capabilities: "must be a list of strings"]
      end
    end)
  end

  defp validate_node_format(changeset) do
    validate_change(changeset, :node, fn :node, node ->
      if is_binary(node) and String.contains?(node, "@") do
        []
      else
        [node: "must be a valid node name (name@host format)"]
      end
    end)
  end

  defp validate_metadata(changeset) do
    validate_change(changeset, :metadata, fn :metadata, metadata ->
      case metadata do
        %{} = _map -> []
        _ -> [metadata: "must be a map"]
      end
    end)
  end
end
