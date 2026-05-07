defmodule Prismatic.NestedLoop.Executor do
  @moduledoc """
  Unified executor for all nested loop types with adaptive optimization

  This module implements the core execution engine that can handle:
  - Six Nested Loops (psychological transformation)
  - Nested Persona Loops (intelligence operations)
  - Technical recursive processing

  Features:
  - LIFO stack management
  - Adaptive depth limiting
  - Lazy evaluation (only descend when necessary)
  - Automatic timeout and circuit breaking
  - Cross-domain telemetry
  """

  alias Prismatic.NestedLoop
  alias Prismatic.NestedLoop.{CircuitBreaker, Telemetry}

  require Logger

  @doc """
  Execute a nested loop configuration with full coordination
  """
  def execute(%NestedLoop{} = config) do
    Logger.debug("Starting nested loop execution with #{length(config.levels)} levels")

    with {:ok, prepared_config} <- prepare_execution(config),
         {:ok, results} <- execute_levels(prepared_config),
         {:ok, final_results} <- finalize_execution(results, prepared_config) do
      {:ok, final_results}
    else
      {:error, reason} = error ->
        Logger.warning("Nested loop execution failed: #{inspect(reason)}")
        cleanup_on_error(config, reason)
        error

      {:timeout, partial_results} ->
        Logger.warning("Nested loop execution timed out")
        {:timeout, partial_results}
    end
  end

  @doc """
  Execute levels with lazy evaluation and adaptive depth control
  """
  def execute_levels(config, acc \\ [])

  def execute_levels(%{levels: []}, acc) do
    {:ok, Enum.reverse(acc)}
  end

  def execute_levels(%{depth: depth, max_depth: max_depth}, acc) when depth >= max_depth do
    Logger.warning("Maximum nesting depth #{max_depth} reached")
    {:error, {:max_depth_exceeded, acc}}
  end

  def execute_levels(%{timeout: timeout, started_at: started_at} = config, acc) do
    elapsed = System.monotonic_time(:millisecond) - started_at

    if elapsed >= timeout do
      Logger.warning("Nested loop execution timeout after #{elapsed}ms")
      {:timeout, Enum.reverse(acc)}
    else
      execute_next_level(config, acc)
    end
  end

  defp execute_next_level(%{levels: [level | remaining_levels]} = config, acc) do
    Logger.debug("Executing level: #{inspect(level.name)} at depth #{config.depth}")

    # Emit telemetry for level entry
    Telemetry.emit(:level_enter, %{
      level: level.name,
      depth: config.depth,
      total_levels: length(config.levels)
    }, config.context)

    with {:ok, entered_context} <- enter_level(level, config),
         {:ok, processed_result, new_context} <- process_level(level, config.context.input, entered_context),
         {:ok, exit_result} <- exit_level(level, processed_result, new_context) do

      # Update configuration for next level
      updated_config = %{config |
        levels: remaining_levels,
        context: %{new_context | depth: new_context.depth + 1},
        depth: config.depth + 1
      }

      case should_continue_execution(level, new_context, updated_config) do
        {:continue, input_for_next} ->
          updated_config = put_in(updated_config.context.input, input_for_next)
          execute_levels(updated_config, [exit_result | acc])

        {:complete, final_result} ->
          Logger.debug("Level #{level.name} completed execution early")
          {:ok, Enum.reverse([final_result | acc])}

        {:skip_remaining, result} ->
          Logger.debug("Level #{level.name} requested to skip remaining levels")
          {:ok, Enum.reverse([result | acc])}
      end
    else
      {:error, reason} ->
        handle_level_error(level, reason, config, acc)

      {:timeout, partial} ->
        {:timeout, Enum.reverse([partial | acc])}
    end
  end

  defp enter_level(level, config) do
    case apply_handler(level, :enter, [config.context]) do
      {:ok, new_context} ->
        {:ok, new_context}

      {:error, reason} ->
        Logger.warning("Failed to enter level #{level.name}: #{inspect(reason)}")
        {:error, {:enter_failed, level.name, reason}}

      other ->
        Logger.warning("Unexpected return from enter handler: #{inspect(other)}")
        {:error, {:invalid_enter_response, other}}
    end
  end

  defp process_level(level, input, context) do
    case apply_handler(level, :process, [input, context]) do
      {:ok, result} ->
        {:ok, result, context}

      {:continue, result, new_context} ->
        {:ok, result, new_context}

      {:complete, result} ->
        {:ok, result, put_in(context.complete?, true)}

      {:error, reason} ->
        Logger.warning("Failed to process level #{level.name}: #{inspect(reason)}")
        {:error, {:process_failed, level.name, reason}}

      other ->
        Logger.warning("Unexpected return from process handler: #{inspect(other)}")
        {:error, {:invalid_process_response, other}}
    end
  end

  defp exit_level(level, result, context) do
    case apply_handler(level, :exit, [result, context]) do
      {:ok, final_result} ->
        # Emit telemetry for level exit
        Telemetry.emit(:level_exit, %{
          level: level.name,
          depth: context.depth,
          success: true
        }, context)

        {:ok, final_result}

      {:error, reason} ->
        Logger.warning("Failed to exit level #{level.name}: #{inspect(reason)}")

        Telemetry.emit(:level_exit, %{
          level: level.name,
          depth: context.depth,
          success: false,
          reason: reason
        }, context)

        {:error, {:exit_failed, level.name, reason}}

      other ->
        Logger.warning("Unexpected return from exit handler: #{inspect(other)}")
        {:error, {:invalid_exit_response, other}}
    end
  end

  defp should_continue_execution(level, context, config) do
    cond do
      Map.get(context, :complete?, false) ->
        {:complete, context.input}

      Map.get(level, :skip_remaining?, false) ->
        {:skip_remaining, context.input}

      apply_handler(level, :should_descend?, [context], true) ->
        {:continue, context.input}

      true ->
        {:complete, context.input}
    end
  end

  defp apply_handler(level, function_name, args, default \\ nil) do
    handler = Map.get(level, :handler)
    module = Map.get(level, :module)

    cond do
      is_function(handler) ->
        apply(handler, args)

      is_atom(module) and function_exported?(module, function_name, length(args)) ->
        apply(module, function_name, args)

      default != nil ->
        default

      true ->
        {:error, {:handler_not_found, function_name}}
    end
  end

  defp prepare_execution(config) do
    # Optimize max depth based on runtime conditions
    optimal_depth = NestedLoop.calculate_optimal_depth(config.max_depth, config.context)

    updated_config = %{config |
      max_depth: optimal_depth,
      circuit_state: CircuitBreaker.initial_state()
    }

    Telemetry.emit(:execution_start, %{
      total_levels: length(config.levels),
      max_depth: optimal_depth,
      timeout: config.timeout
    }, config.context)

    {:ok, updated_config}
  end

  defp finalize_execution(results, config) do
    Telemetry.emit(:execution_complete, %{
      total_levels: length(results),
      duration: System.monotonic_time(:millisecond) - config.started_at
    }, config.context)

    {:ok, results}
  end

  defp handle_level_error(level, reason, config, acc) do
    Logger.error("Level #{level.name} failed: #{inspect(reason)}")

    # Attempt to handle the error gracefully
    case apply_handler(level, :terminate, [reason, config.context], {:error, reason}) do
      {:ok, partial_result} ->
        Logger.info("Level #{level.name} handled error gracefully")
        execute_levels(%{config | levels: tl(config.levels)}, [partial_result | acc])

      {:error, _} = error ->
        error
    end
  end

  defp cleanup_on_error(config, reason) do
    Telemetry.emit(:execution_error, %{
      reason: reason,
      depth_reached: config.depth
    }, config.context)

    # Cleanup any resources if needed
    :ok
  end
end
