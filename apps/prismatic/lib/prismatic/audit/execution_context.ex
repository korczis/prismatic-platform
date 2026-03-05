defmodule Prismatic.Audit.ExecutionContext do
  @moduledoc """
  Execution context for command audit trail.

  Contains all necessary information to track a command execution
  across the entire platform lifecycle.
  """

  @type initiator :: :mix_task | :rest_api | :aiad | :liveview | :mcp | :internal

  @type t :: %__MODULE__{
          execution_id: String.t(),
          session_id: String.t() | nil,
          user_id: String.t() | nil,
          initiator: initiator(),
          command: String.t(),
          params: map(),
          parent_execution_id: String.t() | nil,
          timestamp: DateTime.t(),
          metadata: map()
        }

  @enforce_keys [:execution_id, :initiator, :command]

  defstruct [
    :execution_id,
    :session_id,
    :user_id,
    :initiator,
    :command,
    :params,
    :parent_execution_id,
    :timestamp,
    :metadata
  ]

  @doc """
  Create a new execution context.

  ## Parameters
  - initiator: Where the command originated from
  - command: The command being executed
  - opts: Additional context options

  ## Examples
      # From Mix task
      ExecutionContext.new(:mix_task, "mix quality.gates")

      # From REST API
      ExecutionContext.new(:rest_api, "/api/v1/agents/search", %{
        user_id: "user_123",
        session_id: "session_456",
        params: %{query: "security"}
      })

      # From AIAD command
      ExecutionContext.new(:aiad, "/orchestrate", %{
        user_id: "user_789",
        session_id: "session_abc",
        params: %{action: "proceed"}
      })
  """
  @spec new(initiator(), String.t(), map()) :: t()
  def new(initiator, command, opts \\ %{}) do
    %__MODULE__{
      execution_id: Ecto.UUID.generate(),
      session_id: Map.get(opts, :session_id),
      user_id: Map.get(opts, :user_id),
      initiator: initiator,
      command: command,
      params: Map.get(opts, :params, %{}),
      parent_execution_id: Map.get(opts, :parent_execution_id),
      timestamp: DateTime.utc_now(),
      metadata: Map.get(opts, :metadata, %{})
    }
  end

  @doc """
  Create a child execution context for nested operations.

  ## Parameters
  - parent_context: The parent ExecutionContext
  - command: The child command being executed
  - opts: Additional options for child context

  ## Example
      parent = ExecutionContext.new(:aiad, "/orchestrate")
      child = ExecutionContext.child(parent, "/quality-gates", %{
        params: %{check: "all"}
      })
  """
  @spec child(t(), String.t(), map()) :: t()
  def child(parent_context, command, opts \\ %{}) do
    opts =
      opts
      |> Map.put(:session_id, parent_context.session_id)
      |> Map.put(:user_id, parent_context.user_id)
      |> Map.put(:parent_execution_id, parent_context.execution_id)

    new(parent_context.initiator, command, opts)
  end

  @doc """
  Add metadata to an execution context.

  ## Parameters
  - context: ExecutionContext struct
  - metadata: Map of additional metadata to merge

  ## Example
      context = ExecutionContext.new(:mix_task, "mix test")
      context = ExecutionContext.add_metadata(context, %{
        test_suite: "unit",
        coverage_enabled: true
      })
  """
  @spec add_metadata(t(), map()) :: t()
  def add_metadata(context, metadata) when is_map(metadata) do
    %{context | metadata: Map.merge(context.metadata, metadata)}
  end

  @doc """
  Get the full execution chain including parent executions.

  ## Parameters
  - context: ExecutionContext struct

  ## Returns
  List of execution_ids from root to current context
  """
  @spec execution_chain(t()) :: [String.t()]
  def execution_chain(context) do
    case context.parent_execution_id do
      nil -> [context.execution_id]
      parent_id -> [parent_id, context.execution_id]
    end
  end

  @doc """
  Convert execution context to audit metadata map.

  Used when integrating with existing audit systems.
  """
  @spec to_audit_metadata(t()) :: map()
  def to_audit_metadata(context) do
    %{
      execution_id: context.execution_id,
      session_id: context.session_id,
      user_id: context.user_id,
      initiator: context.initiator,
      command: context.command,
      params: context.params,
      parent_execution_id: context.parent_execution_id,
      timestamp: context.timestamp,
      execution_chain: execution_chain(context),
      metadata: context.metadata
    }
  end

  @doc """
  Validate that an execution context has required fields for audit compliance.

  ## Returns
  :ok if valid, {:error, reason} if invalid
  """
  @spec validate_for_audit(t()) :: :ok | {:error, String.t()}
  def validate_for_audit(context) do
    cond do
      is_nil(context.execution_id) or context.execution_id == "" ->
        {:error, "execution_id is required"}

      is_nil(context.command) or context.command == "" ->
        {:error, "command is required"}

      context.initiator not in [:mix_task, :rest_api, :aiad, :liveview, :mcp, :internal] ->
        {:error, "invalid initiator"}

      is_nil(context.timestamp) ->
        {:error, "timestamp is required"}

      true ->
        :ok
    end
  end

  @doc """
  Create execution context from legacy audit systems for migration.

  ## Parameters
  - system: :command_broker | :aiad_interceptor | :safety_audit | etc.
  - legacy_data: Map with legacy audit data

  ## Example
      # From CommandBroker
      context = ExecutionContext.from_legacy(:command_broker, %{
        id: "cmd_abc123",
        name: "/deploy",
        params: %{environment: "staging"}
      })
  """
  @spec from_legacy(atom(), map()) :: t()
  def from_legacy(system, legacy_data) do
    case system do
      :command_broker ->
        %__MODULE__{
          execution_id: Map.get(legacy_data, :id) || Ecto.UUID.generate(),
          session_id: nil,
          user_id: nil,
          initiator: :internal,
          command: Map.get(legacy_data, :name, "unknown"),
          params: Map.get(legacy_data, :params, %{}),
          parent_execution_id: nil,
          timestamp: Map.get(legacy_data, :created_at) || DateTime.utc_now(),
          metadata: %{legacy_system: system, original_data: legacy_data}
        }

      :aiad_interceptor ->
        %__MODULE__{
          execution_id: Map.get(legacy_data, :command_id) || Ecto.UUID.generate(),
          session_id: Map.get(legacy_data, :session_id),
          user_id: Map.get(legacy_data, :user_id),
          initiator: :aiad,
          command: Map.get(legacy_data, :command_name, "unknown"),
          params: Map.get(legacy_data, :args, %{}),
          parent_execution_id: nil,
          timestamp: Map.get(legacy_data, :timestamp) || DateTime.utc_now(),
          metadata: %{
            legacy_system: system,
            gitlab_issue_id: Map.get(legacy_data, :gitlab_issue_id),
            original_data: legacy_data
          }
        }

      :safety_audit ->
        # Handle the interpolation safely by checking if id exists first
        safety_id =
          case Map.get(legacy_data, :id) do
            nil -> Ecto.UUID.generate()
            id -> "safety_#{id}"
          end

        %__MODULE__{
          execution_id: safety_id,
          session_id: nil,
          user_id: nil,
          initiator: :internal,
          command: "safety_incident",
          params: %{
            severity: Map.get(legacy_data, :severity),
            category: Map.get(legacy_data, :category),
            message: Map.get(legacy_data, :message)
          },
          parent_execution_id: nil,
          timestamp: Map.get(legacy_data, :timestamp) || DateTime.utc_now(),
          metadata: %{
            legacy_system: system,
            original_severity: Map.get(legacy_data, :severity),
            original_category: Map.get(legacy_data, :category),
            original_data: legacy_data
          }
        }

      _ ->
        # Generic legacy conversion
        %__MODULE__{
          execution_id: Map.get(legacy_data, :id) || Ecto.UUID.generate(),
          session_id: Map.get(legacy_data, :session_id),
          user_id: Map.get(legacy_data, :user_id),
          initiator: :internal,
          command: Map.get(legacy_data, :command) || Map.get(legacy_data, :action) || "unknown",
          params: Map.get(legacy_data, :params) || Map.get(legacy_data, :data, %{}),
          parent_execution_id: nil,
          timestamp:
            Map.get(legacy_data, :timestamp) || Map.get(legacy_data, :created_at) ||
              DateTime.utc_now(),
          metadata: %{legacy_system: system, original_data: legacy_data}
        }
    end
  end

  @doc """
  Generate correlation ID for cross-system tracking.

  Returns a short, human-readable ID for logs and debugging.
  """
  @spec correlation_id(t()) :: String.t()
  def correlation_id(context) do
    # Take first 8 characters of execution_id for readability
    execution_short = String.slice(context.execution_id, 0, 8)
    "#{context.initiator}_#{execution_short}"
  end

  defimpl String.Chars do
    def to_string(context) do
      "ExecutionContext[#{context.execution_id}] #{context.initiator}:#{context.command}"
    end
  end

  defimpl Inspect do
    def inspect(context, _opts) do
      """
      ExecutionContext{
        execution_id: #{context.execution_id},
        initiator: #{context.initiator},
        command: #{context.command},
        session_id: #{context.session_id},
        user_id: #{context.user_id},
        timestamp: #{context.timestamp}
      }
      """
    end
  end
end
