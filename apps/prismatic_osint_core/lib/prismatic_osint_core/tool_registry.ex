defmodule PrismaticOsintCore.ToolRegistry do
  @moduledoc """
  High-performance ETS-based registry for OSINT tools.

  This GenServer manages the central registry of all OSINT tool adapters,
  providing fast access to tool configurations, search, filtering, and statistics.

  ## Features

  - **ETS Storage**: All tools stored in memory for sub-millisecond access
  - **Automatic Discovery**: Tools self-register via `PrismaticOsintCore.Tool` macro
  - **Legacy Discovery**: Scans existing Source/Provider behaviour implementors at startup
  - **Search & Filtering**: High-performance content filtering and searching
  - **Category Indexing**: ETS-based category index for fast lookups
  - **Telemetry**: Emits telemetry events for registry operations
  - **Refresh**: Runtime refresh to re-discover tools without restart

  ## Usage

      {:ok, tools} = ToolRegistry.list_tools()
      {:ok, tool} = ToolRegistry.get_tool("czech-ares")
      {:ok, results} = ToolRegistry.search_tools("business")
      {:ok, stats} = ToolRegistry.get_statistics()
      count = ToolRegistry.count_tools()
      :ok = ToolRegistry.refresh()

  ## Telemetry Events

  - `[:prismatic, :osint, :registry, :init]` - Registry initialization
  - `[:prismatic, :osint, :registry, :discovery]` - Tool discovery completed
  - `[:prismatic, :osint, :registry, :register]` - Tool registered
  - `[:prismatic, :osint, :registry, :refresh]` - Registry refreshed
  - `[:prismatic, :osint, :registry, :list]` - Tools listed
  - `[:prismatic, :osint, :registry, :search]` - Tools searched
  - `[:prismatic, :osint, :registry, :error]` - Registry error
  """

  use GenServer
  require Logger

  alias PrismaticOsintCore.Tool

  @tools_table :osint_tools
  @search_table :osint_search
  @categories_table :osint_categories

  @discovery_apps [:prismatic_osint_sources]

  ## Public API

  @doc """
  Start the ToolRegistry GenServer.

  ## Examples

      iex> {:ok, pid} = ToolRegistry.start_link([])
      iex> is_pid(pid)
      true
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a tool in the registry.

  Called automatically by the Tool macro during module compilation
  and by legacy discovery at startup. Silently returns `:ok` if the
  GenServer is not yet running (e.g., during compilation).

  ## Examples

      iex> ToolRegistry.register_tool(MyAdapter, %{slug: "my-tool", name: "My Tool", category: :global})
      :ok
  """
  @spec register_tool(module(), map()) :: :ok | {:error, term()}
  def register_tool(module, config) do
    if GenServer.whereis(__MODULE__) do
      GenServer.call(__MODULE__, {:register_tool, module, config}, 15_000)
    else
      :ok
    end
  end

  @doc """
  List all registered tools with optional filtering.

  ## Options

  - `:category` - Filter by category atom (e.g., `:czech`, `:global`)

  ## Examples

      iex> {:ok, tools} = ToolRegistry.list_tools()
      iex> is_list(tools)
      true
  """
  @spec list_tools(map()) :: {:ok, [{module(), map()}]}
  def list_tools(opts \\ %{}) do
    GenServer.call(__MODULE__, {:list_tools, opts}, 15_000)
  end

  @doc """
  Get a specific tool by slug.

  ## Examples

      iex> ToolRegistry.get_tool("czech-ares")
      {:ok, {PrismaticOsintSources.Adapters.Czech.Ares, %{slug: "czech-ares", ...}}}

      iex> ToolRegistry.get_tool("nonexistent")
      {:error, :not_found}
  """
  @spec get_tool(String.t() | nil) :: {:ok, {module(), map()}} | {:error, :not_found}
  def get_tool(nil), do: {:error, :not_found}

  def get_tool(slug) when is_binary(slug) do
    GenServer.call(__MODULE__, {:get_tool, slug}, 15_000)
  end

  @doc """
  Search tools by query string across names, descriptions, and tags.

  ## Examples

      iex> {:ok, results} = ToolRegistry.search_tools("business")
      iex> is_list(results)
      true
  """
  @spec search_tools(String.t()) :: {:ok, [{module(), map()}]}
  def search_tools(query) when is_binary(query) do
    GenServer.call(__MODULE__, {:search_tools, query}, 15_000)
  end

  @doc """
  Filter tools by criteria with optional pagination.

  ## Filters

  - `:category` - Category atom
  - `:search` - Search query string
  - `:requires_auth` - Boolean auth requirement
  - `:api_style` - `:search` or `:provider`
  - `:tag` - Tag string

  ## Examples

      iex> {:ok, result} = ToolRegistry.filter_tools(%{category: :czech})
      iex> is_list(result) or is_map(result)
      true
  """
  @spec filter_tools(map(), map()) :: {:ok, map() | [{module(), map()}]}
  def filter_tools(filters, pagination_opts \\ %{}) do
    GenServer.call(__MODULE__, {:filter_tools, filters, pagination_opts}, 15_000)
  end

  @doc """
  Get tool statistics for dashboard display.

  Returns a map with `:total_tools`, `:category_distribution`,
  `:auth_stats`, and `:api_style_distribution`.

  ## Examples

      iex> {:ok, stats} = ToolRegistry.get_statistics()
      iex> is_integer(stats.total_tools)
      true
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 15_000)
  end

  @doc """
  Get all available categories.

  ## Examples

      iex> {:ok, categories} = ToolRegistry.get_categories()
      iex> is_list(categories)
      true
  """
  @spec get_categories() :: {:ok, [atom()]}
  def get_categories do
    GenServer.call(__MODULE__, :get_categories, 15_000)
  end

  @doc """
  Get statistics for a specific category.

  ## Examples

      iex> {:ok, stats} = ToolRegistry.get_category_statistics(:czech)
      iex> is_integer(stats.total_tools)
      true
  """
  @spec get_category_statistics(atom()) :: {:ok, map()}
  def get_category_statistics(category) do
    GenServer.call(__MODULE__, {:get_category_statistics, category}, 15_000)
  end

  @doc """
  Get the current tool count directly from ETS (no GenServer bottleneck).

  ## Examples

      iex> count = ToolRegistry.count_tools()
      iex> is_integer(count) and count >= 0
      true
  """
  @spec count_tools() :: non_neg_integer()
  def count_tools do
    case :ets.whereis(@tools_table) do
      :undefined -> 0
      _ref -> :ets.info(@tools_table, :size)
    end
  end

  @doc """
  Check if the registry is alive and has tools loaded.

  ## Examples

      iex> ToolRegistry.ready?()
      true
  """
  @spec ready?() :: boolean()
  def ready? do
    GenServer.whereis(__MODULE__) != nil and count_tools() > 0
  end

  @doc """
  Refresh the registry by re-running tool discovery.

  This re-scans all discovery apps and registers any tools not yet in the registry.
  Emits telemetry events for monitoring.

  ## Examples

      iex> ToolRegistry.refresh()
      :ok
  """
  @spec refresh() :: :ok
  def refresh do
    GenServer.call(__MODULE__, :refresh, 30_000)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    start_time = System.monotonic_time()

    :ets.new(@tools_table, [:named_table, :public, :set, {:read_concurrency, true}])
    :ets.new(@search_table, [:named_table, :public, :bag, {:read_concurrency, true}])
    :ets.new(@categories_table, [:named_table, :public, :bag, {:read_concurrency, true}])

    {discovered, errors} = discover_tools()

    tool_count = :ets.info(@tools_table, :size)
    duration = System.monotonic_time() - start_time

    :telemetry.execute(
      [:prismatic, :osint, :registry, :init],
      %{duration: duration, tool_count: tool_count, discovered: discovered, errors: errors},
      %{}
    )

    Logger.info(
      "ToolRegistry started with #{tool_count} tools (discovered: #{discovered}, errors: #{errors})"
    )

    # Schedule delayed re-discovery to catch tools from apps that load after this registry.
    # In releases, prismatic_osint_sources may not be loaded when this GenServer starts.
    if tool_count == 0 do
      Process.send_after(self(), :delayed_discovery, 3_000)
      Process.send_after(self(), :delayed_discovery, 10_000)
    end

    {:ok, %{last_refresh: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  @impl true
  def handle_call({:register_tool, module, config}, _from, state) do
    case Tool.validate_config(config) do
      :ok ->
        slug = config.slug

        cond do
          Enum.any?(:ets.tab2list(@tools_table), fn {_s, mod, _c} -> mod == module end) ->
            {:reply, {:error, :already_registered}, state}

          :ets.lookup(@tools_table, slug) != [] ->
            {:reply, {:error, :slug_already_exists}, state}

          true ->
            register_tool_internal(module, config)
            build_search_index(config)
            build_category_index(config)
            broadcast_registry_update(:tool_registered, slug)
            Logger.debug("Registered tool: #{slug}")
            {:reply, :ok, state}
        end

      {:error, reason} ->
        Logger.warning("Failed to register tool from #{inspect(module)}: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:refresh, _from, state) do
    start_time = System.monotonic_time()
    {discovered, errors} = discover_tools()
    tool_count = :ets.info(@tools_table, :size)
    duration = System.monotonic_time() - start_time

    :telemetry.execute(
      [:prismatic, :osint, :registry, :refresh],
      %{duration: duration, tool_count: tool_count, discovered: discovered, errors: errors},
      %{}
    )

    Logger.info(
      "ToolRegistry refreshed: #{tool_count} tools (new: #{discovered}, errors: #{errors})"
    )

    broadcast_registry_update(:registry_refreshed, tool_count)
    {:reply, :ok, %{state | last_refresh: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  @impl true
  def handle_call({:list_tools, opts}, _from, state) do
    start_time = System.monotonic_time()
    tools = get_all_tools()

    category = opts_get(opts, :category, :all)

    result =
      case category do
        :all -> tools
        cat -> Enum.filter(tools, fn {_mod, config} -> config.category == cat end)
      end

    sorted = Enum.sort_by(result, fn {_mod, config} -> config.name end)

    :telemetry.execute(
      [:prismatic, :osint, :registry, :list],
      %{duration: System.monotonic_time() - start_time, count: length(sorted)},
      %{category: category}
    )

    {:reply, {:ok, sorted}, state}
  end

  @impl true
  def handle_call({:get_tool, slug}, _from, state) do
    case :ets.lookup(@tools_table, slug) do
      [{^slug, module, config}] ->
        {:reply, {:ok, {module, config}}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:search_tools, query}, _from, state) do
    start_time = System.monotonic_time()
    tools = get_all_tools()
    query_lower = String.downcase(query)

    matching =
      Enum.filter(tools, fn {_module, config} ->
        Tool.matches_search?(config, query_lower)
      end)

    :telemetry.execute(
      [:prismatic, :osint, :registry, :search],
      %{duration: System.monotonic_time() - start_time, count: length(matching)},
      %{query: query}
    )

    {:reply, {:ok, matching}, state}
  end

  @impl true
  def handle_call({:filter_tools, filters, pagination_opts}, _from, state) do
    tools = get_all_tools()

    filtered =
      tools
      |> apply_category_filter(opts_get(filters, :category, nil))
      |> apply_search_filter(opts_get(filters, :search, nil))
      |> apply_auth_filter(opts_get(filters, :requires_auth, nil))
      |> apply_api_style_filter(opts_get(filters, :api_style, nil))
      |> apply_tag_filter(opts_get(filters, :tag, nil))

    result = apply_pagination(filtered, pagination_opts)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    tools = get_all_tools()
    total = length(tools)

    category_distribution =
      tools
      |> Enum.group_by(fn {_mod, config} -> config.category end)
      |> Enum.map(fn {cat, list} -> {cat, length(list)} end)
      |> Enum.into(%{})

    auth_stats =
      tools
      |> Enum.split_with(fn {_mod, config} -> Map.get(config, :requires_auth, false) end)
      |> then(fn {auth, free} -> %{required: length(auth), free: length(free)} end)

    api_style_distribution =
      tools
      |> Enum.group_by(fn {_mod, config} -> Map.get(config, :api_style, :search) end)
      |> Enum.map(fn {style, list} -> {style, length(list)} end)
      |> Enum.into(%{search: 0, provider: 0})

    stats = %{
      total_tools: total,
      category_distribution: category_distribution,
      auth_stats: auth_stats,
      api_style_distribution: api_style_distribution
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call(:get_categories, _from, state) do
    categories =
      get_all_tools()
      |> Enum.map(fn {_mod, config} -> config.category end)
      |> Enum.uniq()
      |> Enum.sort()

    {:reply, {:ok, categories}, state}
  end

  @impl true
  def handle_call({:get_category_statistics, category}, _from, state) do
    tools = get_all_tools()

    category_tools = Enum.filter(tools, fn {_mod, config} -> config.category == category end)

    stats = %{
      total_tools: length(category_tools),
      free_tools:
        Enum.count(category_tools, fn {_mod, config} ->
          !Map.get(config, :requires_auth, false)
        end),
      auth_tools:
        Enum.count(category_tools, fn {_mod, config} -> Map.get(config, :requires_auth, false) end),
      api_styles:
        category_tools
        |> Enum.map(fn {_mod, config} -> Map.get(config, :api_style, :search) end)
        |> Enum.frequencies(),
      top_tags:
        category_tools
        |> Enum.flat_map(fn {_mod, config} -> Map.get(config, :tags, []) end)
        |> Enum.frequencies()
        |> Enum.sort_by(&elem(&1, 1), :desc)
        |> Enum.take(5)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_info(:delayed_discovery, state) do
    current_count = :ets.info(@tools_table, :size)

    if current_count == 0 do
      Logger.info("ToolRegistry: Running delayed discovery (current count: #{current_count})")
      {discovered, errors} = discover_tools()
      new_count = :ets.info(@tools_table, :size)

      if new_count > 0 do
        Logger.info(
          "ToolRegistry: Delayed discovery found #{new_count} tools (discovered: #{discovered}, errors: #{errors})"
        )

        broadcast_registry_update(:registry_refreshed, new_count)
      else
        Logger.warning("ToolRegistry: Delayed discovery still found 0 tools")
      end
    end

    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state), do: {:noreply, state}

  ## Private Functions

  # Safely get a value from opts that may be a keyword list or a map.
  @spec opts_get(keyword() | map(), atom(), term()) :: term()
  defp opts_get(opts, key, default) when is_list(opts), do: Keyword.get(opts, key, default)
  defp opts_get(opts, key, default) when is_map(opts), do: Map.get(opts, key, default)
  defp opts_get(_opts, _key, default), do: default

  @spec discover_tools() :: {non_neg_integer(), non_neg_integer()}
  defp discover_tools do
    Enum.reduce(@discovery_apps, {0, 0}, fn app, {total_discovered, total_errors} ->
      case Application.spec(app, :modules) do
        nil ->
          Logger.warning("ToolRegistry: Application #{app} not loaded, skipping discovery")
          {total_discovered, total_errors}

        modules when is_list(modules) ->
          {discovered, errors} =
            modules
            |> Enum.filter(&has_tool_config?/1)
            |> Enum.reduce({0, 0}, fn module, {disc, errs} ->
              case discover_single_tool(module) do
                :ok -> {disc + 1, errs}
                :already_registered -> {disc, errs}
                {:error, _reason} -> {disc, errs + 1}
              end
            end)

          {total_discovered + discovered, total_errors + errors}
      end
    end)
  end

  @spec discover_single_tool(module()) :: :ok | :already_registered | {:error, term()}
  defp discover_single_tool(module) do
    config = module.get_tool_config()

    # Skip if already registered (idempotent refresh)
    case :ets.lookup(@tools_table, config.slug) do
      [{_slug, ^module, _config}] ->
        :already_registered

      [] ->
        register_tool_internal(module, config)
        build_search_index(config)
        build_category_index(config)
        :ok
    end
  rescue
    e in [UndefinedFunctionError, FunctionClauseError, KeyError, ArgumentError] ->
      Logger.warning(
        "ToolRegistry: Failed to discover tool from #{inspect(module)}: " <>
          "#{Exception.format(:error, e)}"
      )

      :telemetry.execute(
        [:prismatic, :osint, :registry, :error],
        %{count: 1},
        %{module: module, error: Exception.message(e), phase: :discovery}
      )

      {:error, {:discovery_failed, module, Exception.message(e)}}
  end

  @spec has_tool_config?(module()) :: boolean()
  defp has_tool_config?(module) do
    Code.ensure_loaded?(module) and function_exported?(module, :get_tool_config, 0)
  end

  defp register_tool_internal(module, config) do
    :ets.insert(@tools_table, {config.slug, module, config})
  end

  defp build_search_index(config) do
    terms =
      [
        config.name,
        Map.get(config, :description, ""),
        Atom.to_string(config.category)
      ] ++ Map.get(config, :tags, [])

    Enum.each(terms, fn term ->
      if is_binary(term) and term != "" do
        :ets.insert(@search_table, {String.downcase(term), config.slug})
      end
    end)
  end

  defp build_category_index(config) do
    :ets.insert(@categories_table, {config.category, config.slug})
  end

  defp get_all_tools do
    @tools_table
    |> :ets.tab2list()
    |> Enum.map(fn {_slug, module, config} -> {module, config} end)
  end

  defp apply_category_filter(tools, nil), do: tools
  defp apply_category_filter(tools, :all), do: tools

  defp apply_category_filter(tools, category) do
    Enum.filter(tools, fn {_mod, config} -> config.category == category end)
  end

  defp apply_search_filter(tools, nil), do: tools
  defp apply_search_filter(tools, ""), do: tools

  defp apply_search_filter(tools, query) do
    Enum.filter(tools, fn {_mod, config} -> Tool.matches_search?(config, query) end)
  end

  defp apply_auth_filter(tools, nil), do: tools

  defp apply_auth_filter(tools, requires_auth) do
    Enum.filter(tools, fn {_mod, config} ->
      Map.get(config, :requires_auth, false) == requires_auth
    end)
  end

  defp apply_api_style_filter(tools, nil), do: tools

  defp apply_api_style_filter(tools, api_style) do
    Enum.filter(tools, fn {_mod, config} ->
      Map.get(config, :api_style) == api_style
    end)
  end

  defp apply_tag_filter(tools, nil), do: tools

  defp apply_tag_filter(tools, tag) do
    Enum.filter(tools, fn {_mod, config} ->
      tag in Map.get(config, :tags, [])
    end)
  end

  defp apply_pagination(tools, %{page: page, per_page: per_page}) do
    sorted = Enum.sort_by(tools, fn {_mod, config} -> config.name end)
    total_count = length(sorted)
    total_pages = max(1, ceil(total_count / per_page))
    start_index = (page - 1) * per_page
    paginated = Enum.slice(sorted, start_index, per_page)

    %{
      tools: paginated,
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

  defp apply_pagination(tools, _opts) do
    Enum.sort_by(tools, fn {_mod, config} -> config.name end)
  end

  @spec broadcast_registry_update(atom(), term()) :: :ok
  defp broadcast_registry_update(event, payload) do
    Phoenix.PubSub.broadcast(
      PrismaticOsintCore.PubSub,
      "osint:tool_registry",
      {:tool_registry_updated, %{event: event, payload: payload}}
    )

    :ok
  rescue
    _e in [ArgumentError, RuntimeError] -> :ok
  catch
    :exit, _ -> :ok
  end
end
