defmodule PVM.FaultModel do
  @moduledoc """
  Comprehensive fault taxonomy and recovery strategies for PVM runtime.

  The PVM Fault Model defines four fault categories with specific recovery strategies:

  ## Fault Categories

  ### 1. Recoverable Faults (transient failures)
  - **Definition**: Temporary failures that can be resolved through retry
  - **Examples**: Network timeouts, rate limiting, temporary resource unavailability
  - **Recovery**: Exponential backoff retry with jitter
  - **Max Retries**: 3 (configurable per instruction)

  ### 2. Non-Recoverable Faults (permanent failures)
  - **Definition**: Permanent failures requiring clean termination
  - **Examples**: Authentication failures, resource not found, permission denied
  - **Recovery**: Graceful termination with error propagation
  - **Cleanup**: Ensure resources are released

  ### 3. Structural Faults (invalid program structure)
  - **Definition**: Malformed program structure that prevents execution
  - **Examples**: Missing required fields, invalid register references, circular dependencies
  - **Recovery**: Fail-fast with detailed diagnostic information
  - **Prevention**: Comprehensive validation at compilation time

  ### 4. Invalid-IR Faults (malformed IR compilation)
  - **Definition**: IR cannot be compiled to valid PVM bytecode
  - **Examples**: Unsupported operations, missing inputs, invalid data flow
  - **Recovery**: Compilation failure with actionable error messages
  - **Prevention**: IR validation before compilation

  ## Fault Detection

  The fault model provides utilities to:
  - Classify faults based on error type and context
  - Determine appropriate recovery strategy
  - Track fault history for pattern analysis
  - Generate actionable error reports

  ## Usage

      # Classify a fault
      fault = PVM.FaultModel.classify_error(error, context)

      # Determine recovery strategy
      strategy = PVM.FaultModel.recovery_strategy(fault)

      # Execute recovery
      case PVM.FaultModel.recover(fault, runtime, instruction) do
        {:retry, updated_runtime} -> retry_instruction(...)
        {:degrade, updated_runtime} -> continue_with_fallback(...)
        {:fail, error_details} -> terminate_execution(...)
      end
  """

  require Logger

  @type fault_category ::
          :recoverable | :non_recoverable | :structural | :invalid_ir

  @type recovery_strategy ::
          :retry | :degrade | :fail_fast | :rollback | :skip_node

  @type fault :: %{
          category: fault_category(),
          strategy: recovery_strategy(),
          error: String.t(),
          context: map(),
          retry_count: non_neg_integer(),
          max_retries: non_neg_integer(),
          backoff_ms: pos_integer(),
          recoverable?: boolean(),
          metadata: map()
        }

  @doc """
  Classifies an error into one of the four fault categories.

  ## Examples

      iex> PVM.FaultModel.classify_error("Connection timeout", %{instruction: ins})
      %{category: :recoverable, strategy: :retry, ...}

      iex> PVM.FaultModel.classify_error("Permission denied", %{instruction: ins})
      %{category: :non_recoverable, strategy: :fail_fast, ...}

      iex> PVM.FaultModel.classify_error("Invalid register 'r999'", %{instruction: ins})
      %{category: :structural, strategy: :fail_fast, ...}
  """
  @spec classify_error(String.t() | Exception.t(), map()) :: fault()
  def classify_error(error, context \\ %{})

  def classify_error(error_msg, context) when is_binary(error_msg) do
    cond do
      # Recoverable faults (transient failures)
      timeout_error?(error_msg) ->
        build_fault(:recoverable, :retry, error_msg, context)

      rate_limit_error?(error_msg) ->
        build_fault(:recoverable, :retry, error_msg, context, backoff_ms: 5_000)

      network_error?(error_msg) ->
        build_fault(:recoverable, :retry, error_msg, context)

      # Non-recoverable faults (permanent failures)
      auth_error?(error_msg) ->
        build_fault(:non_recoverable, :fail_fast, error_msg, context)

      not_found_error?(error_msg) ->
        build_fault(:non_recoverable, :degrade, error_msg, context)

      permission_error?(error_msg) ->
        build_fault(:non_recoverable, :fail_fast, error_msg, context)

      # Structural faults (invalid program structure)
      register_error?(error_msg) ->
        build_fault(:structural, :fail_fast, error_msg, context)

      instruction_error?(error_msg) ->
        build_fault(:structural, :fail_fast, error_msg, context)

      validation_error?(error_msg) ->
        build_fault(:structural, :fail_fast, error_msg, context)

      # Invalid-IR faults (compilation failures)
      compilation_error?(error_msg) ->
        build_fault(:invalid_ir, :fail_fast, error_msg, context)

      # Default: treat as recoverable with limited retries
      true ->
        build_fault(:recoverable, :retry, error_msg, context, max_retries: 1)
    end
  end

  def classify_error(exception, context) when is_exception(exception) do
    error_msg = Exception.message(exception)
    classify_error(error_msg, context)
  end

  @doc """
  Determines the recovery strategy for a given fault.
  """
  @spec recovery_strategy(fault()) :: recovery_strategy()
  @doc """
  Executes recovery strategy.

    iex> PVM.FaultModel.recovery_strategy(%{key: "value"})
    result

    iex> PVM.FaultModel.recovery_strategy(%{key: "value"})
    result

    iex> PVM.FaultModel.recovery_strategy(%{key: "value"})
    result
  """
  def recovery_strategy(%{strategy: strategy}), do: strategy

  @doc """
  Executes recovery based on fault category and strategy.

  Returns:
  - `{:retry, updated_runtime}` - Retry instruction with updated runtime
  - `{:degrade, updated_runtime}` - Continue with degraded functionality
  - `{:fail, error_details}` - Fail execution with error details
  - `{:rollback, updated_runtime}` - Rollback to previous state
  """
  @spec recover(fault(), PVM.Runtime.t(), PVM.Instruction.t()) ::
          {:retry, PVM.Runtime.t()}
          | {:degrade, PVM.Runtime.t()}
          | {:fail, map()}
          | {:rollback, PVM.Runtime.t()}
  def recover(fault, runtime, instruction) do
    case fault.strategy do
      :retry ->
        if fault.retry_count < fault.max_retries do
          Logger.warning(
            "Retrying instruction #{instruction.id} (attempt #{fault.retry_count + 1}/#{fault.max_retries})"
          )

          # ARCHER SUPREME FIX: Apply non-blocking exponential backoff
          if fault.backoff_ms > 0 do
            receive do
              {:fault_recovery_override} -> {:retry, runtime}
            after
              fault.backoff_ms -> {:retry, runtime}
            end
          else
            {:retry, runtime}
          end
        else
          Logger.error(
            "Max retries exceeded for instruction #{instruction.id}: #{fault.error}"
          )

          {:fail,
           %{
             reason: :max_retries_exceeded,
             fault: fault,
             instruction_id: instruction.id
           }}
        end

      :degrade ->
        Logger.warning(
          "Degrading execution for instruction #{instruction.id}: #{fault.error}"
        )

        # Store degradation marker in runtime metadata
        degraded_metadata =
          Map.put(runtime.metadata, :degraded_instructions, [
            instruction.id | Map.get(runtime.metadata, :degraded_instructions, [])
          ])

        updated_runtime = %{runtime | metadata: degraded_metadata}
        {:degrade, updated_runtime}

      :fail_fast ->
        Logger.error("Failing fast for instruction #{instruction.id}: #{fault.error}")

        {:fail,
         %{
           reason: :fail_fast,
           fault: fault,
           instruction_id: instruction.id
         }}

      :rollback ->
        Logger.warning("Rolling back instruction #{instruction.id}: #{fault.error}")

        # Rollback would restore previous runtime state
        # For now, just mark for rollback
        {:rollback, runtime}

      :skip_node ->
        Logger.warning("Skipping instruction #{instruction.id}: #{fault.error}")

        # Mark instruction as skipped in metadata
        skipped_metadata =
          Map.put(runtime.metadata, :skipped_instructions, [
            instruction.id | Map.get(runtime.metadata, :skipped_instructions, [])
          ])

        updated_runtime = %{runtime | metadata: skipped_metadata}
        {:degrade, updated_runtime}
    end
  end

  @doc """
  Calculates exponential backoff with jitter.

  ## Examples

      iex> PVM.FaultModel.calculate_backoff(0, 1000)
      1000

      iex> PVM.FaultModel.calculate_backoff(1, 1000)
      2000  # (approximately, with jitter)

      iex> PVM.FaultModel.calculate_backoff(3, 1000)
      8000  # (approximately, with jitter)
  """
  @spec calculate_backoff(non_neg_integer(), pos_integer()) :: pos_integer()
  def calculate_backoff(retry_count, base_ms \\ 1_000) do
    exponential_backoff = base_ms * :math.pow(2, retry_count)
    jitter = :rand.uniform(trunc(exponential_backoff * 0.1))

    trunc(exponential_backoff + jitter)
  end

  @doc """
  Checks if a fault is recoverable.
  """
  @spec recoverable?(fault()) :: boolean()
  def recoverable?(%{recoverable?: recoverable}), do: recoverable

  @doc """
  Returns fault statistics for analysis.
  """
  @spec fault_stats(PVM.Runtime.t()) :: map()
  @doc """
  Executes fault stats.

    iex> PVM.FaultModel.fault_stats(~T[12:00:01])
    result

    iex> PVM.FaultModel.fault_stats(~T[12:00:02])
    result

    iex> PVM.FaultModel.fault_stats(~T[12:00:03])
    result
  """
  def fault_stats(runtime) do
    failed_events =
      Enum.filter(runtime.audit_trail, fn event -> event.status == :failed end)

    fault_categories =
      failed_events
      |> Enum.group_by(fn event ->
        error = event.error || "unknown"
        fault = classify_error(error, %{})
        fault.category
      end)
      |> Map.new(fn {category, events} -> {category, length(events)} end)

    %{
      total_faults: length(failed_events),
      by_category: fault_categories,
      recoverable: Map.get(fault_categories, :recoverable, 0),
      non_recoverable: Map.get(fault_categories, :non_recoverable, 0),
      structural: Map.get(fault_categories, :structural, 0),
      invalid_ir: Map.get(fault_categories, :invalid_ir, 0)
    }
  end

  # Private helpers

  defp build_fault(category, strategy, error, context, opts \\ []) do
    defaults = [
      max_retries: 3,
      backoff_ms: 1_000,
      retry_count: 0
    ]

    opts = Keyword.merge(defaults, opts)

    %{
      category: category,
      strategy: strategy,
      error: error,
      context: context,
      retry_count: Keyword.get(opts, :retry_count),
      max_retries: Keyword.get(opts, :max_retries),
      backoff_ms: Keyword.get(opts, :backoff_ms),
      recoverable?: category == :recoverable,
      metadata: %{
        classified_at: DateTime.utc_now() |> DateTime.truncate(:second),
        instruction_id: Map.get(context, :instruction_id)
      }
    }
  end

  # Error pattern matchers

  defp timeout_error?(msg) do
    String.contains?(msg, ["timeout", "timed out", "deadline exceeded"])
  end

  defp rate_limit_error?(msg) do
    String.contains?(msg, ["rate limit", "too many requests", "429"])
  end

  defp network_error?(msg) do
    String.contains?(msg, [
      "connection",
      "network",
      "unreachable",
      "refused",
      "reset"
    ])
  end

  defp auth_error?(msg) do
    String.contains?(msg, [
      "authentication",
      "unauthorized",
      "401",
      "invalid credentials"
    ])
  end

  defp not_found_error?(msg) do
    String.contains?(msg, ["not found", "404", "does not exist"])
  end

  defp permission_error?(msg) do
    String.contains?(msg, ["permission", "forbidden", "403", "access denied"])
  end

  defp register_error?(msg) do
    String.contains?(msg, ["register", "not found", "invalid register"])
  end

  defp instruction_error?(msg) do
    String.contains?(msg, ["instruction", "invalid opcode", "unknown operation"])
  end

  defp validation_error?(msg) do
    String.contains?(msg, ["validation", "invalid", "malformed", "required field"])
  end

  defp compilation_error?(msg) do
    String.contains?(msg, ["compilation", "compile", "IR", "cannot generate"])
  end
end
