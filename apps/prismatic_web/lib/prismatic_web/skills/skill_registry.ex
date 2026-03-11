defmodule PrismaticWeb.Skills.SkillRegistry do
  @moduledoc """
  ETS-based registry for sub-millisecond skill lookup and management.

  Provides automatic skill registration at compile time and fast runtime queries
  for skills, categories, dependencies, and usage analytics.
  """

  use GenServer
  require Logger

  # ETS table names for skills data
  @skills_table :skills_registry
  @categories_table :skills_categories
  @dependencies_table :skills_dependencies
  @execution_history_table :skills_execution_history

  ## Public API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Registers a skill module after compilation (called by @after_compile hook).
  """
  def register_skill(env, _bytecode) do
    module = env.module

    # Only register modules that implement the Skill behaviour
    if skill_module?(module) do
      try do
        skill_data = build_skill_data(module)
        :ets.insert(@skills_table, {skill_data.slug, skill_data})
        register_category(skill_data.category, skill_data.slug)
        register_dependencies(skill_data.slug, skill_data.dependencies)

        Logger.debug("Registered skill: #{skill_data.slug}")
      rescue
        error ->
          Logger.warning("Failed to register skill #{module}: #{inspect(error)}")
      end
    end
  end

  @doc """
  Lists all skills with optional filtering.

  ## Options
    - `:category` - Filter by category (:core, :specialized, :foundation)
    - `:authority_level` - Filter by authority level (:cosmic, :enterprise, :technical, :foundation)
    - `:min_usage_frequency` - Minimum usage frequency (0.0-1.0)
    - `:search` - Search term for name or description
    - `:limit` - Maximum number of results
    - `:sort_by` - Sort field (:name, :usage_frequency, :category)
    - `:sort_order` - Sort order (:asc, :desc)

  ## Examples
      iex> list_skills()
      [%{slug: "archer-supreme-operations", name: "Archer Supreme Operations", ...}, ...]

      iex> list_skills(%{category: :core, sort_by: :usage_frequency, sort_order: :desc})
      [%{slug: "archer-supreme-operations", usage_frequency: 0.591, ...}, ...]
  """
  def list_skills(filters \\ %{}) do
    @skills_table
    |> :ets.tab2list()
    |> Enum.map(fn {_key, skill_data} -> skill_data end)
    |> apply_filters(filters)
    |> apply_search(Map.get(filters, :search))
    |> apply_sorting(Map.get(filters, :sort_by, :name), Map.get(filters, :sort_order, :asc))
    |> apply_limit(Map.get(filters, :limit))
  end

  @doc """
  Gets a single skill by slug.

  ## Examples
      iex> get_skill("archer-supreme-operations")
      {:ok, %{slug: "archer-supreme-operations", name: "Archer Supreme Operations", ...}}

      iex> get_skill("non-existent")
      {:error, :not_found}
  """
  def get_skill(slug) when is_binary(slug) do
    case :ets.lookup(@skills_table, slug) do
      [{^slug, skill_data}] -> {:ok, skill_data}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Gets skill dependencies for a given skill slug.
  Returns both direct and transitive dependencies.
  """
  def get_dependencies(skill_slug) do
    case :ets.lookup(@dependencies_table, skill_slug) do
      [{^skill_slug, dependencies}] ->
        # Get transitive dependencies
        transitive = get_transitive_dependencies(dependencies, MapSet.new())
        %{
          direct: dependencies,
          transitive: MapSet.to_list(transitive),
          all: MapSet.to_list(MapSet.union(MapSet.new(dependencies), transitive))
        }

      [] ->
        %{direct: [], transitive: [], all: []}
    end
  end

  @doc """
  Lists all available categories with skill counts.
  """
  def list_categories do
    @categories_table
    |> :ets.tab2list()
    |> Enum.map(fn {category, skills} ->
      %{
        category: category,
        name: PrismaticWeb.Skills.Skill.category_text(category),
        count: length(skills),
        skills: skills
      }
    end)
    |> Enum.sort_by(& &1.count, :desc)
  end

  @doc """
  Gets skills statistics and analytics.
  """
  def get_statistics do
    all_skills = list_skills()
    total_count = length(all_skills)

    %{
      total_skills: total_count,
      by_category: get_category_stats(),
      by_authority_level: get_authority_stats(),
      average_usage_frequency: calculate_average_usage(all_skills),
      most_used: get_most_used_skills(5),
      dependency_graph: build_dependency_graph()
    }
  end

  @doc """
  Records skill execution for analytics.
  """
  def record_execution(skill_slug, user_id, execution_time_ms, success \\ true) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)

    execution_record = %{
      skill_slug: skill_slug,
      user_id: user_id,
      timestamp: timestamp,
      execution_time_ms: execution_time_ms,
      success: success
    }

    :ets.insert(@execution_history_table, {timestamp, execution_record})
  end

  @doc """
  Gets execution history for analytics.
  """
  def get_execution_history(opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    skill_slug = Keyword.get(opts, :skill_slug)

    @execution_history_table
    |> :ets.tab2list()
    |> Enum.map(fn {_timestamp, record} -> record end)
    |> maybe_filter_by_skill(skill_slug)
    |> Enum.sort_by(& &1.timestamp, :desc)
    |> Enum.take(limit)
  end

  ## GenServer Implementation

  def init(opts) do
    # Create ETS tables for fast access
    :ets.new(@skills_table, [:named_table, :public, :set, read_concurrency: true])
    :ets.new(@categories_table, [:named_table, :public, :set, read_concurrency: true])
    :ets.new(@dependencies_table, [:named_table, :public, :set, read_concurrency: true])
    :ets.new(@execution_history_table, [:named_table, :public, :bag, read_concurrency: true])

    # Load existing skills from filesystem if requested
    if Keyword.get(opts, :load_from_files, true) do
      GenServer.cast(self(), :load_skills_from_files)
    end

    {:ok, %{}}
  end

  def handle_cast(:load_skills_from_files, state) do
    load_skills_from_markdown_files()
    {:noreply, state}
  end

  def handle_call({:get_skill, slug}, _from, state) do
    result = get_skill(slug)
    {:reply, result, state}
  end

  def handle_call(:get_statistics, _from, state) do
    stats = get_statistics()
    {:reply, stats, state}
  end

  ## Private Functions

  defp skill_module?(module) do
    # Check if module implements Skill behaviour
    behaviours = module.module_info(:attributes) |> Keyword.get(:behaviour, [])
    PrismaticWeb.Skills.Skill in behaviours
  rescue
    _ -> false
  end

  defp build_skill_data(module) do
    %{
      slug: module.slug(),
      module: module,
      name: module.name(),
      description: module.description(),
      category: module.category(),
      authority_level: module.authority_level(),
      usage_frequency: module.usage_frequency(),
      dependencies: module.dependencies(),
      patterns: if(function_exported?(module, :patterns, 0), do: module.patterns(), else: []),
      commands: if(function_exported?(module, :commands, 0), do: module.commands(), else: []),
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }
  end

  defp register_category(category, skill_slug) do
    case :ets.lookup(@categories_table, category) do
      [{^category, existing_skills}] ->
        updated_skills = [skill_slug | existing_skills] |> Enum.uniq()
        :ets.insert(@categories_table, {category, updated_skills})

      [] ->
        :ets.insert(@categories_table, {category, [skill_slug]})
    end
  end

  defp register_dependencies(skill_slug, dependencies) do
    :ets.insert(@dependencies_table, {skill_slug, dependencies})
  end

  defp apply_filters(skills, filters) do
    Enum.filter(skills, fn skill ->
      Enum.all?(filters, fn
        {:category, category} -> skill.category == category
        {:authority_level, level} -> skill.authority_level == level
        {:min_usage_frequency, min_freq} -> skill.usage_frequency >= min_freq
        {_key, _value} -> true
      end)
    end)
  end

  defp apply_search(skills, nil), do: skills
  defp apply_search(skills, ""), do: skills

  defp apply_search(skills, search_term) do
    search_lower = String.downcase(search_term)

    Enum.filter(skills, fn skill ->
      String.contains?(String.downcase(skill.name), search_lower) or
        String.contains?(String.downcase(skill.description), search_lower) or
        String.contains?(skill.slug, search_lower)
    end)
  end

  defp apply_sorting(skills, sort_by, sort_order) do
    sorted = Enum.sort_by(skills, &Map.get(&1, sort_by))

    case sort_order do
      :desc -> Enum.reverse(sorted)
      :asc -> sorted
    end
  end

  defp apply_limit(skills, nil), do: skills
  defp apply_limit(skills, limit), do: Enum.take(skills, limit)

  defp get_transitive_dependencies(dependencies, visited) do
    Enum.reduce(dependencies, visited, fn dep, acc ->
      if MapSet.member?(acc, dep) do
        acc
      else
        acc = MapSet.put(acc, dep)

        case :ets.lookup(@dependencies_table, dep) do
          [{^dep, nested_deps}] ->
            get_transitive_dependencies(nested_deps, acc)

          [] ->
            acc
        end
      end
    end)
  end

  defp get_category_stats do
    @categories_table
    |> :ets.tab2list()
    |> Enum.map(fn {category, skills} ->
      {category, length(skills)}
    end)
    |> Map.new()
  end

  defp get_authority_stats do
    list_skills()
    |> Enum.group_by(& &1.authority_level)
    |> Enum.map(fn {level, skills} -> {level, length(skills)} end)
    |> Map.new()
  end

  defp calculate_average_usage(skills) do
    if length(skills) > 0 do
      total_usage = Enum.sum(Enum.map(skills, & &1.usage_frequency))
      total_usage / length(skills)
    else
      0.0
    end
  end

  defp get_most_used_skills(count) do
    list_skills()
    |> Enum.sort_by(& &1.usage_frequency, :desc)
    |> Enum.take(count)
  end

  defp build_dependency_graph do
    @dependencies_table
    |> :ets.tab2list()
    |> Map.new()
  end

  defp maybe_filter_by_skill(records, nil), do: records

  defp maybe_filter_by_skill(records, skill_slug) do
    Enum.filter(records, &(&1.skill_slug == skill_slug))
  end

  defp load_skills_from_markdown_files do
    skills_dir = Path.join([__DIR__, "../../../../../.claude/skills"])

    if File.exists?(skills_dir) do
      skills_dir
      |> File.ls!()
      |> Enum.filter(&String.ends_with?(&1, ".md"))
      |> Enum.each(&load_skill_from_file/1)
    end
  end

  defp load_skill_from_file(_filename) do
    # Implementation for loading skills from markdown files
    # This would parse the .claude/skills/*.md files and create skill data
    # For now, we'll rely on module-based registration
    :ok
  end
end