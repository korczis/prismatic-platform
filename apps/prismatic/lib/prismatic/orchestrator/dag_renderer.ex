defmodule Prismatic.Orchestrator.DAGRenderer do
  @moduledoc """
  Visual DAG (Directed Acyclic Graph) renderer for orchestrator job execution plans.

  Provides multiple visualization formats for job dependency graphs:
  - ASCII art for terminal/log output
  - Mermaid diagrams for documentation
  - Dependency chain analysis
  - Execution level grouping

  ## Features

  - **ASCII Art Visualization** - Terminal-friendly tree rendering
  - **Mermaid Diagram Export** - Markdown-compatible flowcharts
  - **Dependency Analysis** - Identify dependency chains and cycles
  - **Level Grouping** - Group jobs by execution level for parallelism analysis

  ## Usage

      # ASCII art visualization
      ascii_dag = DAGRenderer.render_ascii(jobs)
      IO.puts(ascii_dag)

      # Mermaid diagram for documentation
      mermaid = DAGRenderer.render_mermaid(jobs, title: "Investigation Plan")
      File.write!("plan.md", mermaid)

      # Analyze dependency chains
      {:ok, chains} = DAGRenderer.analyze_dependency_chains(jobs)

      # Get execution levels for parallelism
      {:ok, levels} = DAGRenderer.get_execution_levels(jobs)
  """

  alias Prismatic.Orchestrator.Job

  @type render_options :: [
          {:title, String.t()},
          {:show_metadata, boolean()},
          {:show_dependencies, boolean()},
          {:compact, boolean()}
        ]

  @doc """
  Render job DAG as ASCII art tree.

  ## Parameters

  - `jobs` - List of Job structs
  - `opts` - Rendering options (default: [])

  ## Options

  - `:show_metadata` - Include job metadata in output (default: false)
  - `:compact` - Use compact single-line format (default: false)

  ## Returns

  String containing ASCII art representation of the DAG.

  ## Examples

      iex> session = %Prismatic.Orchestrator.Session{id: "sess-1", created_at: DateTime.utc_now() |> DateTime.truncate(:second), metadata: %{}, context: %{}}
      iex> job1 = Prismatic.Orchestrator.Job.new(session.id, 1, :ir_execution, %{task: :recon})
      iex> job2 = Prismatic.Orchestrator.Job.new(session.id, 2, :ir_execution, %{task: :analysis}, dependencies: [job1.id])
      iex> ascii = DAGRenderer.render_ascii([job1, job2])
      iex> String.contains?(ascii, "Execution DAG")
      true
      iex> String.contains?(ascii, "ir_execution")
      true
  """
  @spec render_ascii([Job.t()], render_options()) :: String.t()
  def render_ascii(jobs, opts \\ []) when is_list(jobs) do
    show_metadata = Keyword.get(opts, :show_metadata, false)
    compact = Keyword.get(opts, :compact, false)

    # Build dependency map
    dep_map = build_dependency_map(jobs)

    # Find root jobs (no dependencies)
    root_jobs =
      Enum.filter(jobs, fn job -> job.dependencies == [] or is_nil(job.dependencies) end)

    # Build tree structure
    lines = []

    lines =
      if compact do
        lines ++ ["=== Execution DAG (#{length(jobs)} jobs) ===", ""]
      else
        lines ++ ["╔" <> String.duplicate("═", 60) <> "╗"]

        lines ++
          ["║  Execution DAG - #{length(jobs)} jobs total" <> String.duplicate(" ", 27) <> "║"]

        lines ++ ["╚" <> String.duplicate("═", 60) <> "╝", ""]
      end

    # Render each root and its children
    lines =
      Enum.reduce(root_jobs, lines, fn root_job, acc ->
        acc ++ render_job_tree(root_job, jobs, dep_map, 0, show_metadata, compact)
      end)

    # Add legend
    lines =
      if not compact do
        lines ++
          [
            "",
            "Legend:",
            "  └─ Direct dependency",
            "  ├─ Multiple dependencies",
            "  [seq] Job sequence number",
            "  :type Job type"
          ]
      else
        lines
      end

    Enum.join(lines, "\n")
  end

  @doc """
  Render job DAG as Mermaid flowchart diagram.

  ## Parameters

  - `jobs` - List of Job structs
  - `opts` - Rendering options (default: [])

  ## Options

  - `:title` - Diagram title (default: "Job Execution DAG")
  - `:show_metadata` - Include metadata in nodes (default: false)

  ## Returns

  String containing Mermaid flowchart syntax.

  ## Examples

      iex> session = %Prismatic.Orchestrator.Session{id: "sess-1", created_at: DateTime.utc_now() |> DateTime.truncate(:second), metadata: %{}, context: %{}}
      iex> job1 = Prismatic.Orchestrator.Job.new(session.id, 1, :ir_execution, %{task: :recon})
      iex> job2 = Prismatic.Orchestrator.Job.new(session.id, 2, :ir_execution, %{task: :analysis}, dependencies: [job1.id])
      iex> mermaid = DAGRenderer.render_mermaid([job1, job2])
      iex> String.contains?(mermaid, "flowchart TD")
      true
      iex> String.contains?(mermaid, "ir_execution")
      true
  """
  @spec render_mermaid([Job.t()], render_options()) :: String.t()
  def render_mermaid(jobs, opts \\ []) when is_list(jobs) do
    title = Keyword.get(opts, :title, "Job Execution DAG")
    show_metadata = Keyword.get(opts, :show_metadata, false)

    lines = []

    # Mermaid header
    lines = lines ++ ["```mermaid"]
    lines = lines ++ ["flowchart TD"]
    lines = lines ++ ["  %% #{title}"]
    lines = lines ++ [""]

    # Define nodes
    node_lines =
      Enum.map(jobs, fn job ->
        node_id = "job#{job.seq}"
        label = build_mermaid_label(job, show_metadata)
        "  #{node_id}[\"#{label}\"]"
      end)

    lines = lines ++ node_lines ++ [""]

    # Define edges (dependencies)
    edge_lines =
      jobs
      |> Enum.filter(fn job -> job.dependencies != [] and not is_nil(job.dependencies) end)
      |> Enum.flat_map(fn job ->
        Enum.map(job.dependencies, fn dep_id ->
          dep_job = Enum.find(jobs, fn j -> j.id == dep_id end)

          if dep_job do
            "  job#{dep_job.seq} --> job#{job.seq}"
          else
            "  unknown --> job#{job.seq}"
          end
        end)
      end)

    lines = lines ++ edge_lines

    # Styling
    lines =
      lines ++
        [
          "",
          "  %% Styling",
          "  classDef default fill:#e1f5ff,stroke:#01579b,stroke-width:2px",
          "  classDef root fill:#c8e6c9,stroke:#2e7d32,stroke-width:2px",
          "  classDef leaf fill:#fff9c4,stroke:#f57f17,stroke-width:2px"
        ]

    # Classify nodes
    root_jobs =
      jobs
      |> Enum.filter(fn job -> job.dependencies == [] or is_nil(job.dependencies) end)
      |> Enum.map(fn job -> "job#{job.seq}" end)

    leaf_jobs =
      jobs
      |> Enum.filter(fn job ->
        job_id = job.id
        not Enum.any?(jobs, fn j -> job_id in (j.dependencies || []) end)
      end)
      |> Enum.map(fn job -> "job#{job.seq}" end)

    lines =
      if root_jobs != [] do
        lines ++ ["  class #{Enum.join(root_jobs, ",")} root"]
      else
        lines
      end

    lines =
      if leaf_jobs != [] do
        lines ++ ["  class #{Enum.join(leaf_jobs, ",")} leaf"]
      else
        lines
      end

    lines = lines ++ ["```"]

    Enum.join(lines, "\n")
  end

  @doc """
  Analyze dependency chains in the job DAG.

  Identifies all dependency paths from root to leaf nodes.

  ## Parameters

  - `jobs` - List of Job structs

  ## Returns

  `{:ok, chains}` - List of dependency chain lists
  `{:error, :cycle_detected}` - Cyclic dependency found

  ## Examples

      iex> session = %Prismatic.Orchestrator.Session{id: "sess-1", created_at: DateTime.utc_now() |> DateTime.truncate(:second), metadata: %{}, context: %{}}
      iex> job1 = Prismatic.Orchestrator.Job.new(session.id, 1, :ir_execution, %{})
      iex> job2 = Prismatic.Orchestrator.Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])
      iex> {:ok, chains} = DAGRenderer.analyze_dependency_chains([job1, job2])
      iex> length(chains)
      1
      iex> length(hd(chains))
      2
  """
  @spec analyze_dependency_chains([Job.t()]) ::
          {:ok, [[Job.t()]]} | {:error, :cycle_detected}
  def analyze_dependency_chains(jobs) when is_list(jobs) do
    # Check for cycles first
    case detect_cycles(jobs) do
      {:error, _} = error ->
        error

      :ok ->
        # Find root jobs
        root_jobs =
          Enum.filter(jobs, fn job -> job.dependencies == [] or is_nil(job.dependencies) end)

        # Build all chains from roots to leaves
        chains =
          Enum.flat_map(root_jobs, fn root ->
            find_all_paths(root, jobs, [])
          end)

        {:ok, chains}
    end
  end

  @doc """
  Get execution levels for parallel execution planning.

  Groups jobs by execution level where all jobs in the same level
  can execute in parallel (no dependencies between them).

  ## Parameters

  - `jobs` - List of Job structs

  ## Returns

  `{:ok, levels}` - Map of level number to list of jobs
  `{:error, reason}` - Invalid DAG structure

  ## Examples

      iex> session = %Prismatic.Orchestrator.Session{id: "sess-1", created_at: DateTime.utc_now() |> DateTime.truncate(:second), metadata: %{}, context: %{}}
      iex> job1 = Prismatic.Orchestrator.Job.new(session.id, 1, :ir_execution, %{})
      iex> job2 = Prismatic.Orchestrator.Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])
      iex> job3 = Prismatic.Orchestrator.Job.new(session.id, 3, :ir_execution, %{}, dependencies: [job1.id])
      iex> {:ok, levels} = DAGRenderer.get_execution_levels([job1, job2, job3])
      iex> map_size(levels)
      2
      iex> length(levels[0])
      1
      iex> length(levels[1])
      2
  """
  @spec get_execution_levels([Job.t()]) ::
          {:ok, %{non_neg_integer() => [Job.t()]}} | {:error, term()}
  def get_execution_levels(jobs) when is_list(jobs) do
    # Check for cycles
    case detect_cycles(jobs) do
      {:error, _} = error ->
        error

      :ok ->
        # Build level assignment
        levels = assign_levels(jobs, %{}, 0)
        {:ok, levels}
    end
  end

  @doc """
  Detect cycles in the job DAG.

  ## Parameters

  - `jobs` - List of Job structs

  ## Returns

  `:ok` - No cycles detected
  `{:error, {:cycle_detected, job_ids}}` - Cycle found

  ## Examples

      iex> session = %Prismatic.Orchestrator.Session{id: "sess-1", created_at: DateTime.utc_now() |> DateTime.truncate(:second), metadata: %{}, context: %{}}
      iex> job1 = Prismatic.Orchestrator.Job.new(session.id, 1, :ir_execution, %{})
      iex> job2 = Prismatic.Orchestrator.Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])
      iex> DAGRenderer.detect_cycles([job1, job2])
      :ok
  """
  @spec detect_cycles([Job.t()]) :: :ok | {:error, {:cycle_detected, [String.t()]}}
  def detect_cycles(jobs) when is_list(jobs) do
    job_map = Map.new(jobs, fn job -> {job.id, job} end)

    case find_cycle(jobs, job_map, MapSet.new(), MapSet.new()) do
      nil -> :ok
      cycle_jobs -> {:error, {:cycle_detected, cycle_jobs}}
    end
  end

  # === Private Implementation ===

  @spec build_dependency_map([Job.t()]) :: %{String.t() => [Job.t()]}
  defp build_dependency_map(jobs) do
    Enum.reduce(jobs, %{}, fn job, acc ->
      # For each job, find all jobs that depend on it
      dependents =
        Enum.filter(jobs, fn j ->
          job.id in (j.dependencies || [])
        end)

      Map.put(acc, job.id, dependents)
    end)
  end

  @spec render_job_tree(Job.t(), [Job.t()], map(), non_neg_integer(), boolean(), boolean()) :: [
          String.t()
        ]
  defp render_job_tree(job, _all_jobs, dep_map, indent, show_metadata, compact) do
    prefix = String.duplicate("  ", indent)
    branch = if indent == 0, do: "", else: "└─ "

    # Format job info
    job_info = format_job_info(job, show_metadata, compact)

    lines = [prefix <> branch <> job_info]

    # Render children (jobs that depend on this one)
    children = Map.get(dep_map, job.id, [])

    child_lines =
      Enum.flat_map(children, fn child ->
        render_job_tree(child, [], dep_map, indent + 1, show_metadata, compact)
      end)

    lines ++ child_lines
  end

  @spec format_job_info(Job.t(), boolean(), boolean()) :: String.t()
  defp format_job_info(job, show_metadata, compact) do
    base = "[#{job.seq}] :#{job.type}"

    if compact or not show_metadata do
      base
    else
      task = get_in(job.payload, [:task]) || "unknown"
      priority = job.priority || :normal
      "#{base} (task: #{task}, priority: #{priority})"
    end
  end

  @spec build_mermaid_label(Job.t(), boolean()) :: String.t()
  defp build_mermaid_label(job, show_metadata) do
    base = "[#{job.seq}] #{job.type}"

    if show_metadata do
      task = get_in(job.payload, [:task]) || "unknown"
      "#{base}<br/>#{task}"
    else
      base
    end
  end

  @spec find_all_paths(Job.t(), [Job.t()], [Job.t()]) :: [[Job.t()]]
  defp find_all_paths(job, all_jobs, current_path) do
    new_path = current_path ++ [job]

    # Find jobs that depend on this job
    dependents =
      Enum.filter(all_jobs, fn j ->
        job.id in (j.dependencies || [])
      end)

    case dependents do
      [] ->
        # Leaf node - return the complete path
        [new_path]

      deps ->
        # Continue building paths through each dependent
        Enum.flat_map(deps, fn dep ->
          find_all_paths(dep, all_jobs, new_path)
        end)
    end
  end

  @spec assign_levels([Job.t()], %{non_neg_integer() => [Job.t()]}, non_neg_integer()) :: %{
          non_neg_integer() => [Job.t()]
        }
  defp assign_levels([], levels, _current_level), do: levels

  defp assign_levels(remaining_jobs, levels, current_level) do
    completed_ids =
      levels
      |> Map.values()
      |> List.flatten()
      |> Enum.map(& &1.id)
      |> MapSet.new()

    # Jobs ready for current level (all dependencies completed)
    ready_jobs =
      Enum.filter(remaining_jobs, fn job ->
        deps = job.dependencies || []
        Enum.all?(deps, fn dep_id -> MapSet.member?(completed_ids, dep_id) end)
      end)

    case ready_jobs do
      [] ->
        # No more jobs can be scheduled - check if all done
        if remaining_jobs == [] do
          levels
        else
          # There are jobs left but none are ready - possible cycle or missing dependency
          levels
        end

      jobs ->
        # Add ready jobs to current level
        new_levels = Map.put(levels, current_level, jobs)

        # Remove scheduled jobs from remaining
        new_remaining = remaining_jobs -- jobs

        # Continue with next level
        assign_levels(new_remaining, new_levels, current_level + 1)
    end
  end

  @spec find_cycle([Job.t()], map(), MapSet.t(), MapSet.t()) :: [String.t()] | nil
  defp find_cycle([], _job_map, _visited, _rec_stack), do: nil

  defp find_cycle([job | rest], job_map, visited, rec_stack) do
    if MapSet.member?(visited, job.id) do
      find_cycle(rest, job_map, visited, rec_stack)
    else
      case dfs_cycle(job, job_map, visited, rec_stack, []) do
        nil -> find_cycle(rest, job_map, MapSet.put(visited, job.id), rec_stack)
        cycle -> cycle
      end
    end
  end

  @spec dfs_cycle(Job.t(), map(), MapSet.t(), MapSet.t(), [String.t()]) :: [String.t()] | nil
  defp dfs_cycle(job, job_map, visited, rec_stack, path) do
    if MapSet.member?(rec_stack, job.id) do
      # Cycle detected
      Enum.reverse([job.id | path])
    else
      new_visited = MapSet.put(visited, job.id)
      new_rec_stack = MapSet.put(rec_stack, job.id)
      new_path = [job.id | path]

      # Check dependencies
      deps = job.dependencies || []

      Enum.reduce_while(deps, nil, fn dep_id, _acc ->
        case Map.get(job_map, dep_id) do
          nil ->
            {:cont, nil}

          dep_job ->
            case dfs_cycle(dep_job, job_map, new_visited, new_rec_stack, new_path) do
              nil -> {:cont, nil}
              cycle -> {:halt, cycle}
            end
        end
      end)
    end
  end
end
