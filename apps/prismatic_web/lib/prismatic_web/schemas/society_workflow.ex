defmodule PrismaticWeb.Schemas.SocietyWorkflow do
  @moduledoc """
  Schema for Society Workflows - workflow definitions with execution patterns and dependencies.

  Represents workflow templates that define how tasks should be executed within a society,
  including execution patterns, dependencies, and required capabilities.
  """

  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.Repo
  alias PrismaticWeb.Schemas.Society
  alias PrismaticWeb.Schemas.SocietyExecution

  @type workflow_status :: :draft | :active | :deprecated | :archived
  @type execution_pattern :: :sequential | :parallel | :conditional | :hybrid | :event_driven

  @type t :: %__MODULE__{
          id: String.t(),
          society_id: String.t(),
          name: String.t(),
          description: String.t() | nil,
          version: String.t(),
          status: String.t(),
          definition: map(),
          execution_pattern: String.t(),
          dependencies: [String.t()],
          required_capabilities: [String.t()],
          configuration: map(),
          metadata: map(),
          execution_count: integer(),
          success_count: integer(),
          failure_count: integer(),
          avg_execution_time_ms: integer() | nil,
          last_executed_at: DateTime.t() | nil,
          society: Society.t() | nil,
          executions: [SocietyExecution.t()],
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :society, :executions]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "society_workflows" do
    field(:name, :string)
    field(:description, :string)
    field(:version, :string, default: "1.0.0")
    field(:status, :string, default: "draft")

    # Workflow definition
    field(:definition, :map)
    field(:execution_pattern, :string, default: "sequential")
    field(:dependencies, {:array, :binary_id}, default: [])
    field(:required_capabilities, {:array, :string}, default: [])
    field(:configuration, :map, default: %{})
    field(:metadata, :map, default: %{})

    # Performance metrics
    field(:execution_count, :integer, default: 0)
    field(:success_count, :integer, default: 0)
    field(:failure_count, :integer, default: 0)
    field(:avg_execution_time_ms, :integer)
    field(:last_executed_at, :utc_datetime_usec)

    # Relationships
    belongs_to(:society, Society)
    has_many(:executions, SocietyExecution, foreign_key: :workflow_id)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a society workflow.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(society_workflow, attrs) do
    society_workflow
    |> cast(attrs, [
      :society_id,
      :name,
      :description,
      :version,
      :status,
      :definition,
      :execution_pattern,
      :dependencies,
      :required_capabilities,
      :configuration,
      :metadata,
      :execution_count,
      :success_count,
      :failure_count,
      :avg_execution_time_ms,
      :last_executed_at
    ])
    |> validate_required([:society_id, :name, :version, :status, :definition, :execution_pattern])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:description, max: 2000)
    |> validate_length(:version, min: 1, max: 50)
    |> validate_inclusion(:status, ["draft", "active", "deprecated", "archived"])
    |> validate_inclusion(:execution_pattern, ["sequential", "parallel", "conditional", "hybrid", "event_driven"])
    |> validate_definition()
    |> validate_dependencies()
    |> validate_required_capabilities()
    |> validate_configuration()
    |> validate_metadata()
    |> validate_performance_metrics()
    |> foreign_key_constraint(:society_id)
    |> unique_constraint([:society_id, :name, :version])
  end

  defp validate_definition(changeset) do
    validate_change(changeset, :definition, fn :definition, definition ->
      case definition do
        %{} = def_map ->
          required_keys = ["steps", "name"]
          missing_keys = Enum.reject(required_keys, &Map.has_key?(def_map, &1))

          if Enum.empty?(missing_keys) do
            validate_workflow_steps(def_map["steps"])
          else
            [definition: "missing required keys: #{Enum.join(missing_keys, ", ")}"]
          end

        _ ->
          [definition: "must be a map"]
      end
    end)
  end

  defp validate_workflow_steps(steps) when is_list(steps) do
    invalid_steps =
      steps
      |> Enum.with_index()
      |> Enum.reject(fn {step, _index} ->
        is_map(step) and Map.has_key?(step, "id") and Map.has_key?(step, "type")
      end)

    if Enum.empty?(invalid_steps) do
      []
    else
      [definition: "steps must contain 'id' and 'type' fields"]
    end
  end

  defp validate_workflow_steps(_), do: [definition: "steps must be a list"]

  defp validate_dependencies(changeset) do
    validate_change(changeset, :dependencies, fn :dependencies, dependencies ->
      case dependencies do
        deps when is_list(deps) ->
          invalid_deps = Enum.reject(deps, &is_binary(&1))
          if Enum.empty?(invalid_deps), do: [], else: [dependencies: "must be a list of strings"]

        _ ->
          [dependencies: "must be a list"]
      end
    end)
  end

  defp validate_required_capabilities(changeset) do
    validate_change(changeset, :required_capabilities, fn :required_capabilities, capabilities ->
      case capabilities do
        caps when is_list(caps) ->
          invalid_caps = Enum.reject(caps, &(is_binary(&1) and String.length(&1) > 0 and String.length(&1) <= 100))
          if Enum.empty?(invalid_caps), do: [], else: [required_capabilities: "contains invalid capabilities"]

        _ ->
          [required_capabilities: "must be a list"]
      end
    end)
  end

  defp validate_configuration(changeset) do
    validate_change(changeset, :configuration, fn :configuration, config ->
      case config do
        %{} = _map -> []
        _ -> [configuration: "must be a map"]
      end
    end)
  end

  defp validate_metadata(changeset) do
    validate_change(changeset, :metadata, fn :metadata, metadata ->
      case metadata do
        %{} = _map -> []
        _ -> [metadata: "must be a map"]
      end
    end)
  end

  defp validate_performance_metrics(changeset) do
    changeset
    |> validate_number(:execution_count, greater_than_or_equal_to: 0)
    |> validate_number(:success_count, greater_than_or_equal_to: 0)
    |> validate_number(:failure_count, greater_than_or_equal_to: 0)
    |> validate_number(:avg_execution_time_ms, greater_than_or_equal_to: 0)
    |> validate_execution_consistency()
  end

  defp validate_execution_consistency(changeset) do
    total = get_field(changeset, :execution_count) || 0
    success = get_field(changeset, :success_count) || 0
    failure = get_field(changeset, :failure_count) || 0

    if success + failure > total do
      add_error(changeset, :execution_count, "must be greater than or equal to success + failure count")
    else
      changeset
    end
  end

  # Database functions

  @doc """
  Creates a new society workflow.
  """
  @spec create_society_workflow(term()) :: {:ok, term()} | {:error, term()}
  def create_society_workflow(attrs \\ %{}) do
    %__MODULE__{}
    |> changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates an existing society workflow.
  """
  @spec update_society_workflow(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_society_workflow(%__MODULE__{} = society_workflow, attrs) do
    society_workflow
    |> changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a society workflow.
  """
  @spec delete_society_workflow(term()) :: :ok | {:error, term()}
  def delete_society_workflow(%__MODULE__{} = society_workflow) do
    Repo.delete(society_workflow)
  end

  @doc """
  Gets a society workflow by ID.
  """
  def get_society_workflow!(id) do
    Repo.get!(__MODULE__, id)
  end

  @doc """
  Gets a society workflow by ID with preloaded associations.
  """
  def get_society_workflow_with_associations!(id) do
    __MODULE__
    |> Repo.get!(id)
    |> Repo.preload([:society, :executions])
  end

  @doc """
  Lists all workflows for a society.
  """
  @spec list_workflows_by_society(term()) :: list()
  def list_workflows_by_society(society_id) do
    Repo.all(from(w in __MODULE__, where: w.society_id == ^society_id))
  end

  @doc """
  Lists active workflows for a society.
  """
  @spec list_active_workflows_by_society(term()) :: list()
  def list_active_workflows_by_society(society_id) do
    Repo.all(from(w in __MODULE__, where: w.society_id == ^society_id and w.status == "active"))
  end

  @doc """
  Lists workflows by status.
  """
  @spec list_workflows_by_status(term()) :: list()
  def list_workflows_by_status(status) do
    Repo.all(from(w in __MODULE__, where: w.status == ^status))
  end

  @doc """
  Finds workflows with required capabilities.
  """
  @spec find_workflows_with_capabilities(term(), term()) :: term() | nil
  def find_workflows_with_capabilities(society_id, capabilities) when is_list(capabilities) do
    Repo.all(
      from(w in __MODULE__,
        where:
          w.society_id == ^society_id and w.status == "active" and
            fragment("? && ?", w.required_capabilities, ^capabilities)
      )
    )
  end

  @doc """
  Updates workflow performance metrics.
  """
  @spec update_performance_metrics(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_performance_metrics(%__MODULE__{} = workflow, metrics) do
    workflow
    |> changeset(metrics)
    |> Repo.update()
  end

  @doc """
  Updates last executed timestamp.
  """
  @spec touch_last_executed(term()) :: term()
  def touch_last_executed(%__MODULE__{} = workflow) do
    workflow
    |> changeset(%{last_executed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)})
    |> Repo.update()
  end

  @doc """
  Increments execution count.
  """
  @spec increment_execution_count(term()) :: term()
  def increment_execution_count(%__MODULE__{} = workflow) do
    workflow
    |> changeset(%{
      execution_count: workflow.execution_count + 1,
      last_executed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })
    |> Repo.update()
  end

  @doc """
  Increments success count.
  """
  @spec increment_success_count(term()) :: term()
  def increment_success_count(%__MODULE__{} = workflow) do
    workflow
    |> changeset(%{success_count: workflow.success_count + 1})
    |> Repo.update()
  end

  @doc """
  Increments failure count.
  """
  @spec increment_failure_count(term()) :: term()
  def increment_failure_count(%__MODULE__{} = workflow) do
    workflow
    |> changeset(%{failure_count: workflow.failure_count + 1})
    |> Repo.update()
  end

  @doc """
  Gets workflow statistics.
  """
  @spec get_workflow_stats(term()) :: {:ok, term()} | {:error, term()}
  def get_workflow_stats(%__MODULE__{} = workflow) do
    success_rate =
      if workflow.execution_count > 0 do
        workflow.success_count / workflow.execution_count * 100
      else
        0.0
      end

    %{
      execution_count: workflow.execution_count,
      success_count: workflow.success_count,
      failure_count: workflow.failure_count,
      success_rate: Float.round(success_rate, 2),
      avg_execution_time_ms: workflow.avg_execution_time_ms,
      last_executed_at: workflow.last_executed_at,
      status: workflow.status,
      version: workflow.version,
      execution_pattern: workflow.execution_pattern,
      required_capabilities: workflow.required_capabilities
    }
  end

  @doc """
  Validates workflow definition structure.
  """
  @spec validate_workflow_definition(term()) :: :ok | {:error, term()}
  def validate_workflow_definition(definition) when is_map(definition) do
    required_fields = ["name", "steps"]

    case Enum.reject(required_fields, &Map.has_key?(definition, &1)) do
      [] ->
        validate_steps_structure(definition["steps"])

      missing ->
        {:error, "Missing required fields: #{Enum.join(missing, ", ")}"}
    end
  end

  def validate_workflow_definition(_), do: {:error, "Definition must be a map"}

  defp validate_steps_structure(steps) when is_list(steps) do
    case steps
         |> Enum.with_index()
         |> Enum.find(fn {step, _} ->
           not (is_map(step) and Map.has_key?(step, "id") and Map.has_key?(step, "type"))
         end) do
      nil -> :ok
      {_step, index} -> {:error, "Step at index #{index} missing required 'id' or 'type' field"}
    end
  end

  defp validate_steps_structure(_), do: {:error, "Steps must be a list"}

  @doc """
  Checks if workflow can be executed (has active status and valid definition).
  """
  def executable?(%__MODULE__{} = workflow) do
    workflow.status == "active" and is_map(workflow.definition) and
      Map.has_key?(workflow.definition, "steps") and is_list(workflow.definition["steps"])
  end

  @doc """
  Gets workflow dependencies (other workflows this one depends on).
  """
  @spec get_workflow_dependencies(term()) :: {:ok, term()} | {:error, term()}
  def get_workflow_dependencies(%__MODULE__{} = workflow) do
    if Enum.empty?(workflow.dependencies) do
      []
    else
      Repo.all(from(w in __MODULE__, where: w.id in ^workflow.dependencies))
    end
  end
end
