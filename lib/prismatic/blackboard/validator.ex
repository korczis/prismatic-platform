defmodule Prismatic.Blackboard.Validator do
  @moduledoc """
  Validation and cycle detection for Blackboard operations.

  This module provides comprehensive validation for frames, activations,
  and system state to ensure consistency and prevent harmful operations
  like infinite activation cycles or invalid data structures.

  ## Validation Types

  - **Schema validation**: Type checking and structure validation
  - **Cycle detection**: Preventing infinite activation loops
  - **Safety checks**: Resource limits and dangerous patterns
  - **Consistency checks**: Cross-frame relationships and invariants

  ## Usage

      # Validate a frame
      frame = Prismatic.Blackboard.Types.Frame.new("f1", :raw, :input, %{})
      :ok = Prismatic.Blackboard.Validator.validate_frame(frame)

      # Check for activation cycles
      activations = [activation1, activation2, activation3]
      :ok = Prismatic.Blackboard.Validator.check_cycles(activations)

      # Validate system safety
      :ok = Prismatic.Blackboard.Validator.validate_safety(store)

  ## Configuration

      config :prismatic, Prismatic.Blackboard.Validator,
        max_frame_size_bytes: 1_000_000,
        max_slot_depth: 10,
        max_activation_chain: 50,
        cycle_detection_enabled: true

  """

  alias Prismatic.Blackboard.Types.{Frame, Activation}

  require Logger

  @type validation_error :: {:error, {atom(), String.t()}}

  @default_config %{
    max_frame_size_bytes: 1_000_000,
    max_slot_depth: 10,
    max_activation_chain: 50,
    cycle_detection_enabled: true,
    max_frame_id_length: 255,
    max_slot_count: 100,
    forbidden_slot_keys: [:__internal__, :__system__],
    required_frame_fields: [:id, :level, :type, :slots]
  }

  @doc """
  Validates a frame structure and content.

  Performs comprehensive validation including:
  - Required field presence
  - Type constraints
  - Size limits
  - Slot validation
  - Security checks

  ## Examples

      iex> frame = Prismatic.Blackboard.Types.Frame.new("f1", :raw, :input, %{text: "Hello"})
      iex> Prismatic.Blackboard.Validator.validate_frame(frame)
      :ok

      iex> invalid_frame = %{id: "f1", level: :invalid}
      iex> Prismatic.Blackboard.Validator.validate_frame(invalid_frame)
      {:error, {:invalid_frame_structure, "Missing required fields"}}

  """
  @spec validate_frame(Frame.t() | map()) :: :ok | validation_error()
  def validate_frame(%Frame{} = frame) do
    config = get_config()

    with :ok <- validate_frame_structure(frame, config),
         :ok <- validate_frame_size(frame, config),
         :ok <- validate_slots(frame.slots, config),
         :ok <- validate_frame_security(frame, config) do
      :ok
    end
  end

  def validate_frame(invalid_frame) do
    {:error, {:invalid_frame_structure, "Not a valid Frame struct: #{inspect(invalid_frame)}"}}
  end

  @doc """
  Validates an activation structure and constraints.

  ## Examples

      iex> activation = Prismatic.Blackboard.Types.Activation.new("act-1", :test_ks, ["f1"], 100)
      iex> Prismatic.Blackboard.Validator.validate_activation(activation)
      :ok

  """
  @spec validate_activation(Activation.t()) :: :ok | validation_error()
  def validate_activation(%Activation{} = activation) do
    config = get_config()

    with :ok <- validate_activation_structure(activation),
         :ok <- validate_activation_budgets(activation),
         :ok <- validate_activation_limits(activation, config) do
      :ok
    end
  end

  @doc """
  Detects cycles in activation chains that could cause infinite loops.

  Uses graph analysis to identify circular dependencies between Knowledge
  Sources and their activation patterns.

  ## Examples

      iex> activations = [
      ...>   %Activation{id: "a1", ks_id: :ks1, frame_refs: ["f1"]},
      ...>   %Activation{id: "a2", ks_id: :ks2, frame_refs: ["f2"]}
      ...> ]
      iex> Prismatic.Blackboard.Validator.check_cycles(activations)
      :ok

  """
  @spec check_cycles([Activation.t()]) :: :ok | validation_error()
  def check_cycles(activations) when is_list(activations) do
    config = get_config()

    if config.cycle_detection_enabled do
      case detect_activation_cycles(activations) do
        [] -> :ok
        cycles -> {:error, {:activation_cycles_detected, format_cycles(cycles)}}
      end
    else
      :ok
    end
  end

  @doc """
  Validates system safety constraints and resource limits.

  Checks for potentially dangerous conditions like:
  - Excessive frame counts
  - Memory usage patterns
  - Runaway activations
  - Resource exhaustion

  ## Examples

      iex> store = Prismatic.Blackboard.Store.adapter()
      iex> Prismatic.Blackboard.Validator.validate_safety(store)
      :ok

  """
  @spec validate_safety(term()) :: :ok | validation_error()
  def validate_safety(store) do
    config = get_config()

    with :ok <- check_frame_count_limits(store, config),
         :ok <- check_activation_chain_length(store, config),
         :ok <- check_resource_usage(store, config) do
      :ok
    end
  end

  @doc """
  Validates slot structure and content for security and consistency.

  ## Examples

      iex> slots = %{text: "Hello", number: 42, list: [1, 2, 3]}
      iex> Prismatic.Blackboard.Validator.validate_slots(slots)
      :ok

      iex> deep_slots = %{level1: %{level2: %{level3: %{level4: %{level5: "too deep"}}}}}
      iex> Prismatic.Blackboard.Validator.validate_slots(deep_slots)
      {:error, {:slot_validation_failed, "Slot nesting too deep"}}

  """
  @spec validate_slots(map()) :: :ok | validation_error()
  def validate_slots(slots) when is_map(slots) do
    config = get_config()
    validate_slots(slots, config)
  end

  @doc """
  Validates Knowledge Source preconditions for safety and correctness.

  ## Examples

      iex> preconditions = {:frame_exists, level: :raw, type: :input}
      iex> Prismatic.Blackboard.Validator.validate_preconditions(preconditions)
      :ok

  """
  @spec validate_preconditions(term()) :: :ok | validation_error()
  def validate_preconditions(preconditions) do
    case validate_precondition_structure(preconditions) do
      :ok -> check_precondition_safety(preconditions)
      error -> error
    end
  end

  # Private validation functions

  defp validate_frame_structure(%Frame{} = frame, config) do
    required_fields = config.required_frame_fields

    missing_fields = Enum.filter(required_fields, fn field ->
      case Map.get(frame, field) do
        nil -> true
        "" when field == :id -> true
        _ -> false
      end
    end)

    case missing_fields do
      [] -> validate_frame_field_types(frame)
      missing -> {:error, {:invalid_frame_structure, "Missing required fields: #{inspect(missing)}"}}
    end
  end

  defp validate_frame_field_types(%Frame{} = frame) do
    with :ok <- validate_frame_id(frame.id),
         :ok <- validate_frame_level(frame.level),
         :ok <- validate_frame_type(frame.type),
         :ok <- validate_frame_tags(frame.tags) do
      :ok
    end
  end

  defp validate_frame_id(id) when is_binary(id) and byte_size(id) > 0 do
    config = get_config()

    if byte_size(id) <= config.max_frame_id_length do
      # Check for safe characters
      if String.match?(id, ~r/^[a-zA-Z0-9._-]+$/) do
        :ok
      else
        {:error, {:invalid_frame_id, "Frame ID contains unsafe characters"}}
      end
    else
      {:error, {:invalid_frame_id, "Frame ID too long"}}
    end
  end

  defp validate_frame_id(_) do
    {:error, {:invalid_frame_id, "Frame ID must be a non-empty string"}}
  end

  defp validate_frame_level(level) when level in [:raw, :features, :hypotheses, :plans, :evaluations, :decisions] do
    :ok
  end

  defp validate_frame_level(level) do
    {:error, {:invalid_frame_level, "Invalid level: #{inspect(level)}"}}
  end

  defp validate_frame_type(type) when is_atom(type) do
    # Additional type validation could be added here
    :ok
  end

  defp validate_frame_type(type) do
    {:error, {:invalid_frame_type, "Frame type must be an atom, got: #{inspect(type)}"}}
  end

  defp validate_frame_tags(tags) when is_list(tags) do
    invalid_tags = Enum.reject(tags, &is_atom/1)

    case invalid_tags do
      [] -> :ok
      invalid -> {:error, {:invalid_frame_tags, "Non-atom tags: #{inspect(invalid)}"}}
    end
  end

  defp validate_frame_tags(tags) do
    {:error, {:invalid_frame_tags, "Tags must be a list, got: #{inspect(tags)}"}}
  end

  defp validate_frame_size(frame, config) do
    serialized_size = frame |> :erlang.term_to_binary() |> byte_size()

    if serialized_size <= config.max_frame_size_bytes do
      :ok
    else
      {:error, {:frame_too_large, "Frame size #{serialized_size} exceeds limit #{config.max_frame_size_bytes}"}}
    end
  end

  defp validate_slots(slots, config) when is_map(slots) do
    with :ok <- validate_slot_count(slots, config),
         :ok <- validate_slot_keys(slots, config),
         :ok <- validate_slot_depth(slots, config, 0) do
      :ok
    end
  end

  defp validate_slot_count(slots, config) do
    count = map_size(slots)

    if count <= config.max_slot_count do
      :ok
    else
      {:error, {:too_many_slots, "Slot count #{count} exceeds limit #{config.max_slot_count}"}}
    end
  end

  defp validate_slot_keys(slots, config) do
    forbidden_keys = Map.keys(slots) |> Enum.filter(&(&1 in config.forbidden_slot_keys))

    case forbidden_keys do
      [] -> :ok
      keys -> {:error, {:forbidden_slot_keys, "Forbidden keys: #{inspect(keys)}"}}
    end
  end

  defp validate_slot_depth(value, config, current_depth) when is_map(value) do
    if current_depth >= config.max_slot_depth do
      {:error, {:slot_validation_failed, "Slot nesting too deep"}}
    else
      Enum.reduce_while(value, :ok, fn {_key, nested_value}, _acc ->
        case validate_slot_depth(nested_value, config, current_depth + 1) do
          :ok -> {:cont, :ok}
          error -> {:halt, error}
        end
      end)
    end
  end

  defp validate_slot_depth(value, config, current_depth) when is_list(value) do
    if current_depth >= config.max_slot_depth do
      {:error, {:slot_validation_failed, "Slot nesting too deep"}}
    else
      Enum.reduce_while(value, :ok, fn item, _acc ->
        case validate_slot_depth(item, config, current_depth + 1) do
          :ok -> {:cont, :ok}
          error -> {:halt, error}
        end
      end)
    end
  end

  defp validate_slot_depth(_value, _config, _depth) do
    :ok
  end

  defp validate_frame_security(%Frame{} = frame, _config) do
    # Check for potentially dangerous slot values
    case check_dangerous_slots(frame.slots) do
      [] -> :ok
      dangerous -> {:error, {:security_violation, "Dangerous slot content: #{inspect(dangerous)}"}}
    end
  end

  defp check_dangerous_slots(slots) when is_map(slots) do
    Enum.flat_map(slots, fn {key, value} ->
      case check_dangerous_value(key, value) do
        :ok -> []
        {:error, reason} -> [{key, reason}]
      end
    end)
  end

  defp check_dangerous_value(_key, value) when is_binary(value) do
    # Check for script injection patterns
    dangerous_patterns = [
      ~r/<script/i,
      ~r/javascript:/i,
      ~r/on\w+\s*=/i
    ]

    if Enum.any?(dangerous_patterns, &String.match?(value, &1)) do
      {:error, :potential_script_injection}
    else
      :ok
    end
  end

  defp check_dangerous_value(_key, value) when is_map(value) do
    case check_dangerous_slots(value) do
      [] -> :ok
      dangerous -> {:error, {:nested_dangerous_content, dangerous}}
    end
  end

  defp check_dangerous_value(_key, _value) do
    :ok
  end

  defp validate_activation_structure(%Activation{} = activation) do
    required_fields = [:id, :ks_id, :frame_refs, :salience]

    missing_fields = Enum.filter(required_fields, fn field ->
      Map.get(activation, field) |> is_nil()
    end)

    case missing_fields do
      [] -> :ok
      missing -> {:error, {:invalid_activation_structure, "Missing fields: #{inspect(missing)}"}}
    end
  end

  defp validate_activation_budgets(%Activation{budgets: budgets}) do
    valid_budget_keys = [:time_ms, :tokens, :cost_cents]

    invalid_keys = Map.keys(budgets) -- valid_budget_keys

    case invalid_keys do
      [] -> validate_budget_values(budgets)
      invalid -> {:error, {:invalid_budget_keys, "Invalid keys: #{inspect(invalid)}"}}
    end
  end

  defp validate_budget_values(budgets) do
    invalid_values = Enum.filter(budgets, fn {_key, value} ->
      not (is_integer(value) and value > 0) and value != :unlimited
    end)

    case invalid_values do
      [] -> :ok
      invalid -> {:error, {:invalid_budget_values, "Invalid values: #{inspect(invalid)}"}}
    end
  end

  defp validate_activation_limits(%Activation{attempt: attempt}, config) do
    max_attempts = Map.get(config, :max_attempts, 5)

    if attempt <= max_attempts do
      :ok
    else
      {:error, {:too_many_attempts, "Attempt #{attempt} exceeds limit #{max_attempts}"}}
    end
  end

  defp detect_activation_cycles(activations) do
    # Build dependency graph
    graph = build_dependency_graph(activations)

    # Find strongly connected components
    find_cycles_in_graph(graph)
  end

  defp build_dependency_graph(activations) do
    # For now, simple approach: KS -> frame dependencies
    Enum.reduce(activations, %{}, fn activation, graph ->
      Map.put(graph, activation.ks_id, activation.frame_refs)
    end)
  end

  defp find_cycles_in_graph(graph) do
    # Simplified cycle detection - could use more sophisticated algorithms
    visited = MapSet.new()
    stack = MapSet.new()
    cycles = []

    Enum.reduce(Map.keys(graph), {visited, cycles}, fn node, {v, c} ->
      if MapSet.member?(v, node) do
        {v, c}
      else
        dfs_cycle_detection(graph, node, v, stack, c)
      end
    end)
    |> elem(1)
  end

  defp dfs_cycle_detection(graph, node, visited, stack, cycles) do
    new_visited = MapSet.put(visited, node)
    new_stack = MapSet.put(stack, node)

    neighbors = Map.get(graph, node, [])

    {final_visited, final_cycles} = Enum.reduce(neighbors, {new_visited, cycles}, fn neighbor, {v, c} ->
      cond do
        MapSet.member?(stack, neighbor) ->
          # Found cycle
          {v, [build_cycle_path(stack, node, neighbor) | c]}

        not MapSet.member?(v, neighbor) ->
          dfs_cycle_detection(graph, neighbor, v, new_stack, c)

        true ->
          {v, c}
      end
    end)

    final_stack = MapSet.delete(new_stack, node)
    {final_visited, final_cycles}
  end

  defp build_cycle_path(stack, start_node, end_node) do
    # Simplified cycle path building
    [start_node, end_node]
  end

  defp format_cycles(cycles) do
    cycles
    |> Enum.map(&Enum.join(&1, " -> "))
    |> Enum.join("; ")
  end

  defp check_frame_count_limits(store, config) do
    max_frames = Map.get(config, :max_total_frames, 100_000)

    case Prismatic.Blackboard.Store.get_stats(store) do
      {:ok, %{frame_count: count}} when count > max_frames ->
        {:error, {:frame_count_exceeded, "Frame count #{count} exceeds limit #{max_frames}"}}

      {:ok, _} ->
        :ok

      {:error, reason} ->
        {:error, {:stats_unavailable, reason}}
    end
  end

  defp check_activation_chain_length(store, config) do
    max_chain = config.max_activation_chain

    case Prismatic.Blackboard.Store.list_activations(store, status: :active) do
      {:ok, activations} when length(activations) > max_chain ->
        {:error, {:activation_chain_too_long, "Active chain length #{length(activations)} exceeds limit #{max_chain}"}}

      {:ok, _} ->
        :ok

      {:error, reason} ->
        {:error, {:activation_check_failed, reason}}
    end
  end

  defp check_resource_usage(_store, _config) do
    # Check system resources like memory, CPU
    memory_usage = :erlang.memory(:total)
    max_memory = Application.get_env(:prismatic, :max_memory_bytes, 1_000_000_000)

    if memory_usage > max_memory do
      {:error, {:memory_exceeded, "Memory usage #{memory_usage} exceeds limit #{max_memory}"}}
    else
      :ok
    end
  end

  defp validate_precondition_structure(precondition) do
    case precondition do
      {:frame_exists, filters} when is_list(filters) -> :ok
      {:slot_match, key, _value} when is_atom(key) -> :ok
      {:and, conditions} when is_list(conditions) -> validate_all_preconditions(conditions)
      {:or, conditions} when is_list(conditions) -> validate_all_preconditions(conditions)
      {:not, condition} -> validate_precondition_structure(condition)
      _ -> {:error, {:invalid_precondition, "Unknown precondition format: #{inspect(precondition)}"}}
    end
  end

  defp validate_all_preconditions(conditions) do
    Enum.reduce_while(conditions, :ok, fn condition, _acc ->
      case validate_precondition_structure(condition) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end

  defp check_precondition_safety(precondition) do
    # Check for patterns that could cause excessive computation
    case count_precondition_complexity(precondition) do
      complexity when complexity > 100 ->
        {:error, {:precondition_too_complex, "Complexity #{complexity} exceeds safe limits"}}

      _ ->
        :ok
    end
  end

  defp count_precondition_complexity(precondition) do
    case precondition do
      {:frame_exists, _} -> 1
      {:slot_match, _, _} -> 2
      {:and, conditions} -> Enum.sum(Enum.map(conditions, &count_precondition_complexity/1))
      {:or, conditions} -> Enum.sum(Enum.map(conditions, &count_precondition_complexity/1))
      {:not, condition} -> count_precondition_complexity(condition) + 1
      _ -> 0
    end
  end

  defp get_config do
    Application.get_env(:prismatic, __MODULE__, [])
    |> Enum.into(@default_config)
  end
end