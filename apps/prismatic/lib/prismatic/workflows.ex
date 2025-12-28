defmodule Prismatic.Workflows do
  @moduledoc """
  Workflow management module providing access to platform workflows.

  Workflows are automated multi-step processes combining agents, commands,
  and validation steps for complex platform operations.

  Sources:
  - AIAD pipeline definitions from `.aiad/pipelines/` directory
  - Claude workflow definitions from `.claude/workflows/` directory
  """

  require Logger

  @aiad_pipelines_path ".aiad/pipelines"
  @claude_workflows_path ".claude/workflows"

  @doc """
  Lists all workflows from all sources.

  Returns a combined list of workflows from:
  1. AIAD pipeline definitions
  2. Claude workflow definitions

  ## Examples

      iex> workflows = Prismatic.Workflows.list_all()
      iex> is_list(workflows)
      true

  """
  @spec list_all() :: list()
  def list_all do
    aiad_pipelines = list_aiad_pipelines()
    claude_workflows = list_claude_workflows()

    # Merge and deduplicate
    (aiad_pipelines ++ claude_workflows)
    |> Enum.uniq_by(fn wf -> Map.get(wf, :id) || Map.get(wf, :name) end)
  end

  @doc """
  Lists AIAD pipeline definitions.
  """
  @spec list_aiad_pipelines() :: list()
  def list_aiad_pipelines do
    scan_directory(@aiad_pipelines_path, ".pipeline.yaml", :aiad)
  end

  @doc """
  Lists Claude workflow definitions.
  """
  @spec list_claude_workflows() :: list()
  def list_claude_workflows do
    scan_directory(@claude_workflows_path, ".md", :claude)
  end

  @spec scan_directory(String.t(), String.t(), atom()) :: list()
  defp scan_directory(path, extension, source) do
    case File.ls(path) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, extension))
        |> Enum.map(fn file ->
          workflow_id = file |> String.replace(extension, "")

          %{
            id: workflow_id,
            name: workflow_id |> String.replace(~r/[-_]/, " ") |> String.capitalize(),
            source: source,
            path: Path.join(path, file),
            type: if(source == :aiad, do: :pipeline, else: :workflow)
          }
        end)

      {:error, _reason} ->
        []
    end
  end

  @doc """
  Returns count of all workflows.
  """
  @spec count() :: non_neg_integer()
  def count do
    length(list_all())
  end

  @doc """
  Gets a workflow by ID.
  """
  @spec get(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(workflow_id) do
    case Enum.find(list_all(), fn wf -> wf.id == workflow_id end) do
      nil -> {:error, :not_found}
      workflow -> {:ok, workflow}
    end
  end

  @doc """
  Lists workflows by type.

  Types:
  - :pipeline - AIAD automated pipelines
  - :workflow - Claude interactive workflows
  """
  @spec list_by_type(atom()) :: list()
  def list_by_type(type) do
    list_all()
    |> Enum.filter(fn wf -> wf.type == type end)
  end

  @doc """
  Lists workflow categories.

  Categories inferred from naming:
  - quality: testing, validation, verification workflows
  - evolution: auto-healing, evolution workflows
  - intelligence: OSINT, investigation workflows
  - coordination: orchestration, coordination workflows
  """
  @spec list_by_category(atom()) :: list()
  def list_by_category(category) do
    category_patterns = %{
      quality: ~w(test validate verify quality check),
      evolution: ~w(evolve heal auto mega seadf),
      intelligence: ~w(osint intel investigate recon),
      coordination: ~w(orchestrate coordinate supreme archer)
    }

    patterns = Map.get(category_patterns, category, [])

    list_all()
    |> Enum.filter(fn wf ->
      id = String.downcase(wf.id)
      Enum.any?(patterns, fn pattern -> String.contains?(id, pattern) end)
    end)
  end
end
