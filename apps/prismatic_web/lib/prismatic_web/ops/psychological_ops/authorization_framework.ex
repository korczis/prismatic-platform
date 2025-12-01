defmodule PrismaticWeb.Ops.PsychologicalOps.AuthorizationFramework do
  @moduledoc """
  Authorization framework for Psychological Operations.

  Enforces strict L2-L4 authorization levels with audit logging.
  All psychological operations are defensive-only and require
  comprehensive audit trails due to sensitivity.

  ## Authorization Levels

  - **L2**: Basic behavioral analysis (4 operations)
    - Behavioral momentum tracking
    - Reciprocity manipulation detection
    - Scarcity tactics identification
    - Urgency manipulation detection

  - **L3**: Advanced influence detection (17 operations)
    - Most behavioral, cognitive bias, and social engineering ops
    - Requires senior analyst approval
    - Full audit logging required

  - **L4**: Critical psychological warfare (7 operations)
    - Habit formation manipulation analysis
    - Crowd psychology analysis
    - Social contagion modeling
    - Mass persuasion campaign detection
    - Collective behavior manipulation
    - Panic propagation modeling
    - Trust exploitation modeling
    - Multi-stage influence campaign analysis
  """

  require Logger

  @type authorization_level :: :L2 | :L3 | :L4
  @type user_clearance :: %{
          level: authorization_level(),
          user_id: String.t(),
          approved_operations: [atom()],
          restrictions: keyword()
        }

  @doc """
  Check if user is authorized for operation.
  """
  @spec authorized?(user_clearance(), atom()) :: boolean()
  def authorized?(%{level: user_level} = clearance, operation_id) do
    case PrismaticWeb.Ops.PsychologicalOps.OperationsRegistry.get_operation(operation_id) do
      {:ok, operation} ->
        required_level = operation.authorization_level

        level_sufficient?(user_level, required_level) and
          operation_approved?(clearance, operation_id)

      _ ->
        false
    end
  end

  @doc """
  Create audit log entry for psychological operation.
  """
  @spec log_operation_attempt(user_clearance(), atom(), map()) :: :ok
  def log_operation_attempt(clearance, operation_id, parameters) do
    Logger.warning("""
    [PSYCHOLOGICAL OPS] Operation Attempt
    User: #{clearance.user_id}
    Level: #{clearance.level}
    Operation: #{operation_id}
    Parameters: #{inspect(parameters, limit: 100)}
    Timestamp: #{DateTime.truncate(DateTime.utc_now(), :second)}
    """)

    # In production, this would write to secure audit log
    :ok
  end

  @doc """
  Log successful operation execution.
  """
  @spec log_operation_success(user_clearance(), atom(), map()) :: :ok
  def log_operation_success(clearance, operation_id, result) do
    Logger.info("""
    [PSYCHOLOGICAL OPS] Operation Success
    User: #{clearance.user_id}
    Operation: #{operation_id}
    Result: #{inspect(result, limit: 200)}
    Timestamp: #{DateTime.truncate(DateTime.utc_now(), :second)}
    """)

    :ok
  end

  # Private functions

  defp level_sufficient?(user_level, required_level) do
    level_value(user_level) >= level_value(required_level)
  end

  defp level_value(:L2), do: 2
  defp level_value(:L3), do: 3
  defp level_value(:L4), do: 4
  defp level_value(_), do: 0

  defp operation_approved?(%{approved_operations: approved}, operation_id) do
    operation_id in approved or approved == [:all]
  end
end
