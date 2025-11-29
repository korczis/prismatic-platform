defmodule Prismatic.Policy.MCPPrefer do
  @moduledoc """
  Policy module that determines whether to use MCP/Tidewave or fall back to internal execution.

  This policy enforces the preference for MCP-based execution when available,
  but allows graceful fallback to internal execution to maintain system functionality.
  """

  require Logger
  alias Prismatic.System.SelfAwareness

  @doc """
  Determines if MCP should be used for execution.

  Returns true if:
  - MCP client is configured and connected
  - Tidewave integration is healthy
  - System is self-aware

  Returns false otherwise, allowing fallback to internal execution.
  """
  @spec should_use_mcp?() :: boolean()
  def should_use_mcp? do
    with {:ok, true} <- check_mcp_configured(),
         {:ok, true} <- check_mcp_connected(),
         {:ok, true} <- check_tidewave_healthy(),
         {:ok, true} <- check_system_self_aware() do
      true
    else
      {:ok, false} ->
        false

      {:error, reason} ->
        Logger.warning("MCP policy check failed: #{inspect(reason)}")
        false
    end
  end

  @doc """
  Enforces MCP usage for a given operation.

  If MCP is required but not available, returns an error.
  If MCP is preferred but not available, returns :fallback_allowed.
  """
  @spec enforce_mcp(atom(), Keyword.t()) :: :ok | :fallback_allowed | {:error, term()}
  def enforce_mcp(operation, opts \\ []) do
    required? = Keyword.get(opts, :required, false)

    case should_use_mcp?() do
      true ->
        :ok

      false when required? ->
        {:error, :mcp_required_but_unavailable}

      false ->
        Logger.info("MCP unavailable for #{operation}, fallback allowed")
        :fallback_allowed
    end
  end

  @doc """
  Records evidence of execution method used.

  This creates an audit trail showing whether MCP or internal execution was used.
  """
  @spec record_execution_evidence(String.t(), :mcp | :internal, map()) :: :ok
  def record_execution_evidence(operation_id, executor, metadata) do
    evidence = %{
      operation_id: operation_id,
      executor: executor,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      mcp_available: should_use_mcp?(),
      metadata: metadata
    }

    # Store in blackboard for audit
    Prismatic.Kernel.Blackboard.put(
      :execution_evidence,
      operation_id,
      evidence
    )

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :policy, :mcp_prefer, :execution],
      %{},
      %{executor: executor, operation_id: operation_id}
    )

    # Log for transparency
    Logger.info("Execution evidence recorded: #{operation_id} via #{executor}")

    :ok
  end

  @doc """
  Validates that evidence exists for a given operation.

  Used to ensure all operations have proper audit trails.
  """
  @spec validate_evidence(String.t()) :: {:ok, map()} | {:error, :no_evidence}
  def validate_evidence(operation_id) do
    case Prismatic.Kernel.Blackboard.get(:execution_evidence, operation_id) do
      {:ok, evidence} -> {:ok, evidence}
      _ -> {:error, :no_evidence}
    end
  end

  # Private functions

  defp check_mcp_configured do
    case Application.get_env(:prismatic_mcp, :url) do
      nil -> {:ok, false}
      "" -> {:ok, false}
      _url -> {:ok, true}
    end
  end

  defp check_mcp_connected do
    # Check if MCP client is running and connected
    case Process.whereis(Prismatic.MCP.Client) do
      nil ->
        {:ok, false}

      pid when is_pid(pid) ->
        # Try to get health status
        try do
          case GenServer.call(pid, :health, 5000) do
            %{connected: true} -> {:ok, true}
            _ -> {:ok, false}
          end
        catch
          :exit, _ -> {:ok, false}
        end
    end
  end

  defp check_tidewave_healthy do
    # Check Tidewave integration health
    # This would normally check the actual Tidewave client
    # For now, we'll check configuration
    case Application.get_env(:prismatic_tidewave, :base_url) do
      nil -> {:ok, false}
      "" -> {:ok, false}
      _url -> {:ok, true}
    end
  end

  defp check_system_self_aware do
    # System must be self-aware to use external integrations
    {:ok, SelfAwareness.self_aware?()}
  end
end
