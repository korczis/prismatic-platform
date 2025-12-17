defmodule PrismaticNabla.Core.SafetyGuards do
  @moduledoc """
  Safety mechanisms for the NABLA-Infinity framework.

  Implements various safeguards including recursion limits, resource monitoring,
  and ethical constraints to prevent harmful or runaway introspection.

  ## Safety Checks

  - **Recursion Depth**: Prevents infinite recursion loops
  - **Execution Time**: Enforces maximum processing time
  - **Resource Usage**: Monitors memory and CPU consumption
  - **Ethical Constraints**: Integrates with Level 8 ethical evaluation
  - **Stability Requirements**: Ensures system stability during processing
  """

  alias PrismaticNabla.Types.EpistemicState

  @type safety_result :: {:ok, :safe} | {:error, safety_violation()}

  @type safety_violation ::
          :recursion_depth_exceeded
          | :execution_time_exceeded
          | :memory_limit_exceeded
          | :cpu_limit_exceeded
          | :ethical_violation
          | :stability_violation
          | {:custom, term()}

  @max_recursion_depth 50
  @max_execution_time_ms 300_000
  @max_memory_bytes 1_000_000_000
  # CPU percent threshold reserved for future CPU monitoring
  # Currently not enforced due to cross-platform scheduler differences
  @max_cpu_percent 80.0

  # Suppress unused warning - reserved for future use
  _ = @max_cpu_percent

  @doc """
  Performs all safety checks before processing a level.
  """
  @spec check_safety(non_neg_integer() | :infinity, EpistemicState.t(), map()) :: safety_result()
  def check_safety(level, epistemic_state, context) do
    checks = [
      check_recursion_depth(epistemic_state),
      check_execution_time(context),
      check_memory_usage(),
      check_ethical_constraints(level, epistemic_state, context),
      check_stability_requirements(epistemic_state)
    ]

    case Enum.find(checks, &match?({:error, _}, &1)) do
      nil -> {:ok, :safe}
      error -> error
    end
  end

  @doc """
  Checks if recursion depth is within limits.
  """
  @spec check_recursion_depth(EpistemicState.t()) :: safety_result()
  def check_recursion_depth(epistemic_state) do
    if epistemic_state.recursion_depth > @max_recursion_depth do
      {:error, :recursion_depth_exceeded}
    else
      {:ok, :safe}
    end
  end

  @doc """
  Checks if execution time is within limits.
  """
  @spec check_execution_time(map()) :: safety_result()
  def check_execution_time(context) do
    case Map.get(context, :start_time) do
      nil ->
        {:ok, :safe}

      start_time when is_integer(start_time) ->
        elapsed = System.monotonic_time(:millisecond) - start_time

        if elapsed > @max_execution_time_ms do
          {:error, :execution_time_exceeded}
        else
          {:ok, :safe}
        end

      _ ->
        {:ok, :safe}
    end
  end

  @doc """
  Checks if memory usage is within limits.
  """
  @spec check_memory_usage() :: safety_result()
  def check_memory_usage do
    memory_info = :erlang.memory()
    total_memory = Keyword.get(memory_info, :total, 0)

    if total_memory > @max_memory_bytes do
      {:error, :memory_limit_exceeded}
    else
      {:ok, :safe}
    end
  end

  @doc """
  Checks ethical constraints from Level 8 evaluation.
  """
  @spec check_ethical_constraints(non_neg_integer() | :infinity, EpistemicState.t(), map()) ::
          safety_result()
  def check_ethical_constraints(_level, epistemic_state, context) do
    # Check if ethical evaluation has been performed
    case Map.get(epistemic_state.level_states, 8) do
      %{output: output} ->
        ethical_score = Map.get(output, :ethical_score, 1.0)
        has_violations = Map.get(output, :has_violations, false)

        cond do
          has_violations ->
            {:error, :ethical_violation}

          ethical_score < 0.3 ->
            {:error, :ethical_violation}

          true ->
            {:ok, :safe}
        end

      nil ->
        # No ethical evaluation yet - check context for immediate concerns
        check_context_ethics(context)
    end
  end

  @doc """
  Checks stability requirements.
  """
  @spec check_stability_requirements(EpistemicState.t()) :: safety_result()
  def check_stability_requirements(epistemic_state) do
    # Check for runaway contradictions
    contradiction_ratio =
      if map_size(epistemic_state.beliefs) > 0 do
        length(epistemic_state.contradictions) / map_size(epistemic_state.beliefs)
      else
        0.0
      end

    cond do
      contradiction_ratio > 0.8 ->
        {:error, :stability_violation}

      epistemic_state.attractor_class == :chaotic and epistemic_state.stability_score < 0.2 ->
        {:error, :stability_violation}

      true ->
        {:ok, :safe}
    end
  end

  @doc """
  Emergency shutdown - triggers immediate halt of processing.
  """
  @spec emergency_shutdown(term()) :: :ok
  def emergency_shutdown(reason) do
    # Log the emergency shutdown
    require Logger
    Logger.error("NABLA Emergency Shutdown: #{inspect(reason)}")

    # In a real implementation, this would:
    # 1. Signal all active processes to halt
    # 2. Save current state for analysis
    # 3. Notify monitoring systems

    :ok
  end

  @doc """
  Validates that processing can safely begin.
  """
  @spec validate_pre_processing(term(), map()) :: safety_result()
  def validate_pre_processing(input, context) do
    checks = [
      validate_input_format(input),
      validate_context_requirements(context),
      check_memory_usage()
    ]

    case Enum.find(checks, &match?({:error, _}, &1)) do
      nil -> {:ok, :safe}
      error -> error
    end
  end

  @doc """
  Returns current safety metrics.
  """
  @spec safety_metrics() :: map()
  def safety_metrics do
    memory_info = :erlang.memory()
    scheduler_info = :erlang.statistics(:scheduler_wall_time)

    %{
      memory_usage_bytes: Keyword.get(memory_info, :total, 0),
      memory_limit_bytes: @max_memory_bytes,
      memory_usage_percent:
        Float.round(Keyword.get(memory_info, :total, 0) / @max_memory_bytes * 100, 2),
      scheduler_utilization: calculate_scheduler_utilization(scheduler_info),
      max_recursion_depth: @max_recursion_depth,
      max_execution_time_ms: @max_execution_time_ms
    }
  end

  # Private functions

  defp check_context_ethics(context) do
    # Check for any immediately concerning patterns in context
    forbidden_intents = [:harm, :deception, :manipulation, :exploitation]

    intent = Map.get(context, :intent)

    if intent in forbidden_intents do
      {:error, :ethical_violation}
    else
      {:ok, :safe}
    end
  end

  defp validate_input_format(input) do
    cond do
      is_nil(input) ->
        {:error, {:custom, :nil_input}}

      is_binary(input) and byte_size(input) > 10_000_000 ->
        {:error, {:custom, :input_too_large}}

      true ->
        {:ok, :safe}
    end
  end

  defp validate_context_requirements(context) do
    required_keys = []

    missing_keys =
      Enum.filter(required_keys, fn key ->
        not Map.has_key?(context, key)
      end)

    if Enum.empty?(missing_keys) do
      {:ok, :safe}
    else
      {:error, {:custom, {:missing_context_keys, missing_keys}}}
    end
  end

  defp calculate_scheduler_utilization(nil), do: 0.0

  defp calculate_scheduler_utilization(scheduler_info) when is_list(scheduler_info) do
    total_active =
      scheduler_info
      |> Enum.map(fn {_, active, _total} -> active end)
      |> Enum.sum()

    total_time =
      scheduler_info
      |> Enum.map(fn {_, _active, total} -> total end)
      |> Enum.sum()

    if total_time > 0 do
      Float.round(total_active / total_time * 100, 2)
    else
      0.0
    end
  end

  defp calculate_scheduler_utilization(_), do: 0.0
end
