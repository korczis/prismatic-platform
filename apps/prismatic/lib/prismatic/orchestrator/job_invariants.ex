defmodule Prismatic.Orchestrator.JobInvariants do
  @moduledoc """
  Job-specific invariant validations for orchestration pipeline.

  Validates job dependencies, resource constraints, execution state consistency,
  and DAG (Directed Acyclic Graph) properties to ensure jobs execute safely.

  ## Invariants Enforced

  1. **Dependency Acyclicity** - Job dependencies form a DAG (no cycles)
  2. **State Consistency** - Job state transitions follow valid lifecycle
  3. **Resource Constraints** - Jobs respect memory/CPU/time limits
  4. **Execution Safety** - Jobs have valid executors and parameters
  5. **ID Uniqueness** - Job IDs are unique within session scope
  6. **Timestamp Ordering** - Created ≤ Started ≤ Completed

  ## Examples

      # Valid job
      {:ok, _} = JobInvariants.validate(%{
        id: "job-123",
        session_id: "sess-456",
        status: :pending,
        type: :data_collection,
        dependencies: [],
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })

      # Invalid job (circular dependency)
      {:error, violations} = JobInvariants.validate([
        %{id: "job-1", dependencies: ["job-2"]},
        %{id: "job-2", dependencies: ["job-1"]}
      ])

  """

  # Valid job states
  @valid_states [
    :pending,
    :ready,
    :running,
    :suspended,
    :completed,
    :failed,
    :cancelled,
    :retrying
  ]

  # State transition rules (from_state => [allowed_next_states])
  @valid_transitions %{
    :pending => [:ready, :cancelled],
    :ready => [:running, :cancelled],
    :running => [:suspended, :completed, :failed, :cancelled],
    :suspended => [:running, :cancelled],
    # Terminal state
    :completed => [],
    :failed => [:retrying, :cancelled],
    # Terminal state
    :cancelled => [],
    :retrying => [:ready, :cancelled]
  }

  # Valid job types
  @valid_job_types [
    :data_collection,
    :ir_analysis,
    :pvm_execution,
    :artifact_processing,
    :validation,
    :synthesis,
    :orchestration,
    :cleanup
  ]

  # Default resource limits
  @default_resource_limits %{
    max_memory_mb: 512,
    max_cpu_cores: 2,
    # 5 minutes
    max_duration_ms: 300_000,
    max_dependencies: 50
  }

  @doc """
  Validate job data against all job invariants.

  Can validate a single job or list of jobs. For multiple jobs, also validates
  cross-job constraints like dependency acyclicity and ID uniqueness.
  """
  @spec validate(map() | [map()], keyword()) :: :ok | {:error, [map()]}
  def validate(job_data, opts \\ [])

  # Single job validation
  def validate(job_data, opts) when is_map(job_data) do
    validations = [
      &validate_job_structure/2,
      &validate_job_id/2,
      &validate_job_state/2,
      &validate_job_type/2,
      &validate_resource_constraints/2,
      &validate_execution_safety/2,
      &validate_timestamp_ordering/2
    ]

    violations =
      Enum.reduce(validations, [], fn validator, acc ->
        case validator.(job_data, opts) do
          :ok -> acc
          {:error, new_violations} -> acc ++ new_violations
        end
      end)

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  # Multiple jobs validation (includes cross-job constraints)
  def validate(jobs_list, opts) when is_list(jobs_list) do
    # First validate each job individually
    individual_violations =
      Enum.reduce(jobs_list, [], fn job, acc ->
        case validate(job, opts) do
          :ok -> acc
          {:error, violations} -> acc ++ violations
        end
      end)

    # Then validate cross-job constraints
    cross_job_violations =
      [
        validate_id_uniqueness(jobs_list),
        validate_dependency_acyclicity(jobs_list),
        validate_dependency_references(jobs_list)
      ]
      |> Enum.flat_map(fn
        :ok -> []
        {:error, violations} -> violations
      end)

    all_violations = individual_violations ++ cross_job_violations

    case all_violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  def validate(invalid_data, _opts) do
    {:error,
     [
       %{
         type: :invalid_job_data_type,
         severity: :critical,
         description: "Job data must be a map or list of maps",
         context: %{provided_type: type_of(invalid_data)},
         suggested_fix: "Provide a job map or list of job maps"
       }
     ]}
  end

  @doc """
  Validate job state transition from current state to target state.
  """
  @spec validate_state_transition(atom(), atom()) :: :ok | {:error, map()}
  def validate_state_transition(from_state, to_state) do
    allowed_states = Map.get(@valid_transitions, from_state, [])

    if to_state in allowed_states do
      :ok
    else
      {:error,
       %{
         type: :invalid_job_state_transition,
         severity: :high,
         description: "Invalid job state transition from #{from_state} to #{to_state}",
         context: %{
           from_state: from_state,
           to_state: to_state,
           allowed_states: allowed_states
         },
         suggested_fix: "Use one of the allowed next states: #{inspect(allowed_states)}"
       }}
    end
  end

  @doc """
  Detect cycles in job dependency graph using topological sort.
  """
  @spec detect_dependency_cycles([map()]) :: {:ok, [String.t()]} | {:error, [String.t()]}
  def detect_dependency_cycles(jobs) do
    # Build adjacency list: job_id -> [dependent_job_ids]
    adjacency_map = build_adjacency_map(jobs)

    # Attempt topological sort
    case topological_sort(adjacency_map) do
      {:ok, sorted_order} ->
        {:ok, sorted_order}

      {:error, remaining_nodes} ->
        # remaining_nodes are part of cycles
        {:error, remaining_nodes}
    end
  end

  @doc """
  Calculate execution order for jobs respecting dependencies.
  """
  @spec calculate_execution_order([map()]) :: {:ok, [[String.t()]]} | {:error, [String.t()]}
  def calculate_execution_order(jobs) do
    case detect_dependency_cycles(jobs) do
      {:ok, sorted_order} ->
        # Group jobs by execution level (jobs with no dependencies run first, etc.)
        levels = calculate_execution_levels(jobs, sorted_order)
        {:ok, levels}

      {:error, cycles} ->
        {:error, cycles}
    end
  end

  # ============================================================================
  # Private Validation Functions
  # ============================================================================

  defp validate_job_structure(job_data, _opts) do
    required_fields = [:id, :session_id, :status, :type]
    missing_fields = Enum.reject(required_fields, &Map.has_key?(job_data, &1))

    case missing_fields do
      [] ->
        :ok

      missing ->
        {:error,
         [
           %{
             type: :missing_required_job_fields,
             severity: :critical,
             description: "Job missing required fields",
             context: %{
               missing_fields: missing,
               required_fields: required_fields,
               provided_fields: Map.keys(job_data)
             },
             suggested_fix: "Add required fields: #{inspect(missing)}"
           }
         ]}
    end
  end

  defp validate_job_id(%{id: id}, _opts) when is_binary(id) do
    # Job IDs should follow deterministic UUID format: "job-{uuid}"
    case Regex.match?(~r/^job-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/, id) do
      true ->
        :ok

      false ->
        {:error,
         [
           %{
             type: :invalid_job_id_format,
             severity: :high,
             description: "Job ID does not follow required format",
             context: %{
               provided_id: id,
               required_format: "job-{uuid}",
               example: "job-01234567-89ab-cdef-0123-456789abcdef"
             },
             suggested_fix: "Use DeterministicUUID.generate/1 with 'job:' prefix"
           }
         ]}
    end
  end

  defp validate_job_id(job_data, _opts) do
    {:error,
     [
       %{
         type: :missing_job_id,
         severity: :critical,
         description: "Job ID is missing or not a string",
         context: %{
           provided_data: job_data,
           id_field: Map.get(job_data, :id, :missing)
         },
         suggested_fix: "Provide a valid job ID as a string"
       }
     ]}
  end

  defp validate_job_state(%{status: status}, _opts) do
    if status in @valid_states do
      :ok
    else
      {:error,
       [
         %{
           type: :invalid_job_state,
           severity: :high,
           description: "Job has invalid status",
           context: %{
             provided_status: status,
             valid_states: @valid_states
           },
           suggested_fix: "Use one of the valid states: #{inspect(@valid_states)}"
         }
       ]}
    end
  end

  defp validate_job_state(job_data, _opts) do
    {:error,
     [
       %{
         type: :missing_job_status,
         severity: :critical,
         description: "Job status is missing",
         context: %{provided_data: job_data},
         suggested_fix: "Add a 'status' field with one of: #{inspect(@valid_states)}"
       }
     ]}
  end

  defp validate_job_type(%{type: type}, _opts) do
    if type in @valid_job_types do
      :ok
    else
      {:error,
       [
         %{
           type: :invalid_job_type,
           severity: :high,
           description: "Job has invalid type",
           context: %{
             provided_type: type,
             valid_types: @valid_job_types
           },
           suggested_fix: "Use one of the valid types: #{inspect(@valid_job_types)}"
         }
       ]}
    end
  end

  defp validate_job_type(job_data, _opts) do
    {:error,
     [
       %{
         type: :missing_job_type,
         severity: :critical,
         description: "Job type is missing",
         context: %{provided_data: job_data},
         suggested_fix: "Add a 'type' field with one of: #{inspect(@valid_job_types)}"
       }
     ]}
  end

  defp validate_resource_constraints(job_data, opts) do
    resource_limits = Keyword.get(opts, :resource_limits, @default_resource_limits)
    violations = []

    # Check memory constraint
    violations =
      case Map.get(job_data, :memory_limit_mb) do
        nil ->
          violations

        memory when memory > resource_limits.max_memory_mb ->
          [
            %{
              type: :memory_limit_exceeded,
              severity: :medium,
              description: "Job memory limit exceeds maximum",
              context: %{
                requested_memory: memory,
                max_memory: resource_limits.max_memory_mb
              },
              suggested_fix: "Reduce memory limit to #{resource_limits.max_memory_mb}MB or less"
            }
            | violations
          ]

        _ ->
          violations
      end

    # Check CPU constraint
    violations =
      case Map.get(job_data, :cpu_cores) do
        nil ->
          violations

        cores when cores > resource_limits.max_cpu_cores ->
          [
            %{
              type: :cpu_limit_exceeded,
              severity: :medium,
              description: "Job CPU cores exceed maximum",
              context: %{
                requested_cores: cores,
                max_cores: resource_limits.max_cpu_cores
              },
              suggested_fix: "Reduce CPU cores to #{resource_limits.max_cpu_cores} or less"
            }
            | violations
          ]

        _ ->
          violations
      end

    # Check timeout constraint
    violations =
      case Map.get(job_data, :timeout_ms) do
        nil ->
          violations

        timeout when timeout > resource_limits.max_duration_ms ->
          [
            %{
              type: :timeout_exceeded,
              severity: :medium,
              description: "Job timeout exceeds maximum",
              context: %{
                requested_timeout: timeout,
                max_timeout: resource_limits.max_duration_ms
              },
              suggested_fix: "Reduce timeout to #{resource_limits.max_duration_ms}ms or less"
            }
            | violations
          ]

        _ ->
          violations
      end

    # Check dependency count
    dependencies = Map.get(job_data, :dependencies, [])

    violations =
      if length(dependencies) > resource_limits.max_dependencies do
        [
          %{
            type: :too_many_dependencies,
            severity: :medium,
            description: "Job has too many dependencies",
            context: %{
              dependency_count: length(dependencies),
              max_dependencies: resource_limits.max_dependencies
            },
            suggested_fix: "Reduce dependencies to #{resource_limits.max_dependencies} or less"
          }
          | violations
        ]
      else
        violations
      end

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  defp validate_execution_safety(job_data, _opts) do
    violations = []

    # Check for required execution parameters based on job type
    type = Map.get(job_data, :type)

    violations =
      case type do
        :data_collection ->
          validate_data_collection_params(job_data, violations)

        :ir_analysis ->
          validate_ir_analysis_params(job_data, violations)

        :pvm_execution ->
          validate_pvm_execution_params(job_data, violations)

        _ ->
          violations
      end

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  defp validate_data_collection_params(job_data, violations) do
    params = Map.get(job_data, :params, %{})

    if Map.has_key?(params, :source) do
      violations
    else
      [
        %{
          type: :missing_data_source,
          severity: :high,
          description: "Data collection job missing source parameter",
          context: %{params: params},
          suggested_fix: "Add 'source' parameter to job params"
        }
        | violations
      ]
    end
  end

  defp validate_ir_analysis_params(job_data, violations) do
    params = Map.get(job_data, :params, %{})

    if Map.has_key?(params, :ir_graph) do
      violations
    else
      [
        %{
          type: :missing_ir_graph,
          severity: :high,
          description: "IR analysis job missing ir_graph parameter",
          context: %{params: params},
          suggested_fix: "Add 'ir_graph' parameter to job params"
        }
        | violations
      ]
    end
  end

  defp validate_pvm_execution_params(job_data, violations) do
    params = Map.get(job_data, :params, %{})

    if Map.has_key?(params, :program) do
      violations
    else
      [
        %{
          type: :missing_pvm_program,
          severity: :high,
          description: "PVM execution job missing program parameter",
          context: %{params: params},
          suggested_fix: "Add 'program' parameter to job params"
        }
        | violations
      ]
    end
  end

  defp validate_timestamp_ordering(job_data, _opts) do
    created_at = Map.get(job_data, :created_at)
    started_at = Map.get(job_data, :started_at)
    completed_at = Map.get(job_data, :completed_at)

    violations = []

    # Check started_at >= created_at
    violations =
      if not is_nil(created_at) and not is_nil(started_at) do
        case DateTime.compare(started_at, created_at) do
          :lt ->
            [
              %{
                type: :invalid_start_time,
                severity: :high,
                description: "Job started_at is before created_at",
                context: %{
                  created_at: created_at,
                  started_at: started_at
                },
                suggested_fix: "Ensure started_at >= created_at"
              }
              | violations
            ]

          _ ->
            violations
        end
      else
        violations
      end

    # Check completed_at >= started_at
    violations =
      if not is_nil(started_at) and not is_nil(completed_at) do
        case DateTime.compare(completed_at, started_at) do
          :lt ->
            [
              %{
                type: :invalid_completion_time,
                severity: :high,
                description: "Job completed_at is before started_at",
                context: %{
                  started_at: started_at,
                  completed_at: completed_at
                },
                suggested_fix: "Ensure completed_at >= started_at"
              }
              | violations
            ]

          _ ->
            violations
        end
      else
        violations
      end

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  # Cross-job validation functions
  defp validate_id_uniqueness(jobs) do
    ids = Enum.map(jobs, &Map.get(&1, :id))
    unique_ids = Enum.uniq(ids)

    if length(ids) == length(unique_ids) do
      :ok
    else
      duplicates = ids -- unique_ids

      {:error,
       [
         %{
           type: :duplicate_job_ids,
           severity: :critical,
           description: "Duplicate job IDs detected",
           context: %{
             duplicate_ids: duplicates,
             total_jobs: length(jobs),
             unique_jobs: length(unique_ids)
           },
           suggested_fix: "Ensure all job IDs are unique"
         }
       ]}
    end
  end

  defp validate_dependency_acyclicity(jobs) do
    case detect_dependency_cycles(jobs) do
      {:ok, _sorted_order} ->
        :ok

      {:error, cycles} ->
        {:error,
         [
           %{
             type: :circular_job_dependencies,
             severity: :critical,
             description: "Circular dependencies detected in job graph",
             context: %{
               cycles: cycles,
               total_jobs: length(jobs)
             },
             suggested_fix: "Remove circular dependencies to form a DAG"
           }
         ]}
    end
  end

  defp validate_dependency_references(jobs) do
    job_ids = MapSet.new(jobs, &Map.get(&1, :id))

    violations =
      Enum.flat_map(jobs, fn job ->
        dependencies = Map.get(job, :dependencies, [])
        invalid_deps = Enum.reject(dependencies, &MapSet.member?(job_ids, &1))

        if length(invalid_deps) > 0 do
          [
            %{
              type: :invalid_dependency_reference,
              severity: :high,
              description: "Job references non-existent dependencies",
              context: %{
                job_id: Map.get(job, :id),
                invalid_dependencies: invalid_deps,
                valid_job_ids: MapSet.to_list(job_ids)
              },
              suggested_fix: "Remove invalid dependencies or add missing jobs"
            }
          ]
        else
          []
        end
      end)

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  # Helper functions
  defp type_of(value) do
    cond do
      is_map(value) -> :map
      is_list(value) -> :list
      is_binary(value) -> :binary
      is_atom(value) -> :atom
      is_integer(value) -> :integer
      true -> :unknown
    end
  end

  defp build_adjacency_map(jobs) do
    Enum.reduce(jobs, %{}, fn job, acc ->
      job_id = Map.get(job, :id)
      dependencies = Map.get(job, :dependencies, [])
      Map.put(acc, job_id, dependencies)
    end)
  end

  defp topological_sort(adjacency_map) do
    # Kahn's algorithm for topological sorting
    nodes = Map.keys(adjacency_map)
    in_degree = calculate_in_degrees(adjacency_map, nodes)

    # Find nodes with no incoming edges
    queue = Enum.filter(nodes, &(Map.get(in_degree, &1, 0) == 0))
    sorted = []

    topological_sort_step(queue, sorted, in_degree, adjacency_map, nodes)
  end

  defp topological_sort_step([], sorted, _in_degree, _adjacency_map, nodes) do
    if length(sorted) == length(nodes) do
      {:ok, Enum.reverse(sorted)}
    else
      remaining = nodes -- sorted
      # Cycle detected
      {:error, remaining}
    end
  end

  defp topological_sort_step([node | rest_queue], sorted, in_degree, adjacency_map, nodes) do
    new_sorted = [node | sorted]

    # Get dependents of current node
    dependents = get_dependents(node, adjacency_map)

    # Update in-degrees and queue
    {new_in_degree, new_queue} =
      Enum.reduce(dependents, {in_degree, rest_queue}, fn dependent, {acc_in_degree, acc_queue} ->
        new_degree = Map.get(acc_in_degree, dependent, 0) - 1
        updated_in_degree = Map.put(acc_in_degree, dependent, new_degree)

        if new_degree == 0 do
          {updated_in_degree, [dependent | acc_queue]}
        else
          {updated_in_degree, acc_queue}
        end
      end)

    topological_sort_step(new_queue, new_sorted, new_in_degree, adjacency_map, nodes)
  end

  defp calculate_in_degrees(adjacency_map, nodes) do
    Enum.reduce(nodes, %{}, fn node, acc ->
      Map.put(acc, node, 0)
    end)
    |> then(fn initial_degrees ->
      Enum.reduce(adjacency_map, initial_degrees, fn {_node, dependencies}, acc ->
        Enum.reduce(dependencies, acc, fn dep, inner_acc ->
          Map.update(inner_acc, dep, 1, &(&1 + 1))
        end)
      end)
    end)
  end

  defp get_dependents(node, adjacency_map) do
    Enum.reduce(adjacency_map, [], fn {job_id, dependencies}, acc ->
      if node in dependencies do
        [job_id | acc]
      else
        acc
      end
    end)
  end

  defp calculate_execution_levels(jobs, sorted_order) do
    # Group jobs into execution levels based on dependency depth
    job_levels = calculate_job_levels(jobs)

    max_level = if Enum.empty?(job_levels), do: 0, else: Enum.max(Map.values(job_levels))

    0..max_level
    |> Enum.map(fn level ->
      Enum.filter(sorted_order, &(Map.get(job_levels, &1, 0) == level))
    end)
    |> Enum.reject(&Enum.empty?/1)
  end

  defp calculate_job_levels(jobs) do
    adjacency_map = build_adjacency_map(jobs)

    Enum.reduce(jobs, %{}, fn job, acc ->
      job_id = Map.get(job, :id)
      level = calculate_node_level(job_id, adjacency_map, %{})
      Map.put(acc, job_id, level)
    end)
  end

  defp calculate_node_level(node_id, adjacency_map, memo) do
    case Map.get(memo, node_id) do
      nil ->
        dependencies = Map.get(adjacency_map, node_id, [])

        if Enum.empty?(dependencies) do
          0
        else
          max_dep_level =
            dependencies
            |> Enum.map(&calculate_node_level(&1, adjacency_map, memo))
            |> Enum.max()

          max_dep_level + 1
        end

      cached_level ->
        cached_level
    end
  end
end
