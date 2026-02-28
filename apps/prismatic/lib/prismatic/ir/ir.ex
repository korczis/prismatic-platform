defmodule Prismatic.IR do
  @moduledoc """
  Intermediate Representation (IR) module with canonical normalization and validation.

  This module provides deterministic IR normalization and validation for the orchestration
  pipeline, ensuring reproducible IR execution across sessions and enabling replay capabilities.

  ## Features

  - **Canonical Normalization** - Deterministic UUID generation from content hash
  - **Structural Validation** - DAG validation, dependency checking, schema validation
  - **Checksum Generation** - SHA256 checksums for replay verification
  - **Deterministic Ordering** - Task ordering by dependency graph
  - **Telemetry Integration** - Performance monitoring and event tracking

  ## IR Structure

  Normalized IR contains:

  - `case_id` - Deterministic UUID from content hash (reproducible)
  - `session_id` - Preserved from input or generated
  - `entities` - List of `%{type: atom(), value: term(), id: String.t()}`
  - `tasks` - Topologically sorted by dependencies
  - `hypotheses` - Investigation goals (preserved)
  - `invariants` - Constraints and rules (preserved)
  - `normalized_at` - DateTime truncated to seconds (determinism)
  - `checksum` - SHA256 hash of canonical content

  ## Example

      # Normalize raw IR input
      {:ok, normalized} = IR.normalize(%{
        identifier: "test@example.com",
        identifier_type: :email,
        session_id: "session-123"
      })

      # Validate normalized IR
      {:ok, validated} = IR.validate(normalized)

      # Generate checksum
      checksum = IR.canonical_checksum(normalized)

      # Convert to compilable format
      compilable = IR.to_compilable(validated)

  ## Determinism Guarantees

  - UUIDs generated from SHA256 content hash (not random)
  - Tasks sorted topologically by dependencies (consistent order)
  - Timestamps truncated to seconds (no microsecond drift)
  - Checksums reproducible for same input

  """

  require Logger
  import Bitwise

  alias Prismatic.Orchestration.Canonical.IRCase

  # Type definitions

  @typedoc "Entity with deterministic ID"
  @type entity :: %{type: atom(), value: term(), id: String.t()}

  @typedoc "Task with dependencies"
  @type task :: %{
          id: String.t(),
          type: atom(),
          operation: atom(),
          dependencies: [String.t()]
        }

  @typedoc "Normalized IR with checksum"
  @type normalized_ir :: %{
          case_id: String.t(),
          session_id: String.t(),
          entities: [entity()],
          tasks: [task()],
          hypotheses: [String.t()],
          invariants: map(),
          normalized_at: DateTime.t(),
          checksum: String.t()
        }

  @typedoc "Validation error"
  @type validation_error :: %{
          field: atom(),
          message: String.t(),
          value: term()
        }

  # Public API

  @doc """
  Normalize IR to canonical shape.

  Converts raw IR input (map or IRCase struct) into canonical normalized structure
  with deterministic UUIDs, sorted tasks, and content checksums.

  ## Parameters

    * `ir` - Raw IR input (map or IRCase struct)

  ## Returns

    * `{:ok, normalized_ir()}` - Success with normalized IR
    * `{:error, term()}` - Normalization error

  ## Examples

      # From map
      {:ok, normalized} = IR.normalize(%{
        identifier: "test@example.com",
        identifier_type: :email,
        session_id: "session-123"
      })

      # From IRCase struct
      {:ok, ir_case} = IRCase.from_input(raw_input, "session-123")
      {:ok, normalized} = IR.normalize(ir_case)

  ## Determinism

  - `case_id` generated from SHA256 hash of canonical content
  - `entities` have deterministic IDs from content hash
  - `tasks` sorted topologically by dependencies
  - `normalized_at` truncated to seconds (no microsecond drift)
  - `checksum` reproducible for same input

  """
  @spec normalize(map() | IRCase.t()) :: {:ok, normalized_ir()} | {:error, term()}
  def normalize(ir) do
    start_time = System.monotonic_time(:millisecond)

    :telemetry.execute(
      [:prismatic, :ir, :normalize, :start],
      %{system_time: System.system_time()},
      %{ir_type: ir_type(ir)}
    )

    try do
      result = do_normalize(ir)

      duration = System.monotonic_time(:millisecond) - start_time

      :telemetry.execute(
        [:prismatic, :ir, :normalize, :stop],
        %{duration: duration},
        %{ir_type: ir_type(ir), status: :ok}
      )

      result
    rescue
      error ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic, :ir, :normalize, :stop],
          %{duration: duration},
          %{ir_type: ir_type(ir), status: :error, error: inspect(error)}
        )

        {:error, {:normalization_failed, error}}
    end
  end

  @doc """
  Validate normalized IR.

  Performs comprehensive validation including:
  - UUID format validation
  - Entity structure validation
  - Task dependency validation (no cycles, all references exist)
  - DAG validation
  - Schema validation

  ## Parameters

    * `ir` - Normalized IR to validate

  ## Returns

    * `{:ok, normalized_ir()}` - Validation passed
    * `{:error, [validation_error()]}` - Validation errors

  ## Examples

      {:ok, normalized} = IR.normalize(input)
      {:ok, validated} = IR.validate(normalized)

      # Multiple validation errors
      {:error, errors} = IR.validate(invalid_ir)
      # => [
      #   %{field: :case_id, message: "invalid UUID format", value: "bad-uuid"},
      #   %{field: :tasks, message: "circular dependency detected", value: ["task-1", "task-2"]}
      # ]

  """
  @spec validate(normalized_ir()) :: {:ok, normalized_ir()} | {:error, [validation_error()]}
  def validate(ir) do
    start_time = System.monotonic_time(:millisecond)

    :telemetry.execute(
      [:prismatic, :ir, :validate, :start],
      %{system_time: System.system_time()},
      %{}
    )

    try do
      errors =
        []
        |> validate_case_id(ir)
        |> validate_entities(ir)
        |> validate_tasks(ir)
        |> validate_hypotheses(ir)
        |> validate_invariants(ir)

      duration = System.monotonic_time(:millisecond) - start_time

      case errors do
        [] ->
          :telemetry.execute(
            [:prismatic, :ir, :validate, :stop],
            %{duration: duration},
            %{status: :ok, error_count: 0}
          )

          {:ok, ir}

        [_ | _] ->
          :telemetry.execute(
            [:prismatic, :ir, :validate, :stop],
            %{duration: duration},
            %{status: :error, error_count: length(errors)}
          )

          {:error, errors}
      end
    rescue
      error ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic, :ir, :validate, :stop],
          %{duration: duration},
          %{status: :exception, error: inspect(error)}
        )

        {:error, [%{field: :validation, message: "validation exception", value: error}]}
    end
  end

  @doc """
  Generate deterministic checksum for IR.

  Creates SHA256 hash of canonical IR content for replay verification.
  Same input always produces same checksum.

  ## Parameters

    * `ir` - Normalized IR

  ## Returns

  String - SHA256 checksum (hex encoded)

  ## Examples

      checksum = IR.canonical_checksum(normalized_ir)
      # => "a3b5c7d9e1f2..."

      # Same input produces same checksum
      checksum1 = IR.canonical_checksum(ir)
      checksum2 = IR.canonical_checksum(ir)
      assert checksum1 == checksum2

  """
  @spec canonical_checksum(normalized_ir()) :: String.t()
  def canonical_checksum(ir) do
    # Extract canonical content (exclude timestamp and checksum itself)
    canonical_content = %{
      case_id: ir.case_id,
      session_id: ir.session_id,
      entities: ir.entities,
      tasks: ir.tasks,
      hypotheses: ir.hypotheses,
      invariants: ir.invariants
    }

    # Convert to deterministic JSON (sorted keys)
    json = Jason.encode!(canonical_content, maps: :strict)

    # Generate SHA256 hash
    :crypto.hash(:sha256, json)
    |> Base.encode16(case: :lower)
  end

  @doc """
  Convert normalized IR to compilable format.

  Transforms normalized IR into format suitable for PVM compilation.

  ## Parameters

    * `ir` - Normalized IR

  ## Returns

  Map - Compilable IR format

  ## Examples

      {:ok, normalized} = IR.normalize(input)
      {:ok, validated} = IR.validate(normalized)
      compilable = IR.to_compilable(validated)

      # Use with PVM
      {:ok, compiled} = PVM.compile(compilable)

  """
  @spec to_compilable(normalized_ir()) :: map()
  def to_compilable(ir) do
    %{
      case_id: ir.case_id,
      session_id: ir.session_id,
      entities: ir.entities,
      tasks: ir.tasks,
      hypotheses: ir.hypotheses,
      invariants: ir.invariants,
      metadata: %{
        normalized_at: DateTime.to_iso8601(ir.normalized_at),
        checksum: ir.checksum
      }
    }
  end

  # Private implementation

  @spec do_normalize(map() | IRCase.t()) :: {:ok, normalized_ir()} | {:error, term()}
  defp do_normalize(%IRCase{} = ir_case) do
    # Convert IRCase struct to normalized format
    entities = normalize_entities(ir_case.entities)
    tasks = normalize_and_sort_tasks(ir_case.tasks)

    # Generate deterministic case_id from content
    case_id = generate_deterministic_case_id(entities, tasks)

    normalized = %{
      case_id: case_id,
      session_id: ir_case.session_id,
      entities: entities,
      tasks: tasks,
      hypotheses: ir_case.hypotheses || [],
      invariants: ir_case.invariants || %{},
      normalized_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Add checksum
    checksum = canonical_checksum(normalized)
    normalized_with_checksum = Map.put(normalized, :checksum, checksum)

    {:ok, normalized_with_checksum}
  end

  defp do_normalize(ir) when is_map(ir) do
    # Handle raw map input - convert to IRCase first
    session_id = Map.get(ir, :session_id, generate_session_id())

    case IRCase.from_input(ir, session_id) do
      {:ok, ir_case} -> do_normalize(ir_case)
      {:error, reason} -> {:error, {:ircase_conversion_failed, reason}}
    end
  end

  defp do_normalize(_ir) do
    {:error, :invalid_ir_type}
  end

  @spec normalize_entities([IRCase.entity()]) :: [entity()]
  defp normalize_entities(entities) when is_list(entities) do
    Enum.map(entities, fn entity ->
      # Add deterministic ID based on entity content
      entity_id = generate_entity_id(entity)

      entity
      |> Map.put(:id, entity_id)
    end)
  end

  defp normalize_entities(_), do: []

  @spec normalize_and_sort_tasks([IRCase.task()]) :: [task()]
  defp normalize_and_sort_tasks(tasks) when is_list(tasks) do
    # Ensure all tasks have dependencies field
    tasks_with_deps =
      Enum.map(tasks, fn task ->
        Map.put_new(task, :dependencies, [])
      end)

    # Topological sort by dependencies for deterministic ordering
    topological_sort(tasks_with_deps)
  end

  defp normalize_and_sort_tasks(_), do: []

  @spec topological_sort([task()]) :: [task()]
  defp topological_sort(tasks) do
    # Build dependency graph
    graph = build_dependency_graph(tasks)

    # Kahn's algorithm for topological sort
    sorted = kahn_sort(graph, tasks)

    sorted
  end

  @spec build_dependency_graph([task()]) :: %{String.t() => [String.t()]}
  defp build_dependency_graph(tasks) do
    Enum.reduce(tasks, %{}, fn task, acc ->
      # Handle malformed tasks gracefully
      task_id = Map.get(task, :id)
      deps = Map.get(task, :dependencies, [])

      if task_id do
        Map.put(acc, task_id, deps)
      else
        acc
      end
    end)
  end

  @spec kahn_sort(%{String.t() => [String.t()]}, [task()]) :: [task()]
  defp kahn_sort(graph, tasks) do
    # Find nodes with no incoming edges
    task_ids = Enum.map(tasks, & &1.id)
    no_incoming = find_nodes_with_no_incoming(graph, task_ids)

    # Build task lookup map
    task_map = Map.new(tasks, fn task -> {task.id, task} end)

    # Perform sort
    do_kahn_sort(graph, no_incoming, [], task_map)
  end

  @spec do_kahn_sort(
          %{String.t() => [String.t()]},
          [String.t()],
          [task()],
          %{String.t() => task()}
        ) :: [task()]
  defp do_kahn_sort(_graph, [], sorted, _task_map), do: Enum.reverse(sorted)

  defp do_kahn_sort(graph, [node | rest], sorted, task_map) do
    task = Map.get(task_map, node)
    new_sorted = [task | sorted]

    # Remove edges from this node
    dependents = find_dependents(graph, node)
    new_graph = remove_node_edges(graph, node)

    # Find new nodes with no incoming edges
    new_no_incoming = find_newly_free_nodes(new_graph, dependents, rest)

    do_kahn_sort(new_graph, new_no_incoming, new_sorted, task_map)
  end

  @spec find_nodes_with_no_incoming(%{String.t() => [String.t()]}, [String.t()]) :: [String.t()]
  defp find_nodes_with_no_incoming(graph, all_nodes) do
    Enum.filter(all_nodes, fn node ->
      deps = Map.get(graph, node, [])
      Enum.empty?(deps)
    end)
  end

  @spec find_dependents(%{String.t() => [String.t()]}, String.t()) :: [String.t()]
  defp find_dependents(graph, node) do
    graph
    |> Enum.filter(fn {_k, deps} -> node in deps end)
    |> Enum.map(fn {k, _deps} -> k end)
  end

  @spec remove_node_edges(%{String.t() => [String.t()]}, String.t()) :: %{
          String.t() => [String.t()]
        }
  defp remove_node_edges(graph, node) do
    graph
    |> Enum.map(fn {k, deps} ->
      {k, Enum.reject(deps, &(&1 == node))}
    end)
    |> Map.new()
  end

  @spec find_newly_free_nodes(%{String.t() => [String.t()]}, [String.t()], [String.t()]) :: [
          String.t()
        ]
  defp find_newly_free_nodes(graph, candidates, current_queue) do
    new_free =
      Enum.filter(candidates, fn candidate ->
        deps = Map.get(graph, candidate, [])
        Enum.empty?(deps) and candidate not in current_queue
      end)

    current_queue ++ new_free
  end

  @spec generate_deterministic_case_id([entity()], [task()]) :: String.t()
  defp generate_deterministic_case_id(entities, tasks) do
    # Generate UUID from SHA256 hash of entities and tasks
    content = %{entities: entities, tasks: tasks}
    json = Jason.encode!(content, maps: :strict)
    hash = :crypto.hash(:sha256, json)

    # Convert hash to UUID v5 format (deterministic)
    # UUID format: xxxxxxxx-xxxx-5xxx-yxxx-xxxxxxxxxxxx
    # Take first 16 bytes of SHA256 hash
    <<time_low::32, time_mid::16, time_hi_and_version::16, clock_seq_and_reserved::16, node::48,
      _rest::binary>> = hash

    # Set version to 5 (name-based SHA-1) and variant to RFC 4122
    time_hi_and_version_masked = (time_hi_and_version &&& 0x0FFF) ||| 0x5000
    clock_seq_and_reserved_masked = (clock_seq_and_reserved &&& 0x3FFF) ||| 0x8000

    # Format as UUID string
    uuid =
      [
        String.downcase(Integer.to_string(time_low, 16) |> String.pad_leading(8, "0")),
        String.downcase(Integer.to_string(time_mid, 16) |> String.pad_leading(4, "0")),
        String.downcase(
          Integer.to_string(time_hi_and_version_masked, 16)
          |> String.pad_leading(4, "0")
        ),
        String.downcase(
          Integer.to_string(clock_seq_and_reserved_masked, 16)
          |> String.pad_leading(4, "0")
        ),
        String.downcase(Integer.to_string(node, 16) |> String.pad_leading(12, "0"))
      ]
      |> Enum.join("-")

    "ir-case-" <> uuid
  end

  @spec generate_entity_id(entity()) :: String.t()
  defp generate_entity_id(entity) do
    # Generate deterministic ID from entity content
    content = "#{entity.type}:#{entity.value}"
    hash = :crypto.hash(:sha256, content)
    Base.encode16(hash, case: :lower) |> String.slice(0..15)
  end

  @spec generate_session_id() :: String.t()
  defp generate_session_id do
    "session-" <> Ecto.UUID.generate()
  end

  # Validation helpers

  @spec validate_case_id([validation_error()], normalized_ir()) :: [validation_error()]
  defp validate_case_id(errors, ir) do
    case_id = Map.get(ir, :case_id)

    cond do
      is_nil(case_id) ->
        [
          %{field: :case_id, message: "case_id is required", value: nil}
          | errors
        ]

      not is_binary(case_id) ->
        [
          %{field: :case_id, message: "case_id must be a string", value: case_id}
          | errors
        ]

      not valid_uuid_format?(case_id) ->
        [
          %{field: :case_id, message: "invalid UUID format", value: case_id}
          | errors
        ]

      true ->
        errors
    end
  end

  @spec validate_entities([validation_error()], normalized_ir()) :: [validation_error()]
  defp validate_entities(errors, ir) do
    entities = Map.get(ir, :entities, [])

    cond do
      not is_list(entities) ->
        [
          %{field: :entities, message: "entities must be a list", value: entities}
          | errors
        ]

      Enum.empty?(entities) ->
        [
          %{field: :entities, message: "entities must be non-empty", value: []}
          | errors
        ]

      true ->
        # Validate each entity structure
        entity_errors =
          entities
          |> Enum.with_index()
          |> Enum.flat_map(fn {entity, index} ->
            validate_entity_structure(entity, index)
          end)

        entity_errors ++ errors
    end
  end

  @spec validate_entity_structure(entity(), non_neg_integer()) :: [validation_error()]
  defp validate_entity_structure(entity, index) do
    errors = []

    errors =
      if not Map.has_key?(entity, :type) do
        [
          %{
            field: :entities,
            message: "entity at index #{index} missing :type",
            value: entity
          }
          | errors
        ]
      else
        errors
      end

    errors =
      if not Map.has_key?(entity, :value) do
        [
          %{
            field: :entities,
            message: "entity at index #{index} missing :value",
            value: entity
          }
          | errors
        ]
      else
        errors
      end

    errors =
      if not Map.has_key?(entity, :id) do
        [
          %{
            field: :entities,
            message: "entity at index #{index} missing :id",
            value: entity
          }
          | errors
        ]
      else
        errors
      end

    errors
  end

  @spec validate_tasks([validation_error()], normalized_ir()) :: [validation_error()]
  defp validate_tasks(errors, ir) do
    tasks = Map.get(ir, :tasks, [])

    cond do
      not is_list(tasks) ->
        [
          %{field: :tasks, message: "tasks must be a list", value: tasks}
          | errors
        ]

      true ->
        # Validate task structure and dependencies
        task_errors = validate_task_structures(tasks) ++ validate_task_dag(tasks)
        task_errors ++ errors
    end
  end

  @spec validate_task_structures([task()]) :: [validation_error()]
  defp validate_task_structures(tasks) do
    tasks
    |> Enum.with_index()
    |> Enum.flat_map(fn {task, index} ->
      errors = []

      errors =
        if not Map.has_key?(task, :id) do
          [
            %{field: :tasks, message: "task at index #{index} missing :id", value: task}
            | errors
          ]
        else
          errors
        end

      errors =
        if not Map.has_key?(task, :type) do
          [
            %{field: :tasks, message: "task at index #{index} missing :type", value: task}
            | errors
          ]
        else
          errors
        end

      errors =
        if not Map.has_key?(task, :operation) do
          [
            %{field: :tasks, message: "task at index #{index} missing :operation", value: task}
            | errors
          ]
        else
          errors
        end

      errors
    end)
  end

  @spec validate_task_dag([task()]) :: [validation_error()]
  defp validate_task_dag(tasks) do
    # Only validate DAG if all tasks have required fields
    # (basic structure validation happens in validate_task_structures)
    all_tasks_have_ids = Enum.all?(tasks, &Map.has_key?(&1, :id))

    if not all_tasks_have_ids do
      # Skip DAG validation if tasks don't have IDs yet
      # (will be caught by validate_task_structures)
      []
    else
      task_ids = MapSet.new(tasks, & &1.id)
      errors = []

      # Check all dependencies exist
      errors =
        tasks
        |> Enum.flat_map(fn task ->
          missing_deps =
            (Map.get(task, :dependencies) || [])
            |> Enum.reject(&MapSet.member?(task_ids, &1))

          if Enum.empty?(missing_deps) do
            []
          else
            [
              %{
                field: :tasks,
                message: "task #{task.id} references non-existent dependencies",
                value: missing_deps
              }
            ]
          end
        end)
        |> Enum.concat(errors)

      # Check for circular dependencies
      case detect_cycles(tasks) do
        [] ->
          errors

        cycles ->
          [
            %{
              field: :tasks,
              message: "circular dependency detected",
              value: cycles
            }
            | errors
          ]
      end
    end
  end

  @spec detect_cycles([task()]) :: [String.t()]
  defp detect_cycles(tasks) do
    graph = build_dependency_graph(tasks)
    visited = MapSet.new()
    rec_stack = MapSet.new()

    tasks
    |> Enum.map(& &1.id)
    |> Enum.reduce_while([], fn task_id, _acc ->
      case detect_cycle_dfs(task_id, graph, visited, rec_stack) do
        {:cycle, cycle} -> {:halt, cycle}
        {:ok, _visited} -> {:cont, []}
      end
    end)
  end

  @spec detect_cycle_dfs(String.t(), map(), MapSet.t(), MapSet.t()) ::
          {:ok, MapSet.t()} | {:cycle, [String.t()]}
  defp detect_cycle_dfs(node, graph, visited, rec_stack) do
    cond do
      MapSet.member?(rec_stack, node) ->
        {:cycle, [node]}

      MapSet.member?(visited, node) ->
        {:ok, visited}

      true ->
        new_visited = MapSet.put(visited, node)
        new_rec_stack = MapSet.put(rec_stack, node)

        deps = Map.get(graph, node, [])

        result =
          Enum.reduce_while(deps, {:ok, new_visited}, fn dep, {:ok, v} ->
            case detect_cycle_dfs(dep, graph, v, new_rec_stack) do
              {:cycle, cycle} -> {:halt, {:cycle, [node | cycle]}}
              {:ok, new_v} -> {:cont, {:ok, new_v}}
            end
          end)

        case result do
          {:cycle, cycle} -> {:cycle, cycle}
          {:ok, final_visited} -> {:ok, final_visited}
        end
    end
  end

  @spec validate_hypotheses([validation_error()], normalized_ir()) :: [validation_error()]
  defp validate_hypotheses(errors, ir) do
    hypotheses = Map.get(ir, :hypotheses, [])

    if is_list(hypotheses) do
      errors
    else
      [
        %{field: :hypotheses, message: "hypotheses must be a list", value: hypotheses}
        | errors
      ]
    end
  end

  @spec validate_invariants([validation_error()], normalized_ir()) :: [validation_error()]
  defp validate_invariants(errors, ir) do
    invariants = Map.get(ir, :invariants, %{})

    if is_map(invariants) do
      errors
    else
      [
        %{field: :invariants, message: "invariants must be a map", value: invariants}
        | errors
      ]
    end
  end

  @spec valid_uuid_format?(String.t()) :: boolean()
  defp valid_uuid_format?(string) do
    # Check if string matches UUID format (with optional prefix)
    uuid_regex = ~r/^(ir-case-)?[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/

    String.match?(string, uuid_regex)
  end

  @spec ir_type(term()) :: String.t()
  defp ir_type(%IRCase{}), do: "IRCase"
  defp ir_type(%{}), do: "map"
  defp ir_type(_), do: "unknown"
end
