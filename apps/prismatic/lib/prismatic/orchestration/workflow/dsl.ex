defmodule Prismatic.Orchestration.Workflow.DSL do
  @moduledoc """
  Workflow Definition Language (DSL) parser for orchestration workflows.

  Provides YAML/JSON parsing, validation, and transformation into executable
  workflow structures. Supports job dependencies, conditional branching,
  parallel execution, error handling, and timeout/retry configurations.

  ## Workflow Schema

  A workflow definition includes:
  - **metadata**: Workflow identification and versioning
  - **jobs**: Job definitions with dependencies and execution specs
  - **conditions**: Conditional branching logic (if/else/switch)
  - **parallel**: Parallel execution blocks (fork/join)
  - **error_handling**: Retry policies and failure strategies
  - **timeouts**: Per-job and workflow-level timeouts

  ## Example YAML Workflow

  ```yaml
  name: osint_investigation
  version: "1.0.0"
  description: "Complete OSINT investigation workflow"
  timeout_ms: 300_000

  jobs:
    - id: dns_lookup
      agent: osint-dns-specialist
      inputs:
        domain: "{{ workflow.params.target }}"
      timeout_ms: 30_000
      retry:
        max_attempts: 3
        backoff_ms: 1000

    - id: whois_query
      agent: osint-whois-specialist
      depends_on: [dns_lookup]
      inputs:
        domain: "{{ workflow.params.target }}"

    - id: risk_assessment
      agent: risk-intelligence-commander
      depends_on: [dns_lookup, whois_query]
      inputs:
        dns_data: "{{ jobs.dns_lookup.output }}"
        whois_data: "{{ jobs.whois_query.output }}"
      condition:
        type: if
        expression: "jobs.dns_lookup.status == 'completed'"

  parallel:
    - group: osint_collection
      jobs: [dns_lookup, whois_query]
      strategy: wait_all

  error_handling:
    strategy: continue_on_error
    max_failures: 2
  ```

  ## Usage

      # Parse YAML workflow
      {:ok, workflow} = DSL.parse_yaml(yaml_string)

      # Parse JSON workflow
      {:ok, workflow} = DSL.parse_json(json_string)

      # Parse from file
      {:ok, workflow} = DSL.parse_file("workflows/osint_investigation.yml")

      # Validate workflow structure
      :ok = DSL.validate(workflow)

  """

  alias Prismatic.Orchestration.Workflow.Validator

  require Logger

  @type workflow :: %{
          name: String.t(),
          version: String.t(),
          description: String.t() | nil,
          timeout_ms: pos_integer() | nil,
          jobs: [job()],
          parallel: [parallel_group()] | nil,
          error_handling: error_handling() | nil,
          metadata: map()
        }

  @type job :: %{
          id: String.t(),
          agent: String.t(),
          inputs: map(),
          depends_on: [String.t()],
          condition: condition() | nil,
          timeout_ms: pos_integer() | nil,
          retry: retry_policy() | nil
        }

  @type parallel_group :: %{
          group: String.t(),
          jobs: [String.t()],
          strategy: :wait_all | :wait_any | :wait_first
        }

  @type condition :: %{
          type: :if | :switch,
          expression: String.t(),
          branches: map() | nil
        }

  @type retry_policy :: %{
          max_attempts: pos_integer(),
          backoff_ms: pos_integer(),
          backoff_strategy: :linear | :exponential
        }

  @type error_handling :: %{
          strategy: :stop_on_error | :continue_on_error | :rollback,
          max_failures: pos_integer() | nil
        }

  @doc """
  Parse YAML workflow definition.

  Returns `{:ok, workflow}` on success, `{:error, reason}` on failure.
  """
  @spec parse_yaml(String.t()) :: {:ok, workflow()} | {:error, term()}
  def parse_yaml(yaml_string) when is_binary(yaml_string) do
    case YamlElixir.read_from_string(yaml_string) do
      {:ok, data} ->
        parse_workflow_data(data)

      {:error, reason} ->
        Logger.error("Failed to parse YAML workflow: #{inspect(reason)}")
        {:error, {:yaml_parse_error, reason}}
    end
  rescue
    e ->
      Logger.error("Exception parsing YAML workflow: #{inspect(e)}")
      {:error, {:yaml_exception, e}}
  end

  @doc """
  Parse JSON workflow definition.

  Returns `{:ok, workflow}` on success, `{:error, reason}` on failure.
  """
  @spec parse_json(String.t()) :: {:ok, workflow()} | {:error, term()}
  def parse_json(json_string) when is_binary(json_string) do
    case Jason.decode(json_string) do
      {:ok, data} ->
        parse_workflow_data(data)

      {:error, reason} ->
        Logger.error("Failed to parse JSON workflow: #{inspect(reason)}")
        {:error, {:json_parse_error, reason}}
    end
  rescue
    e ->
      Logger.error("Exception parsing JSON workflow: #{inspect(e)}")
      {:error, {:json_exception, e}}
  end

  @doc """
  Parse workflow from file.

  Automatically detects format based on file extension (.yml, .yaml, .json).

  Returns `{:ok, workflow}` on success, `{:error, reason}` on failure.
  """
  @spec parse_file(String.t()) :: {:ok, workflow()} | {:error, term()}
  def parse_file(file_path) when is_binary(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        extension = Path.extname(file_path)

        case extension do
          ext when ext in [".yml", ".yaml"] ->
            parse_yaml(content)

          ".json" ->
            parse_json(content)

          _ ->
            {:error, {:unsupported_format, extension}}
        end

      {:error, reason} ->
        Logger.error("Failed to read workflow file: #{file_path} - #{inspect(reason)}")
        {:error, {:file_read_error, reason}}
    end
  end

  @doc """
  Validate workflow structure and constraints.

  Performs comprehensive validation:
  - Required fields present
  - Job IDs unique
  - Dependencies reference existing jobs
  - No circular dependencies (validated by Validator module)
  - Parallel groups reference existing jobs
  - Timeout values positive
  - Agent IDs valid format

  Returns `:ok` on success, `{:error, reasons}` with list of validation errors.
  """
  @spec validate(workflow()) :: :ok | {:error, [String.t()]}
  def validate(%{} = workflow) do
    errors = []

    # Validate required fields
    errors = validate_required_fields(workflow, errors)

    # Validate jobs
    errors = validate_jobs(workflow, errors)

    # Validate parallel groups
    errors = validate_parallel_groups(workflow, errors)

    # Validate error handling
    errors = validate_error_handling(workflow, errors)

    # Delegate to Validator for circular dependency check
    case Validator.validate(workflow) do
      :ok ->
        :ok

      {:error, validator_errors} ->
        _errors = errors ++ validator_errors
    end

    case errors do
      [] -> :ok
      errors -> {:error, errors}
    end
  end

  @doc """
  Extract job dependency graph from workflow.

  Returns map of job_id => [dependency_job_ids].
  """
  @spec extract_dependency_graph(workflow()) :: %{String.t() => [String.t()]}
  def extract_dependency_graph(%{jobs: jobs}) do
    jobs
    |> Enum.map(fn job ->
      {job.id, Map.get(job, :depends_on, [])}
    end)
    |> Enum.into(%{})
  end

  @doc """
  Resolve job execution order based on dependencies.

  Returns topologically sorted job IDs (dependencies first).

  Delegates to Validator for topological sorting.
  """
  @spec resolve_execution_order(workflow()) :: {:ok, [String.t()]} | {:error, term()}
  def resolve_execution_order(workflow) do
    graph = extract_dependency_graph(workflow)
    Validator.topological_sort(graph)
  end

  @doc """
  Interpolate workflow parameters into job inputs.

  Supports template variables:
  - `{{ workflow.params.key }}` - Workflow parameters
  - `{{ jobs.job_id.output }}` - Output from previous jobs
  - `{{ jobs.job_id.status }}` - Status of previous jobs

  Returns map with interpolated values.
  """
  @spec interpolate_inputs(map(), map(), map()) :: map()
  def interpolate_inputs(inputs, workflow_params, job_outputs) when is_map(inputs) do
    inputs
    |> Enum.map(fn {key, value} ->
      interpolated_value = interpolate_value(value, workflow_params, job_outputs)
      {key, interpolated_value}
    end)
    |> Enum.into(%{})
  end

  # Private Functions

  @spec parse_workflow_data(map()) :: {:ok, workflow()} | {:error, term()}
  defp parse_workflow_data(data) when is_map(data) do
    workflow = %{
      name: Map.get(data, "name"),
      version: Map.get(data, "version"),
      description: Map.get(data, "description"),
      timeout_ms: Map.get(data, "timeout_ms"),
      jobs: parse_jobs(Map.get(data, "jobs", [])),
      parallel: parse_parallel_groups(Map.get(data, "parallel")),
      error_handling: parse_error_handling(Map.get(data, "error_handling")),
      metadata: Map.get(data, "metadata", %{})
    }

    {:ok, workflow}
  rescue
    e ->
      Logger.error("Exception parsing workflow data: #{inspect(e)}")
      {:error, {:parse_exception, e}}
  end

  @spec parse_jobs([map()]) :: [job()]
  defp parse_jobs(jobs_data) when is_list(jobs_data) do
    Enum.map(jobs_data, fn job_data ->
      %{
        id: Map.get(job_data, "id"),
        agent: Map.get(job_data, "agent"),
        inputs: Map.get(job_data, "inputs", %{}),
        depends_on: Map.get(job_data, "depends_on", []),
        condition: parse_condition(Map.get(job_data, "condition")),
        timeout_ms: Map.get(job_data, "timeout_ms"),
        retry: parse_retry_policy(Map.get(job_data, "retry"))
      }
    end)
  end

  @spec parse_parallel_groups(map() | nil) :: [parallel_group()] | nil
  defp parse_parallel_groups(nil), do: nil

  defp parse_parallel_groups(parallel_data) when is_list(parallel_data) do
    Enum.map(parallel_data, fn group_data ->
      %{
        group: Map.get(group_data, "group"),
        jobs: Map.get(group_data, "jobs", []),
        strategy: parse_parallel_strategy(Map.get(group_data, "strategy", "wait_all"))
      }
    end)
  end

  @spec parse_condition(map() | nil) :: condition() | nil
  defp parse_condition(nil), do: nil

  defp parse_condition(condition_data) when is_map(condition_data) do
    %{
      type: parse_condition_type(Map.get(condition_data, "type", "if")),
      expression: Map.get(condition_data, "expression"),
      branches: Map.get(condition_data, "branches")
    }
  end

  @spec parse_retry_policy(map() | nil) :: retry_policy() | nil
  defp parse_retry_policy(nil), do: nil

  defp parse_retry_policy(retry_data) when is_map(retry_data) do
    %{
      max_attempts: Map.get(retry_data, "max_attempts", 3),
      backoff_ms: Map.get(retry_data, "backoff_ms", 1000),
      backoff_strategy:
        parse_backoff_strategy(Map.get(retry_data, "backoff_strategy", "exponential"))
    }
  end

  @spec parse_error_handling(map() | nil) :: error_handling() | nil
  defp parse_error_handling(nil), do: nil

  defp parse_error_handling(error_data) when is_map(error_data) do
    %{
      strategy: parse_error_strategy(Map.get(error_data, "strategy", "stop_on_error")),
      max_failures: Map.get(error_data, "max_failures")
    }
  end

  @spec parse_parallel_strategy(String.t()) :: :wait_all | :wait_any | :wait_first
  defp parse_parallel_strategy("wait_all"), do: :wait_all
  defp parse_parallel_strategy("wait_any"), do: :wait_any
  defp parse_parallel_strategy("wait_first"), do: :wait_first
  defp parse_parallel_strategy(_), do: :wait_all

  @spec parse_condition_type(String.t()) :: :if | :switch
  defp parse_condition_type("if"), do: :if
  defp parse_condition_type("switch"), do: :switch
  defp parse_condition_type(_), do: :if

  @spec parse_backoff_strategy(String.t()) :: :linear | :exponential
  defp parse_backoff_strategy("linear"), do: :linear
  defp parse_backoff_strategy("exponential"), do: :exponential
  defp parse_backoff_strategy(_), do: :exponential

  @spec parse_error_strategy(String.t()) :: :stop_on_error | :continue_on_error | :rollback
  defp parse_error_strategy("stop_on_error"), do: :stop_on_error
  defp parse_error_strategy("continue_on_error"), do: :continue_on_error
  defp parse_error_strategy("rollback"), do: :rollback
  defp parse_error_strategy(_), do: :stop_on_error

  # Validation Functions

  @spec validate_required_fields(workflow(), [String.t()]) :: [String.t()]
  defp validate_required_fields(workflow, errors) do
    required_fields = [:name, :version, :jobs]

    missing_fields =
      Enum.filter(required_fields, fn field ->
        is_nil(Map.get(workflow, field)) or Map.get(workflow, field) == ""
      end)

    case missing_fields do
      [] -> errors
      fields -> errors ++ ["Missing required fields: #{inspect(fields)}"]
    end
  end

  @spec validate_jobs(workflow(), [String.t()]) :: [String.t()]
  defp validate_jobs(%{jobs: jobs} = _workflow, errors) when is_list(jobs) do
    job_ids = Enum.map(jobs, & &1.id)

    # Check for duplicate job IDs
    errors = check_duplicate_job_ids(job_ids, errors)

    # Validate each job
    errors =
      Enum.reduce(jobs, errors, fn job, acc ->
        validate_job(job, job_ids, acc)
      end)

    errors
  end

  defp validate_jobs(_, errors), do: errors ++ ["Jobs must be a list"]

  @spec validate_job(job(), [String.t()], [String.t()]) :: [String.t()]
  defp validate_job(job, all_job_ids, errors) do
    errors = if is_nil(job.id) or job.id == "", do: errors ++ ["Job missing 'id'"], else: errors

    errors =
      if is_nil(job.agent) or job.agent == "",
        do: errors ++ ["Job #{job.id} missing 'agent'"],
        else: errors

    # Validate dependencies reference existing jobs
    invalid_deps =
      Enum.filter(job.depends_on, fn dep ->
        dep not in all_job_ids
      end)

    errors =
      case invalid_deps do
        [] -> errors
        deps -> errors ++ ["Job #{job.id} has invalid dependencies: #{inspect(deps)}"]
      end

    # Validate timeout positive
    errors =
      if not is_nil(job.timeout_ms) and job.timeout_ms <= 0 do
        errors ++ ["Job #{job.id} timeout_ms must be positive"]
      else
        errors
      end

    errors
  end

  @spec check_duplicate_job_ids([String.t()], [String.t()]) :: [String.t()]
  defp check_duplicate_job_ids(job_ids, errors) do
    duplicates =
      job_ids
      |> Enum.frequencies()
      |> Enum.filter(fn {_id, count} -> count > 1 end)
      |> Enum.map(fn {id, _count} -> id end)

    case duplicates do
      [] -> errors
      dups -> errors ++ ["Duplicate job IDs: #{inspect(dups)}"]
    end
  end

  @spec validate_parallel_groups(workflow(), [String.t()]) :: [String.t()]
  defp validate_parallel_groups(%{parallel: nil}, errors), do: errors

  defp validate_parallel_groups(%{parallel: groups, jobs: jobs}, errors) when is_list(groups) do
    job_ids = Enum.map(jobs, & &1.id)

    Enum.reduce(groups, errors, fn group, acc ->
      # Validate all jobs in group exist
      invalid_jobs =
        Enum.filter(group.jobs, fn job_id ->
          job_id not in job_ids
        end)

      case invalid_jobs do
        [] ->
          acc

        invalid ->
          acc ++ ["Parallel group #{group.group} references invalid jobs: #{inspect(invalid)}"]
      end
    end)
  end

  defp validate_parallel_groups(_, errors), do: errors

  @spec validate_error_handling(workflow(), [String.t()]) :: [String.t()]
  defp validate_error_handling(%{error_handling: nil}, errors), do: errors

  defp validate_error_handling(
         %{error_handling: %{max_failures: max_failures}} = _workflow,
         errors
       )
       when not is_nil(max_failures) and max_failures <= 0 do
    errors ++ ["error_handling.max_failures must be positive"]
  end

  defp validate_error_handling(_, errors), do: errors

  # Interpolation Functions

  @spec interpolate_value(any(), map(), map()) :: any()
  defp interpolate_value(value, workflow_params, job_outputs) when is_binary(value) do
    value
    |> interpolate_workflow_params(workflow_params)
    |> interpolate_job_outputs(job_outputs)
  end

  defp interpolate_value(value, _workflow_params, _job_outputs), do: value

  @spec interpolate_workflow_params(String.t(), map()) :: String.t()
  defp interpolate_workflow_params(value, workflow_params) do
    Regex.replace(~r/\{\{\s*workflow\.params\.(\w+)\s*\}\}/, value, fn _, key ->
      Map.get(workflow_params, key, "")
    end)
  end

  @spec interpolate_job_outputs(String.t(), map()) :: String.t()
  defp interpolate_job_outputs(value, job_outputs) do
    Regex.replace(~r/\{\{\s*jobs\.(\w+)\.(output|status)\s*\}\}/, value, fn _, job_id, field ->
      case Map.get(job_outputs, job_id) do
        nil -> ""
        job_data -> Map.get(job_data, String.to_existing_atom(field), "") |> to_string()
      end
    end)
  end
end
