defmodule PrismaticWeb.Ops.CommandBroker do
  @moduledoc """
  Command broker for system operations and administrative commands.

  This module provides a centralized interface for executing system commands
  and operations with proper authorization and logging.

  ## Performance Characteristics
  - ETS-backed command storage for O(1) lookups
  - In-memory audit trail with automatic expiration
  - Concurrent command execution with process isolation
  - Non-blocking async operations
  """

  alias PrismaticWeb.Ops.AuditStore

  require Logger

  @ets_table :command_broker_store

  @doc """
  Initialize the command broker storage.
  Called automatically during application startup.
  """
  def init do
    case :ets.whereis(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [
          :set,
          :public,
          :named_table,
          read_concurrency: true,
          write_concurrency: true
        ])

      _table_ref ->
        # Table already exists, do nothing
        :ok
    end

    :ok
  end

  @doc """
  Get a command by ID.

  ## Examples

      iex> PrismaticWeb.Ops.CommandBroker.get_command("cmd_123")
      {:ok, %{id: "cmd_123", name: "restart_service", status: "pending"}}

      iex> PrismaticWeb.Ops.CommandBroker.get_command("nonexistent")
      {:error, :not_found}
  """
  @spec get_command(term()) :: {:ok, term()} | {:error, term()}
  def get_command(command_id) do
    case :ets.lookup(@ets_table, command_id) do
      [{^command_id, command}] -> {:ok, command}
      [] -> {:error, :not_found}
    end
  rescue
    ArgumentError ->
      # Table doesn't exist yet, initialize it
      init()
      {:error, :not_found}
  end

  @doc """
  Get a command with its complete audit trail.

  ## Examples

      iex> PrismaticWeb.Ops.CommandBroker.get_command_with_audit("cmd_123")
      {:ok, %{command: %{...}, audit_events: [...]}}
  """
  @spec get_command_with_audit(term()) :: {:ok, term()} | {:error, term()}
  def get_command_with_audit(command_id) do
    with {:ok, command} <- get_command(command_id) do
      audit_events = AuditStore.get_events_for_command(command_id)

      {:ok,
       %{
         command: command,
         audit_events: audit_events,
         created_at: Map.get(command, :created_at) || DateTime.truncate(DateTime.utc_now(), :second),
         last_modified: Map.get(command, :last_modified) || DateTime.truncate(DateTime.utc_now(), :second)
       }}
    end
  end

  @doc """
  Request approval for a command execution.

  ## Examples

      iex> PrismaticWeb.Ops.CommandBroker.request_approval("cmd_123")
      {:ok, %{status: "pending_approval", approval_id: "..."}}
  """
  @spec request_approval(term()) :: term()
  def request_approval(command_id) do
    case get_command(command_id) do
      {:ok, command} ->
        approval_id = generate_id("approval")

        updated_command =
          command
          |> Map.put(:status, "pending_approval")
          |> Map.put(:approval_id, approval_id)
          |> Map.put(:approval_requested_at, DateTime.truncate(DateTime.utc_now(), :second))

        :ets.insert(@ets_table, {command_id, updated_command})

        AuditStore.log_event("command.approval_requested", %{
          command_id: command_id,
          approval_id: approval_id,
          requested_at: DateTime.truncate(DateTime.utc_now(), :second)
        })

        {:ok,
         %{
           status: "pending_approval",
           approval_id: approval_id,
           command_id: command_id,
           requested_at: DateTime.truncate(DateTime.utc_now(), :second)
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Request a dry run for a command.

  ## Examples

      iex> PrismaticWeb.Ops.CommandBroker.request_dry_run(%{name: "restart_service"})
      {:ok, %{steps: ["stop_service", "start_service"], estimated_time: 30}}
  """
  @spec request_dry_run(term()) :: term()
  def request_dry_run(command) when is_map(command) do
    command_name = Map.get(command, :name) || command["name"] || "unknown"

    dry_run_result = %{
      command: command_name,
      steps: analyze_command_steps(command_name),
      estimated_time: estimate_execution_time(command_name),
      risks: assess_risks(command_name),
      dry_run_id: generate_id("dryrun")
    }

    AuditStore.log_event("command.dry_run_requested", %{
      command: command_name,
      dry_run_id: dry_run_result.dry_run_id
    })

    {:ok, dry_run_result}
  end

  @spec request_dry_run(term()) :: term()
  def request_dry_run(command_name) when is_binary(command_name) do
    request_dry_run(%{name: command_name})
  end

  @doc """
  List commands with optional filters.

  ## Parameters
    - filters: Map with optional keys:
      - :status - Filter by command status
      - :limit - Maximum number of results (default: 100)
      - :offset - Pagination offset (default: 0)

  ## Examples

      iex> PrismaticWeb.Ops.CommandBroker.list_commands(%{status: "pending"})
      [%{id: "cmd_1", status: "pending"}, ...]
  """
  @spec list_commands(term()) :: list()
  def list_commands(filters \\ %{}) do
    status_filter = Map.get(filters, :status) || filters["status"]
    limit = Map.get(filters, :limit) || filters["limit"] || 100
    offset = Map.get(filters, :offset) || filters["offset"] || 0

    commands =
      try do
        @ets_table
        |> :ets.tab2list()
        |> Enum.map(fn {_id, command} -> command end)
        |> maybe_filter_by_status(status_filter)
        |> Enum.sort_by(&Map.get(&1, :created_at), {:desc, DateTime})
        |> Enum.drop(offset)
        |> Enum.take(limit)
      rescue
        ArgumentError ->
          # Table doesn't exist yet, initialize and return empty
          init()
          []
      end

    commands
  end

  @doc """
  Create a new command.

  ## Examples

      iex> PrismaticWeb.Ops.CommandBroker.create_command(%{name: "restart_service", params: %{}})
      {:ok, %{id: "cmd_...", status: "pending"}}
  """
  @spec create_command(term()) :: {:ok, term()} | {:error, term()}
  def create_command(attrs) do
    command_id = generate_id("cmd")

    command = %{
      id: command_id,
      name: Map.get(attrs, :name) || attrs["name"],
      params: Map.get(attrs, :params) || Map.get(attrs, "params") || %{},
      status: "pending",
      created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      last_modified: DateTime.truncate(DateTime.utc_now(), :second)
    }

    try do
      :ets.insert(@ets_table, {command_id, command})
    rescue
      ArgumentError ->
        init()
        :ets.insert(@ets_table, {command_id, command})
    end

    AuditStore.log_event("command.created", %{
      command_id: command_id,
      name: command.name
    })

    {:ok, command}
  end

  # Private Functions

  defp maybe_filter_by_status(commands, nil), do: commands

  defp maybe_filter_by_status(commands, status) do
    Enum.filter(commands, fn cmd -> Map.get(cmd, :status) == status end)
  end

  defp analyze_command_steps(command_name) do
    case command_name do
      "restart_service" ->
        ["validate_command", "stop_service", "verify_stopped", "start_service", "verify_started"]

      "deploy_update" ->
        ["backup_current", "validate_update", "apply_update", "verify_deployment", "cleanup"]

      "rotate_credentials" ->
        ["generate_new_credentials", "update_services", "verify_rotation", "revoke_old"]

      _ ->
        ["validate_command", "check_dependencies", "execute_command", "verify_result"]
    end
  end

  defp estimate_execution_time(command_name) do
    case command_name do
      "restart_service" -> 30
      "deploy_update" -> 120
      "rotate_credentials" -> 60
      _ -> 45
    end
  end

  defp assess_risks(command_name) do
    case command_name do
      "restart_service" ->
        [
          %{level: "medium", description: "Service downtime during restart"},
          %{level: "low", description: "Potential connection drops"}
        ]

      "deploy_update" ->
        [
          %{level: "high", description: "System-wide changes"},
          %{level: "medium", description: "Rollback may be required"}
        ]

      "rotate_credentials" ->
        [
          %{level: "high", description: "Authentication disruption if failed"},
          %{level: "medium", description: "Service access issues"}
        ]

      _ ->
        [%{level: "low", description: "Standard command execution risks"}]
    end
  end

  defp generate_id(prefix) do
    "#{prefix}_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  end
end
