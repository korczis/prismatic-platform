defmodule PrismaticDark.Sandbox.Integration do
  @moduledoc """
  Integration helpers for sandboxed operations in PrismaticDark.

  Provides convenient wrappers for common sandboxed operations that combine
  ethics validation and sandbox isolation into unified execution contexts.

  ## Features

  - **Full Isolation**: Combines ethics and sandbox constraints
  - **Status Monitoring**: Comprehensive system readiness checks
  - **Safe Execution**: Wrapped operations with proper error handling
  - **Audit Trail**: All operations are logged for compliance

  ## Usage

      # Execute with full isolation
      {:ok, result} = Integration.with_full_isolation(fn ->
        Synthetic.generate_persons(10)
      end)

      # Check system readiness
      if Integration.ready?() do
        # Safe to proceed with sandboxed operations
      end

      # Get comprehensive status
      status = Integration.status()

  ## Safety Guarantees

  All operations executed through this module are:
  - Validated against ethical constraints
  - Executed within sandbox isolation
  - Logged for audit purposes
  - Protected from external access
  """

  require Logger

  alias PrismaticDark.Ethics
  alias PrismaticDark.Sandbox

  @doc """
  Executes a simulation within full sandbox and ethics constraints.

  This function ensures that:
  1. All ethical constraints are validated before execution
  2. Sandbox isolation is verified and active
  3. The operation runs in a protected context
  4. All activity is logged for audit purposes

  ## Options

  - `:timeout` - Maximum execution time in milliseconds (default: 30_000)
  - `:isolation_level` - Sandbox isolation level (default: `:strict`)
  - `:log_activity` - Whether to log the activity (default: `true`)
  - `:activity_type` - Activity type for logging (default: `:sandboxed_execution`)

  ## Examples

      # Basic execution
      {:ok, result} = Integration.with_full_isolation(fn ->
        Synthetic.generate_persons(10)
      end)

      # With custom options
      {:ok, result} = Integration.with_full_isolation(
        fn -> long_running_simulation() end,
        timeout: 60_000,
        isolation_level: :educational
      )

  ## Returns

  - `{:ok, term()}` - Operation completed successfully with result
  - `{:error, :ethics_validation_failed}` - Ethics constraints not satisfied
  - `{:error, :sandbox_isolation_failed}` - Sandbox isolation not verified
  - `{:error, {:execution_failed, reason}}` - Operation failed during execution
  """
  @spec with_full_isolation((-> term()), keyword()) :: {:ok, term()} | {:error, term()}
  def with_full_isolation(fun, opts \\ []) when is_function(fun, 0) do
    timeout = Keyword.get(opts, :timeout, 30_000)
    log_activity = Keyword.get(opts, :log_activity, true)
    activity_type = Keyword.get(opts, :activity_type, :sandboxed_execution)

    with :ok <- validate_ethics_constraints(),
         :ok <- verify_sandbox_isolation() do
      execute_with_protection(fun, timeout, log_activity, activity_type)
    end
  end

  @doc """
  Checks if the system is ready for sandboxed operations.

  Performs quick validation of both ethics constraints and sandbox
  isolation to determine if the system is in a safe state for
  executing sandboxed operations.

  ## Examples

      if Integration.ready?() do
        # Safe to proceed
        {:ok, _} = Integration.with_full_isolation(fn -> operation() end)
      else
        Logger.warning("System not ready for sandboxed operations")
      end

  ## Returns

  - `true` - System is ready for sandboxed operations
  - `false` - System is not in a safe state
  """
  @spec ready?() :: boolean()
  def ready? do
    case {validate_ethics_constraints(), verify_sandbox_isolation()} do
      {:ok, :ok} -> true
      _ -> false
    end
  end

  @doc """
  Returns a detailed status of all isolation layers.

  Provides comprehensive information about the current state of
  ethics constraints and sandbox isolation, useful for monitoring
  and debugging.

  ## Examples

      status = Integration.status()
      IO.inspect(status.ethics)
      IO.inspect(status.sandbox)
      IO.inspect(status.ready)

  ## Returns

  A map containing:
  - `:ethics` - Current ethics constraints status
  - `:sandbox` - Current sandbox isolation status
  - `:ready` - Boolean indicating if system is ready
  - `:timestamp` - When the status was generated
  """
  @spec status() :: map()
  def status do
    %{
      ethics: get_ethics_status(),
      sandbox: Sandbox.get_isolation_status(),
      ready: ready?(),
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Executes multiple operations in sequence within isolation.

  Each operation is executed only if the previous one succeeds.
  All operations share the same isolation context.

  ## Examples

      operations = [
        fn -> Synthetic.generate_persons(5) end,
        fn -> Synthetic.generate_communications(10) end
      ]

      {:ok, results} = Integration.with_sequential_isolation(operations)

  ## Returns

  - `{:ok, [term()]}` - All operations completed successfully
  - `{:error, reason}` - First failure encountered
  """
  @spec with_sequential_isolation([(-> term())], keyword()) ::
          {:ok, [term()]} | {:error, term()}
  def with_sequential_isolation(operations, opts \\ []) when is_list(operations) do
    with :ok <- validate_ethics_constraints(),
         :ok <- verify_sandbox_isolation() do
      execute_sequential(operations, opts)
    end
  end

  @doc """
  Validates isolation and returns detailed diagnostics.

  Useful for troubleshooting when `ready?/0` returns `false`.

  ## Examples

      case Integration.diagnose() do
        {:ok, :healthy} ->
          # All systems operational

        {:error, diagnostics} ->
          Logger.error("Isolation issues detected: \#{inspect(diagnostics)}")
      end

  ## Returns

  - `{:ok, :healthy}` - All isolation layers are functioning
  - `{:error, map()}` - Detailed diagnostics of failures
  """
  @spec diagnose() :: {:ok, :healthy} | {:error, map()}
  def diagnose do
    ethics_result = validate_ethics_constraints()
    sandbox_result = verify_sandbox_isolation()

    case {ethics_result, sandbox_result} do
      {:ok, :ok} ->
        {:ok, :healthy}

      _ ->
        diagnostics = %{
          ethics: format_diagnostic(ethics_result),
          sandbox: format_diagnostic(sandbox_result),
          timestamp: DateTime.utc_now()
        }

        {:error, diagnostics}
    end
  end

  # Private Functions

  @spec validate_ethics_constraints() :: :ok | {:error, :ethics_validation_failed}
  defp validate_ethics_constraints do
    case Ethics.validate_all_constraints() do
      :ok ->
        :ok

      {:error, reason} ->
        Logger.warning("Ethics validation failed: #{inspect(reason)}")
        {:error, :ethics_validation_failed}
    end
  end

  @spec verify_sandbox_isolation() :: :ok | {:error, :sandbox_isolation_failed}
  defp verify_sandbox_isolation do
    case Sandbox.verify_isolation() do
      :ok ->
        :ok

      {:error, violations} ->
        Logger.warning("Sandbox isolation failed: #{inspect(violations)}")
        {:error, :sandbox_isolation_failed}
    end
  end

  @spec execute_with_protection(
          (-> term()),
          timeout :: pos_integer(),
          log_activity :: boolean(),
          activity_type :: atom()
        ) :: {:ok, term()} | {:error, {:execution_failed, term()}}
  defp execute_with_protection(fun, timeout, log_activity, activity_type) do
    if log_activity do
      Ethics.log_educational_activity(activity_type, %{
        status: :started,
        timestamp: DateTime.utc_now()
      })
    end

    task = Task.async(fn -> execute_safely(fun) end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, {:ok, result}} ->
        if log_activity do
          Ethics.log_educational_activity(activity_type, %{
            status: :completed,
            timestamp: DateTime.utc_now()
          })
        end

        {:ok, result}

      {:ok, {:error, reason}} ->
        if log_activity do
          Ethics.log_educational_activity(activity_type, %{
            status: :failed,
            reason: reason,
            timestamp: DateTime.utc_now()
          })
        end

        {:error, {:execution_failed, reason}}

      nil ->
        if log_activity do
          Ethics.log_educational_activity(activity_type, %{
            status: :timeout,
            timeout_ms: timeout,
            timestamp: DateTime.utc_now()
          })
        end

        {:error, {:execution_failed, :timeout}}
    end
  end

  @spec execute_safely((-> term())) :: {:ok, term()} | {:error, term()}
  defp execute_safely(fun) do
    try do
      result = fun.()
      {:ok, result}
    rescue
      exception ->
        {:error, Exception.message(exception)}
    catch
      :exit, reason ->
        {:error, {:exit, reason}}

      :throw, value ->
        {:error, {:throw, value}}
    end
  end

  @spec execute_sequential([(-> term())], keyword()) ::
          {:ok, [term()]} | {:error, term()}
  defp execute_sequential(operations, opts) do
    timeout = Keyword.get(opts, :timeout, 30_000)
    log_activity = Keyword.get(opts, :log_activity, true)

    if log_activity do
      Ethics.log_educational_activity(:sequential_execution, %{
        status: :started,
        operation_count: length(operations),
        timestamp: DateTime.utc_now()
      })
    end

    result =
      Enum.reduce_while(operations, {:ok, []}, fn operation, {:ok, results} ->
        case execute_with_protection(operation, timeout, false, :sequential_step) do
          {:ok, result} ->
            {:cont, {:ok, [result | results]}}

          {:error, reason} ->
            {:halt, {:error, reason}}
        end
      end)

    case result do
      {:ok, results} ->
        if log_activity do
          Ethics.log_educational_activity(:sequential_execution, %{
            status: :completed,
            operation_count: length(operations),
            timestamp: DateTime.utc_now()
          })
        end

        {:ok, Enum.reverse(results)}

      {:error, reason} ->
        if log_activity do
          Ethics.log_educational_activity(:sequential_execution, %{
            status: :failed,
            reason: reason,
            timestamp: DateTime.utc_now()
          })
        end

        {:error, reason}
    end
  end

  @spec get_ethics_status() :: map()
  defp get_ethics_status do
    constraints = Ethics.get_current_constraints()
    audit_status = Ethics.get_audit_status()

    %{
      constraints: constraints,
      audit: audit_status,
      validation_result: validate_ethics_constraints()
    }
  end

  @spec format_diagnostic(:ok | {:error, term()}) :: map()
  defp format_diagnostic(:ok) do
    %{status: :healthy, issues: []}
  end

  defp format_diagnostic({:error, reason}) do
    %{status: :unhealthy, issues: [reason]}
  end
end
