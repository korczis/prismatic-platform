defmodule AIAD.Indexer do
  @moduledoc """
  Main indexer module that orchestrates parsing, extraction, and registry building.

  Usage:
      AIAD.Indexer.index_all()
      AIAD.Indexer.index_agents()
      AIAD.Indexer.index_commands()
      AIAD.Indexer.index_pipelines()
  """

  alias AIAD.{Builder, Extractor, Parser}

  @base_path ".aiad"
  @agents_path Path.join(@base_path, "agents")
  @commands_path Path.join(@base_path, "commands")
  @pipelines_path Path.join(@base_path, "pipelines")

  @doc """
  Index all entities (agents, commands, pipelines).

  Returns summary of indexing operation.
  """
  def index_all(opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    results = %{
      agents: index_agents(opts),
      commands: index_commands(opts),
      pipelines: index_pipelines(opts)
    }

    duration = System.monotonic_time(:millisecond) - start_time

    summary = %{
      agents: count_results(results.agents),
      commands: count_results(results.commands),
      pipelines: count_results(results.pipelines),
      errors: count_errors(results),
      duration_ms: duration
    }

    {:ok, summary}
  end

  @doc """
  Index all agent files in .aiad/agents/
  """
  def index_agents(opts \\ []) do
    index_directory(@agents_path, "*.agent.md", :agent, opts)
  end

  @doc """
  Index all command files in .aiad/commands/
  """
  def index_commands(opts \\ []) do
    index_directory(@commands_path, "*.cmd.md", :command, opts)
  end

  @doc """
  Index all pipeline files in .aiad/pipelines/
  """
  def index_pipelines(opts \\ []) do
    index_directory(@pipelines_path, "*.pipe.md", :pipeline, opts)
  end

  # Index all files in a directory matching a pattern
  defp index_directory(dir_path, pattern, type, opts) do
    registry_path = Path.join(dir_path, "registry.jsonl")

    # Use GitTrees for O(1) indexed lookup instead of O(n) filesystem traversal
    extension = Path.extname(pattern)
    {:ok, files} = PrismaticCore.GitTrees.list_files(dir_path, extension: extension)

    case files do
      [] ->
        {:ok, []}

      [_ | _] ->
        specs =
          files
          |> Enum.map(&index_file(&1, type, opts))
          |> Enum.reject(&match?({:error, _}, &1))

        if Map.get(opts, :dry_run) do
          {:ok, specs}
        else
          Builder.build_registry(specs, registry_path)
          {:ok, specs}
        end
    end
  end

  # Index a single file
  defp index_file(file_path, type, _opts) do
    with {:ok, parsed} <- Parser.parse_file(file_path),
         specs <- Extractor.extract_specs(parsed),
         {:ok, spec} <- find_spec_for_type(specs, type) do
      %{
        type: type,
        source: file_path,
        spec: spec.spec
      }
    else
      {:error, reason} ->
        {:error, {file_path, reason}}

      :not_found ->
        {:error, {file_path, :spec_not_found}}
    end
  end

  # Find the appropriate spec for the given type
  defp find_spec_for_type(specs, :agent) do
    case Enum.find(specs, &match?({:ok, %{type: :agent_spec}}, &1)) do
      {:ok, spec} -> {:ok, spec}
      nil -> :not_found
    end
  end

  defp find_spec_for_type(specs, :command) do
    case Enum.find(specs, &match?({:ok, %{type: :command_spec}}, &1)) do
      {:ok, spec} -> {:ok, spec}
      nil -> :not_found
    end
  end

  defp find_spec_for_type(specs, :pipeline) do
    case Enum.find(specs, &match?({:ok, %{type: :pipeline_spec}}, &1)) do
      {:ok, spec} -> {:ok, spec}
      nil -> :not_found
    end
  end

  # Count successful results
  defp count_results({:ok, specs}), do: length(specs)

  # Count total errors across all results
  defp count_errors(results) do
    Map.values(results)
    |> Enum.map(fn
      {:ok, specs} ->
        Enum.count(specs, &match?({:error, _}, &1))

      {:error, _} ->
        1
    end)
    |> Enum.sum()
  end

  @doc """
  Get file modification time for cache invalidation.
  """
  def get_file_mtime(path) do
    case File.stat(path) do
      {:ok, %{mtime: mtime}} -> {:ok, mtime}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Get modification times for all files in directory.
  """
  def get_directory_mtimes(dir_path, pattern) do
    # Use GitTrees for O(1) indexed lookup instead of O(n) filesystem traversal
    extension = Path.extname(pattern)
    {:ok, files} = PrismaticCore.GitTrees.list_files(dir_path, extension: extension)

    files
    |> Enum.map(fn path ->
      case get_file_mtime(path) do
        {:ok, mtime} -> {path, mtime}
        {:error, _} -> {path, nil}
      end
    end)
    |> Enum.reject(fn {_path, mtime} -> is_nil(mtime) end)
  end
end
