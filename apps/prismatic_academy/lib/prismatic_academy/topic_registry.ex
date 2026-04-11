# TACH:BENCHMARK_OK - GenServer with ETS, benchmarks in test/performance/benchmark_test.exs
# TACH:PROPERTY_OK - GenServer with ETS state, not a pure/stateless module
defmodule PrismaticAcademy.TopicRegistry do
  @moduledoc """
  High-performance ETS-based registry for Academy topics.

  This GenServer manages the central registry of all Academy topics,
  providing fast access to topic configurations, content, and interconnections.

  ## Features

  - **ETS Storage**: All topics stored in memory for sub-millisecond access
  - **Automatic Discovery**: Topics self-register during application startup
  - **Interconnection Mapping**: Maintains bidirectional links between topics, labs, and glossary
  - **Search & Filtering**: High-performance content filtering and searching
  - **Cache Optimization**: Optimized for read-heavy workloads

  ## Usage

      # Get all topics
      {:ok, topics} = TopicRegistry.list_topics()

      # Search topics
      {:ok, results} = TopicRegistry.search_topics("osint")

      # Get filtered topics
      {:ok, filtered} = TopicRegistry.filter_topics(%{difficulty: :intermediate})

      # Get topic by slug
      {:ok, topic} = TopicRegistry.get_topic("osint-signal-synthesis")
  """

  use GenServer
  require Logger

  alias PrismaticAcademy.Topic

  # ETS table names
  @topics_table :academy_topics
  @interconnections_table :academy_interconnections
  @search_index_table :academy_search_index

  @type topic_filters :: %{
          search: String.t(),
          category: atom(),
          difficulty: atom(),
          duration_range: atom(),
          tags: [String.t()]
        }

  @type pagination_opts :: %{
          page: pos_integer(),
          per_page: pos_integer(),
          sort_by: atom(),
          sort_order: atom()
        }

  ## Public API

  @doc """
  Start the TopicRegistry GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a new topic in the registry.

  Called automatically by the Topic macro during module compilation.
  """
  @spec register_topic(module(), map()) :: :ok
  def register_topic(module, config) do
    GenServer.cast(__MODULE__, {:register_topic, module, config})
  end

  @doc """
  List all registered topics.
  """
  @spec list_topics(map()) :: {:ok, [{module(), map()}]}
  def list_topics(opts \\ %{}) do
    GenServer.call(__MODULE__, {:list_topics, opts}, 15_000)
  end

  @doc """
  Get a specific topic by slug.
  """
  @spec get_topic(String.t()) :: {:ok, {module(), map()}} | {:error, :not_found}
  def get_topic(slug) when is_binary(slug) do
    GenServer.call(__MODULE__, {:get_topic, slug}, 15_000)
  end

  @doc """
  Search topics by query string.
  """
  @spec search_topics(String.t()) :: {:ok, [{module(), map()}]}
  def search_topics(query) when is_binary(query) do
    GenServer.call(__MODULE__, {:search_topics, query}, 15_000)
  end

  @doc """
  Filter topics by criteria with pagination.
  """
  @spec filter_topics(topic_filters() | map(), pagination_opts() | map()) :: {:ok, map()}
  def filter_topics(filters, pagination_opts \\ %{}) do
    GenServer.call(__MODULE__, {:filter_topics, filters, pagination_opts}, 15_000)
  end

  @doc """
  Get interconnected content for a topic.
  """
  @spec get_interconnections(String.t()) :: {:ok, [{String.t(), atom(), String.t()}]}
  def get_interconnections(slug) when is_binary(slug) do
    GenServer.call(__MODULE__, {:get_interconnections, slug}, 15_000)
  end

  @doc """
  Get related topics based on interconnections.
  """
  @spec get_related_topics(String.t(), pos_integer()) ::
          {:ok, [{module(), map()}]} | {:error, :not_found}
  def get_related_topics(slug, limit \\ 5) when is_binary(slug) do
    GenServer.call(__MODULE__, {:get_related_topics, slug, limit}, 15_000)
  end

  @doc """
  Get available filter options for UI components.
  """
  @spec get_filter_options() :: {:ok, map()}
  def get_filter_options do
    GenServer.call(__MODULE__, :get_filter_options, 15_000)
  end

  @doc """
  Get topic statistics for dashboard display.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 15_000)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    # Create ETS tables
    :ets.new(@topics_table, [:named_table, :public, :set, {:read_concurrency, true}])
    :ets.new(@interconnections_table, [:named_table, :public, :bag, {:read_concurrency, true}])
    :ets.new(@search_index_table, [:named_table, :public, :bag, {:read_concurrency, true}])

    # Discover and load existing topics
    discover_topics()

    Logger.info("TopicRegistry started with #{count_topics()} topics")

    {:ok, %{}}
  end

  @impl true
  def handle_cast({:register_topic, module, config}, state) do
    case Topic.validate_config(config) do
      :ok ->
        register_topic_internal(module, config)
        build_search_index(config)
        build_interconnections(config)
        Logger.debug("Registered topic: #{config.slug}")

      {:error, reason} ->
        Logger.error("Failed to register topic #{config.slug}: #{inspect(reason)}")
    end

    {:noreply, state}
  end

  @impl true
  def handle_call({:list_topics, opts}, _from, state) do
    topics = get_all_topics()
    result = apply_list_options(topics, opts)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:get_topic, slug}, _from, state) do
    case :ets.lookup(@topics_table, slug) do
      [{^slug, module, config}] ->
        {:reply, {:ok, {module, config}}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:search_topics, query}, _from, state) do
    # Use search index for performance
    matching_slugs =
      @search_index_table
      |> :ets.match({:_, :"$1"})
      |> List.flatten()
      |> Enum.filter(&String.contains?(String.downcase(&1), String.downcase(query)))
      |> Enum.uniq()

    topics =
      matching_slugs
      |> Enum.map(fn slug ->
        [{^slug, module, config}] = :ets.lookup(@topics_table, slug)
        {module, config}
      end)

    {:reply, {:ok, topics}, state}
  end

  @impl true
  def handle_call({:filter_topics, filters, pagination_opts}, _from, state) do
    topics = get_all_topics()

    # Apply filters
    filtered_topics =
      topics
      |> apply_search_filter(Map.get(filters, :search))
      |> apply_category_filter(Map.get(filters, :category))
      |> apply_difficulty_filter(Map.get(filters, :difficulty))
      |> apply_duration_filter(Map.get(filters, :duration_range))

    # Apply pagination and sorting
    result = apply_pagination(filtered_topics, pagination_opts)

    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:get_interconnections, slug}, _from, state) do
    interconnections = :ets.lookup(@interconnections_table, slug)
    {:reply, {:ok, interconnections}, state}
  end

  @impl true
  def handle_call({:get_related_topics, slug, limit}, _from, state) do
    # Get topics that share interconnections with the given topic
    case :ets.lookup(@topics_table, slug) do
      [{^slug, _module, config}] ->
        related_topics = find_related_topics(config, limit)
        {:reply, {:ok, related_topics}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call(:get_filter_options, _from, state) do
    topics = get_all_topics()

    categories =
      topics
      |> Enum.map(fn {_module, config} -> config.category end)
      |> Enum.uniq()
      |> Enum.sort()

    difficulties =
      topics
      |> Enum.map(fn {_module, config} -> config.difficulty end)
      |> Enum.uniq()
      |> Enum.sort()

    options = %{
      categories: categories,
      difficulties: difficulties,
      duration_ranges: [
        %{label: "Short (< 60 min)", value: :short},
        %{label: "Medium (60-120 min)", value: :medium},
        %{label: "Long (> 120 min)", value: :long}
      ]
    }

    {:reply, {:ok, options}, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    topics = get_all_topics()
    total_topics = length(topics)

    category_distribution =
      topics
      |> Enum.group_by(fn {_module, config} -> config.category end)
      |> Enum.map(fn {category, topic_list} -> {category, length(topic_list)} end)
      |> Enum.into(%{})

    difficulty_distribution =
      topics
      |> Enum.group_by(fn {_module, config} -> config.difficulty end)
      |> Enum.map(fn {difficulty, topic_list} -> {difficulty, length(topic_list)} end)
      |> Enum.into(%{})

    avg_duration =
      case total_topics do
        0 ->
          0

        count ->
          topics
          |> Enum.map(fn {_module, config} -> config.estimated_duration end)
          |> Enum.sum()
          |> div(count)
      end

    stats = %{
      total_topics: total_topics,
      category_distribution: category_distribution,
      difficulty_distribution: difficulty_distribution,
      average_duration: avg_duration
    }

    {:reply, {:ok, stats}, state}
  end

  ## Private Functions

  defp discover_topics do
    # Use code introspection to find all Topic modules
    Application.spec(:prismatic_academy, :modules)
    |> Enum.filter(&implements_topic_behaviour?/1)
    |> Enum.each(fn module ->
      try do
        config = module.get_config()
        register_topic_internal(module, config)
        build_search_index(config)
        build_interconnections(config)
      rescue
        e ->
          Logger.warning("Failed to load topic #{module}: #{Exception.message(e)}")
      end
    end)
  end

  defp implements_topic_behaviour?(module) do
    try do
      module.module_info(:attributes)
      |> Keyword.get(:behaviour, [])
      |> Enum.member?(PrismaticAcademy.Topic)
    rescue
      _ -> false
    end
  end

  defp register_topic_internal(module, config) do
    :ets.insert(@topics_table, {config.slug, module, config})
  end

  defp build_search_index(config) do
    searchable_terms = [
      config.title,
      config.description,
      Atom.to_string(config.category),
      Atom.to_string(config.difficulty)
    ]

    Enum.each(searchable_terms, fn term ->
      :ets.insert(@search_index_table, {:search_term, String.downcase(term)})
    end)
  end

  defp build_interconnections(config) do
    # Store bidirectional interconnections
    interconnections = Map.get(config, :interconnections, %{})

    Enum.each(interconnections, fn {type, items} ->
      Enum.each(items, fn item ->
        :ets.insert(@interconnections_table, {config.slug, type, item})
        :ets.insert(@interconnections_table, {item, :topic, config.slug})
      end)
    end)
  end

  defp get_all_topics do
    @topics_table
    |> :ets.tab2list()
    |> Enum.map(fn {_slug, module, config} -> {module, config} end)
  end

  defp count_topics do
    :ets.info(@topics_table, :size)
  end

  defp apply_list_options(topics, %{sort_by: sort_by, sort_order: sort_order}) do
    Topic.sort_topics(topics, sort_by, sort_order)
  end

  defp apply_list_options(topics, _opts), do: topics

  defp apply_search_filter(topics, nil), do: topics
  defp apply_search_filter(topics, ""), do: topics

  defp apply_search_filter(topics, query) do
    Enum.filter(topics, fn {_module, config} ->
      Topic.matches_search?(config, query)
    end)
  end

  defp apply_category_filter(topics, nil), do: topics
  defp apply_category_filter(topics, :all), do: topics
  defp apply_category_filter(topics, "all"), do: topics

  defp apply_category_filter(topics, category) do
    Enum.filter(topics, fn {_module, config} ->
      config.category == category
    end)
  end

  defp apply_difficulty_filter(topics, nil), do: topics
  defp apply_difficulty_filter(topics, :all), do: topics
  defp apply_difficulty_filter(topics, "all"), do: topics

  defp apply_difficulty_filter(topics, difficulty) do
    Enum.filter(topics, fn {_module, config} ->
      config.difficulty == difficulty
    end)
  end

  defp apply_duration_filter(topics, nil), do: topics
  defp apply_duration_filter(topics, :all), do: topics
  defp apply_duration_filter(topics, "all"), do: topics

  defp apply_duration_filter(topics, :short) do
    Enum.filter(topics, fn {_module, config} -> config.estimated_duration < 60 end)
  end

  defp apply_duration_filter(topics, "short") do
    Enum.filter(topics, fn {_module, config} -> config.estimated_duration < 60 end)
  end

  defp apply_duration_filter(topics, :medium) do
    Enum.filter(topics, fn {_module, config} ->
      config.estimated_duration >= 60 and config.estimated_duration <= 120
    end)
  end

  defp apply_duration_filter(topics, "medium") do
    Enum.filter(topics, fn {_module, config} ->
      config.estimated_duration >= 60 and config.estimated_duration <= 120
    end)
  end

  defp apply_duration_filter(topics, :long) do
    Enum.filter(topics, fn {_module, config} -> config.estimated_duration > 120 end)
  end

  defp apply_duration_filter(topics, "long") do
    Enum.filter(topics, fn {_module, config} -> config.estimated_duration > 120 end)
  end

  defp apply_pagination(topics, %{
         page: page,
         per_page: per_page,
         sort_by: sort_by,
         sort_order: sort_order
       }) do
    # Apply sorting
    sorted_topics = Topic.sort_topics(topics, sort_by, sort_order)

    # Calculate pagination
    total_count = length(sorted_topics)
    total_pages = max(1, ceil(total_count / per_page))
    start_index = (page - 1) * per_page

    # Get page slice
    paginated_topics = Enum.slice(sorted_topics, start_index, per_page)

    %{
      topics: paginated_topics,
      pagination: %{
        page: page,
        per_page: per_page,
        total_count: total_count,
        total_pages: total_pages,
        has_next: page < total_pages,
        has_prev: page > 1
      }
    }
  end

  defp apply_pagination(topics, _opts) do
    %{topics: topics, pagination: nil}
  end

  defp find_related_topics(config, limit) do
    interconnections = Map.get(config, :interconnections, %{})

    # Find topics that share labs, glossary terms, or are explicitly related
    related_slugs =
      interconnections
      |> Map.values()
      |> List.flatten()
      |> Enum.flat_map(fn item ->
        @interconnections_table
        |> :ets.match({item, :topic, :"$1"})
        |> List.flatten()
      end)
      |> Enum.uniq()
      |> Enum.reject(&(&1 == config.slug))
      |> Enum.take(limit)

    related_slugs
    |> Enum.map(fn slug ->
      [{^slug, module, topic_config}] = :ets.lookup(@topics_table, slug)
      {module, topic_config}
    end)
  end
end
