defmodule PrismaticMcp.Cooperation.Session do
  @moduledoc """
  Cooperation session management.

  A cooperation session represents a coordinated task involving multiple Claude
  agent instances with defined roles (orchestrator, specialists, auditor).

  ## Session Lifecycle

  1. **Initialization**: Create session with participants and task
  2. **Active**: Agents exchange envelopes, coordinate work
  3. **Completed**: Task finished with result
  4. **Expired**: Session timeout reached
  5. **Failed**: Unrecoverable error occurred

  ## Session Roles

  - **Orchestrator**: Coordinates specialists, makes decisions, sends goals
  - **Specialists**: Execute specific tasks, respond with plans and results
  - **Auditor**: Validates checkpoints, ensures quality standards
  """

  @enforce_keys [:id, :orchestrator, :specialists, :task]
  defstruct [
    :id,
    :orchestrator,
    :specialists,
    :auditor,
    :task,
    :created_at,
    :completed_at,
    :expires_at,
    :result,
    status: :active,
    timeout: :timer.hours(1),
    retry_limit: 2,
    metadata: %{}
  ]

  @type status :: :active | :completed | :expired | :failed

  @type t :: %__MODULE__{
          id: String.t(),
          orchestrator: String.t(),
          specialists: [String.t()],
          auditor: String.t() | nil,
          task: String.t(),
          created_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          expires_at: DateTime.t(),
          result: map() | nil,
          status: status(),
          timeout: non_neg_integer(),
          retry_limit: non_neg_integer(),
          metadata: map()
        }

  @doc """
  Creates a new cooperation session.

  ## Parameters

  - `config` - Session configuration
    - `:orchestrator` - Orchestrator agent ID (required)
    - `:specialists` - List of specialist agent IDs (required)
    - `:auditor` - Auditor agent ID (optional)
    - `:task` - Task description (required)
    - `:timeout` - Session timeout in ms (default: 1 hour)
    - `:retry_limit` - Max retries per step (default: 2)

  ## Returns

  - `{:ok, session}` - Successfully created session
  - `{:error, reason}` - Failed validation
  """
  @spec create(map()) :: {:ok, t()} | {:error, term()}
  def create(config) do
    with :ok <- validate_config(config) do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      timeout = Map.get(config, :timeout, :timer.hours(1))

      session = %__MODULE__{
        id: generate_id(),
        orchestrator: config.orchestrator,
        specialists: config.specialists,
        auditor: Map.get(config, :auditor),
        task: config.task,
        created_at: now,
        expires_at: DateTime.add(now, timeout, :millisecond),
        timeout: timeout,
        retry_limit: Map.get(config, :retry_limit, 2),
        metadata: Map.get(config, :metadata, %{})
      }

      {:ok, session}
    end
  end

  @doc """
  Checks if session is active.
  """
  @spec active?(t()) :: boolean()
  def active?(session) do
    session.status == :active and
      DateTime.compare(DateTime.utc_now() |> DateTime.truncate(:second), session.expires_at) ==
        :lt
  end

  @doc """
  Marks session as completed.
  """
  @spec complete(t(), map()) :: t()
  def complete(session, result) do
    %{
      session
      | status: :completed,
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
        result: result
    }
  end

  @doc """
  Marks session as failed.
  """
  @spec fail(t(), term()) :: t()
  def fail(session, reason) do
    %{
      session
      | status: :failed,
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
        result: %{error: reason}
    }
  end

  @doc """
  Checks if agent is participant in session.
  """
  @spec participant?(t(), String.t()) :: boolean()
  def participant?(session, agent_id) do
    all_participants = [
      session.orchestrator,
      session.auditor | session.specialists
    ]

    agent_id in Enum.reject(all_participants, &is_nil/1)
  end

  @doc """
  Gets agent role in session.
  """
  @spec get_role(t(), String.t()) :: {:ok, atom()} | {:error, :not_participant}
  def get_role(session, agent_id) do
    cond do
      agent_id == session.orchestrator -> {:ok, :orchestrator}
      agent_id == session.auditor -> {:ok, :auditor}
      agent_id in session.specialists -> {:ok, :specialist}
      true -> {:error, :not_participant}
    end
  end

  ## Private Functions

  defp validate_config(config) do
    required_keys = [:orchestrator, :specialists, :task]
    missing_keys = required_keys -- Map.keys(config)

    cond do
      not Enum.empty?(missing_keys) ->
        {:error, {:missing_required_keys, missing_keys}}

      not is_list(config.specialists) ->
        {:error, :specialists_must_be_list}

      Enum.empty?(config.specialists) ->
        {:error, :specialists_cannot_be_empty}

      config.orchestrator in config.specialists ->
        {:error, :orchestrator_cannot_be_specialist}

      Map.has_key?(config, :auditor) and config.auditor == config.orchestrator ->
        {:error, :auditor_cannot_be_orchestrator}

      Map.has_key?(config, :auditor) and config.auditor in config.specialists ->
        {:error, :auditor_cannot_be_specialist}

      true ->
        :ok
    end
  end

  defp generate_id do
    "coop_" <> (:crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false))
  end
end
