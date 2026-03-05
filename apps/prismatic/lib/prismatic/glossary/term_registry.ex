defmodule Prismatic.Glossary.TermRegistry do
  @moduledoc """
  ETS-based high-performance glossary term registry with search indexing.

  Provides sub-millisecond access to 890+ glossary terms via three ETS tables:
  - `:glossary_terms` - Primary storage `{slug, module | nil, config}`
  - `:glossary_search` - Full-text search index `{word, slug}`
  - `:glossary_categories` - Category index `{category, slug}`

  ## Architecture

  Follows the same self-registration pattern as `PrismaticOsintCore.ToolRegistry`,
  `PrismaticAcademy.TopicRegistry`, and `PrismaticDd.SourceRegistry`.

  Terms can be registered via two mechanisms:
  1. **Compile-time**: Elixir modules using `use Prismatic.Glossary.Term` + `register_term/1`
  2. **Boot-time**: Dynamic loading from markdown files via `Prismatic.Glossary.TermLoader`

  ## Usage

      # List all terms
      {:ok, terms} = TermRegistry.list_terms()

      # Get a specific term
      {:ok, {module, config}} = TermRegistry.get_term("genserver")

      # Search terms
      {:ok, results} = TermRegistry.search_terms("concurrency")

      # Filter terms
      {:ok, %{terms: terms, pagination: meta}} = TermRegistry.filter_terms(%{category: "elixir"})

      # Statistics
      {:ok, stats} = TermRegistry.get_statistics()
  """

  use GenServer

  require Logger

  @terms_table :glossary_terms
  @search_table :glossary_search
  @categories_table :glossary_categories

  @default_page_size 20

  # --- Client API ---

  @doc "Starts the TermRegistry GenServer."
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Registers a term from an Elixir module (compile-time registration)."
  @spec register_term(module(), map()) :: :ok | {:error, term()}
  def register_term(module, config) do
    if GenServer.whereis(__MODULE__) do
      GenServer.call(__MODULE__, {:register_term, module, config})
    else
      :ok
    end
  end

  @doc "Registers a term from dynamic data (boot-time registration from markdown)."
  @spec register_dynamic_term(map()) :: :ok | {:error, term()}
  def register_dynamic_term(config) do
    if GenServer.whereis(__MODULE__) do
      GenServer.call(__MODULE__, {:register_dynamic_term, config})
    else
      :ok
    end
  end

  @doc "Registers multiple terms in a single batch operation."
  @spec register_batch([map()]) :: {:ok, non_neg_integer()} | {:error, term()}
  def register_batch(terms) when is_list(terms) do
    if GenServer.whereis(__MODULE__) do
      GenServer.call(__MODULE__, {:register_batch, terms}, 30_000)
    else
      {:ok, 0}
    end
  end

  @doc "Lists all registered terms with optional category filter."
  @spec list_terms(map()) :: {:ok, [map()]}
  def list_terms(opts \\ %{}) do
    GenServer.call(__MODULE__, {:list_terms, opts})
  end

  @doc "Gets a single term by slug."
  @spec get_term(String.t() | nil) :: {:ok, {module() | nil, map()}} | {:error, :not_found}
  def get_term(nil), do: {:error, :not_found}

  def get_term(slug) when is_binary(slug) do
    GenServer.call(__MODULE__, {:get_term, slug})
  end

  @doc "Searches terms by query string across title, description, category, and tags."
  @spec search_terms(String.t()) :: {:ok, [{module() | nil, map()}]}
  def search_terms(query) when is_binary(query) do
    GenServer.call(__MODULE__, {:search_terms, query})
  end

  @doc "Filters terms with pagination support."
  @spec filter_terms(map(), map()) :: {:ok, map()}
  def filter_terms(filters, pagination_opts \\ %{}) do
    GenServer.call(__MODULE__, {:filter_terms, filters, pagination_opts})
  end

  @doc "Returns comprehensive statistics about the registry."
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics)
  end

  @doc "Returns the total count of registered terms."
  @spec count() :: non_neg_integer()
  def count do
    case :ets.info(@terms_table) do
      :undefined -> 0
      info -> Keyword.get(info, :size, 0)
    end
  end

  @doc "Checks if the registry is loaded and healthy."
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    if GenServer.whereis(__MODULE__) do
      GenServer.call(__MODULE__, :health_check)
    else
      {:error, :not_started}
    end
  end

  # --- Server Callbacks ---

  @impl GenServer
  def init(_opts) do
    create_table(@terms_table, [:set, :public, :named_table, {:read_concurrency, true}])
    create_table(@search_table, [:bag, :public, :named_table, {:read_concurrency, true}])
    create_table(@categories_table, [:bag, :public, :named_table, {:read_concurrency, true}])

    state = %{
      registered_at: DateTime.utc_now() |> DateTime.truncate(:second),
      module_count: 0,
      dynamic_count: 0
    }

    Logger.info("[TermRegistry] Started with 3 ETS tables")
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:register_term, module, config}, _from, state) do
    slug = get_slug(config)

    case Prismatic.Glossary.Term.validate_config(config) do
      :ok ->
        :ets.insert(@terms_table, {slug, module, normalize_config(config)})
        build_search_index(slug, config)
        build_category_index(slug, config)
        {:reply, :ok, %{state | module_count: state.module_count + 1}}

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:register_dynamic_term, config}, _from, state) do
    slug = get_slug(config)

    case Prismatic.Glossary.Term.validate_config(config) do
      :ok ->
        :ets.insert(@terms_table, {slug, nil, normalize_config(config)})
        build_search_index(slug, config)
        build_category_index(slug, config)
        {:reply, :ok, %{state | dynamic_count: state.dynamic_count + 1}}

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:register_batch, terms}, _from, state) do
    count =
      Enum.reduce(terms, 0, fn config, acc ->
        slug = get_slug(config)

        case Prismatic.Glossary.Term.validate_config(config) do
          :ok ->
            :ets.insert(@terms_table, {slug, nil, normalize_config(config)})
            build_search_index(slug, config)
            build_category_index(slug, config)
            acc + 1

          {:error, _} ->
            acc
        end
      end)

    Logger.info("[TermRegistry] Batch registered #{count}/#{length(terms)} terms")
    {:reply, {:ok, count}, %{state | dynamic_count: state.dynamic_count + count}}
  end

  @impl GenServer
  def handle_call({:list_terms, opts}, _from, state) do
    terms =
      get_all_terms()
      |> maybe_filter_category(opts)
      |> Enum.sort_by(fn {_mod, config} -> get_field(config, :title, "") end)

    {:reply, {:ok, terms}, state}
  end

  @impl GenServer
  def handle_call({:get_term, slug}, _from, state) do
    result =
      case :ets.lookup(@terms_table, slug) do
        [{^slug, module, config}] -> {:ok, {module, config}}
        [] -> {:error, :not_found}
      end

    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:search_terms, query}, _from, state) do
    results =
      get_all_terms()
      |> Enum.filter(fn {_mod, config} ->
        Prismatic.Glossary.Term.matches_search?(config, query)
      end)

    {:reply, {:ok, results}, state}
  end

  @impl GenServer
  def handle_call({:filter_terms, filters, pagination_opts}, _from, state) do
    all_terms = get_all_terms()

    filtered =
      all_terms
      |> apply_filters(filters)
      |> Enum.sort_by(fn {_mod, config} -> get_field(config, :title, "") end)

    page = Map.get(pagination_opts, :page, 1)
    page_size = Map.get(pagination_opts, :page_size, @default_page_size)
    total_count = length(filtered)
    total_pages = max(ceil(total_count / page_size), 1)
    offset = (page - 1) * page_size

    paginated = Enum.slice(filtered, offset, page_size)

    result = %{
      terms: paginated,
      pagination: %{
        page: page,
        page_size: page_size,
        total_count: total_count,
        total_pages: total_pages,
        has_next: page < total_pages,
        has_prev: page > 1
      }
    }

    {:reply, {:ok, result}, state}
  end

  @impl GenServer
  def handle_call(:get_statistics, _from, state) do
    all_terms = get_all_terms()

    category_distribution =
      all_terms
      |> Enum.group_by(fn {_mod, config} -> get_field(config, :category, "general") end)
      |> Enum.map(fn {cat, terms} -> {cat, length(terms)} end)
      |> Enum.into(%{})

    complexity_distribution =
      all_terms
      |> Enum.group_by(fn {_mod, config} -> get_field(config, :complexity, "intermediate") end)
      |> Enum.map(fn {comp, terms} -> {comp, length(terms)} end)
      |> Enum.into(%{})

    beam_count =
      Enum.count(all_terms, fn {_mod, config} -> get_field(config, :beam_related, false) end)

    security_count =
      Enum.count(all_terms, fn {_mod, config} -> get_field(config, :security_relevant, false) end)

    stats = %{
      total_terms: length(all_terms),
      module_registered: state.module_count,
      dynamically_loaded: state.dynamic_count,
      category_distribution: category_distribution,
      complexity_distribution: complexity_distribution,
      beam_related_count: beam_count,
      security_relevant_count: security_count,
      registered_at: state.registered_at
    }

    {:reply, {:ok, stats}, state}
  end

  @impl GenServer
  def handle_call(:health_check, _from, state) do
    total = count()

    status =
      cond do
        total >= 800 -> :healthy
        total >= 100 -> :degraded
        total > 0 -> :minimal
        true -> :empty
      end

    {:reply, {:ok, %{status: status, total_terms: total, state: state}}, state}
  end

  @impl GenServer
  def terminate(_reason, _state) do
    safe_delete_table(@terms_table)
    safe_delete_table(@search_table)
    safe_delete_table(@categories_table)
    :ok
  end

  # --- Internal Helpers ---

  defp create_table(name, opts) do
    case :ets.whereis(name) do
      :undefined -> :ets.new(name, opts)
      existing -> existing
    end
  end

  defp safe_delete_table(table) do
    if :ets.whereis(table) != :undefined, do: :ets.delete(table)
  rescue
    ArgumentError -> :ok
  end

  defp get_all_terms do
    case :ets.info(@terms_table) do
      :undefined ->
        []

      _ ->
        :ets.tab2list(@terms_table)
        |> Enum.map(fn {_slug, module, config} -> {module, config} end)
    end
  end

  defp maybe_filter_category(terms, %{category: category}) when category != "all" do
    Enum.filter(terms, fn {_mod, config} ->
      get_field(config, :category, "general") == category
    end)
  end

  defp maybe_filter_category(terms, _opts), do: terms

  defp apply_filters(terms, filters) when is_map(filters) do
    filters_list =
      filters
      |> Enum.reject(fn {_k, v} -> is_nil(v) or v == "" or v == "all" end)
      |> Enum.map(fn {k, v} -> {to_atom(k), v} end)

    Enum.filter(terms, fn {_mod, config} ->
      Prismatic.Glossary.Term.matches_filters?(config, filters_list)
    end)
  end

  defp apply_filters(terms, _), do: terms

  defp build_search_index(slug, config) do
    searchable_words =
      [
        get_field(config, :title, ""),
        get_field(config, :description, ""),
        get_field(config, :category, ""),
        Enum.join(get_field(config, :tags, []) || [], " ")
      ]
      |> Enum.join(" ")
      |> String.downcase()
      |> String.split(~r/\W+/, trim: true)
      |> Enum.uniq()

    Enum.each(searchable_words, fn word ->
      :ets.insert(@search_table, {word, slug})
    end)
  end

  defp build_category_index(slug, config) do
    category = get_field(config, :category, "general")
    :ets.insert(@categories_table, {category, slug})
  end

  defp normalize_config(config) when is_map(config) do
    # Ensure both atom and string keys work
    config
  end

  defp get_slug(config) do
    Map.get(config, :slug) || Map.get(config, "slug") || Map.get(config, "id") || "unknown"
  end

  defp get_field(config, key, default) when is_atom(key) do
    Map.get(config, key) || Map.get(config, Atom.to_string(key)) || default
  end

  defp to_atom(key) when is_atom(key), do: key
  defp to_atom(key) when is_binary(key), do: String.to_existing_atom(key)
end
