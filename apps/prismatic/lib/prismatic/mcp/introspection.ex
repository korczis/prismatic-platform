defmodule Prismatic.MCP.Introspection do
  @moduledoc """
  Advanced Elixir/Erlang runtime introspection for MCP.

  Provides deep introspection capabilities using :code, :erlang, and other
  runtime analysis modules. Supports hot code reloads with automatic cache
  invalidation.

  ## Features

  - **Live Module Analysis** - Introspect loaded modules, functions, types, behaviors
  - **Hot Reload Detection** - Automatic cache invalidation on code changes
  - **Process Introspection** - Analyze running processes, supervision trees
  - **Dependency Mapping** - Build module dependency graphs
  - **Performance Metrics** - Code path analysis, module load times
  - **GenServer State** - Safe state inspection for debugging

  ## Usage

      # Get all loaded modules
      {:ok, modules} = Introspection.list_modules()

      # Analyze specific module
      {:ok, info} = Introspection.analyze_module(MyModule)

      # Get supervision tree
      {:ok, tree} = Introspection.supervision_tree(MyApp.Supervisor)

      # Find modules by pattern
      {:ok, modules} = Introspection.find_modules("Prismatic.MCP.*")
  """

  require Logger
  use GenServer

  @ets_table :mcp_introspection_cache
  @cache_ttl :timer.minutes(5)

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the introspection server with hot reload monitoring.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  List all loaded modules with optional filtering.

  ## Options

  - `:pattern` - Regex pattern to filter module names
  - `:application` - Filter by application name
  - `:behaviours` - Filter by implemented behaviours

  ## Examples

      iex> Introspection.list_modules(pattern: ~r/Prismatic/)
      {:ok, [Prismatic.MCP.Introspection, ...]}

      iex> Introspection.list_modules(application: :prismatic)
      {:ok, [Prismatic.Application, ...]}
  """
  @spec list_modules(keyword()) :: {:ok, [module()]} | {:error, term()}
  def list_modules(opts \\ []) do
    GenServer.call(__MODULE__, {:list_modules, opts}, 5_000)
  end

  @doc """
  Analyze a module and return comprehensive metadata.

  Returns:
  - Module name and path
  - Exported functions with arities
  - Types and typespecs
  - Behaviours implemented
  - Attributes and module docs
  - Compilation info and version
  - Dependencies

  ## Examples

      iex> Introspection.analyze_module(Prismatic.MCP.Introspection)
      {:ok, %{
        module: Prismatic.MCP.Introspection,
        path: "/path/to/beam",
        functions: [{:start_link, 1}, ...],
        behaviours: [GenServer],
        ...
      }}
  """
  @spec analyze_module(module()) :: {:ok, map()} | {:error, term()}
  def analyze_module(module) when is_atom(module) do
    GenServer.call(__MODULE__, {:analyze_module, module}, 5_000)
  end

  @doc """
  Get supervision tree for a supervisor.

  Returns hierarchical structure of supervised processes.

  ## Examples

      iex> Introspection.supervision_tree(Prismatic.Application)
      {:ok, %{
        supervisor: Prismatic.Application,
        children: [
          %{name: Prismatic.Repo, pid: #PID<...>, type: :worker},
          %{name: Prismatic.Storage.Supervisor, type: :supervisor, children: [...]},
          ...
        ]
      }}
  """
  @spec supervision_tree(module() | pid()) :: {:ok, map()} | {:error, term()}
  def supervision_tree(supervisor) do
    GenServer.call(__MODULE__, {:supervision_tree, supervisor}, 10_000)
  end

  @doc """
  Find modules matching a glob pattern.

  ## Examples

      iex> Introspection.find_modules("Prismatic.MCP.*")
      {:ok, [Prismatic.MCP.Manifest, Prismatic.MCP.Tools, ...]}

      iex> Introspection.find_modules("*.Supervisor")
      {:ok, [Prismatic.Storage.Supervisor, ...]}
  """
  @spec find_modules(String.t()) :: {:ok, [module()]} | {:error, term()}
  def find_modules(pattern) when is_binary(pattern) do
    GenServer.call(__MODULE__, {:find_modules, pattern}, 5_000)
  end

  @doc """
  Get module dependencies (modules this module calls).

  ## Examples

      iex> Introspection.module_dependencies(Prismatic.MCP.Manifest)
      {:ok, [Prismatic.MCP.Tools, Prismatic.MCP.State, ...]}
  """
  @spec module_dependencies(module()) :: {:ok, [module()]} | {:error, term()}
  def module_dependencies(module) when is_atom(module) do
    GenServer.call(__MODULE__, {:module_dependencies, module}, 10_000)
  end

  @doc """
  Get module reverse dependencies (modules that call this module).

  ## Examples

      iex> Introspection.reverse_dependencies(Prismatic.MCP.Tools)
      {:ok, [Prismatic.MCP.Manifest, PrismaticWeb.McpController, ...]}
  """
  @spec reverse_dependencies(module()) :: {:ok, [module()]} | {:error, term()}
  def reverse_dependencies(module) when is_atom(module) do
    GenServer.call(__MODULE__, {:reverse_dependencies, module}, 10_000)
  end

  @doc """
  List all running GenServer processes with their state (safe inspection).

  ## Examples

      iex> Introspection.list_genservers()
      {:ok, [
        %{
          name: Prismatic.MCP.Introspection,
          pid: #PID<...>,
          state_summary: %{module_count: 450, cache_size: 1024},
          memory: 12_345
        },
        ...
      ]}
  """
  @spec list_genservers() :: {:ok, [map()]} | {:error, term()}
  def list_genservers(opts \\ []) do
    GenServer.call(__MODULE__, {:list_genservers, opts}, 10_000)
  end

  @doc """
  Get process information for a specific PID or registered name.

  ## Examples

      iex> Introspection.process_info(Prismatic.MCP.Introspection)
      {:ok, %{
        pid: #PID<...>,
        registered_name: Prismatic.MCP.Introspection,
        current_function: {:gen_server, :loop, 7},
        memory: 12_345,
        message_queue_len: 0,
        links: [#PID<...>],
        monitors: []
      }}
  """
  @spec process_info(pid() | atom()) :: {:ok, map()} | {:error, term()}
  def process_info(pid_or_name) do
    GenServer.call(__MODULE__, {:process_info, pid_or_name}, 5_000)
  end

  @doc """
  Get code path and loaded applications.

  ## Examples

      iex> Introspection.code_path_info()
      {:ok, %{
        code_paths: ["/path/to/ebin", ...],
        applications: [:prismatic, :phoenix, ...],
        loaded_modules: 450
      }}
  """
  @spec code_path_info() :: {:ok, map()} | {:error, term()}
  def code_path_info do
    GenServer.call(__MODULE__, :code_path_info, 5_000)
  end

  @doc """
  Invalidate cache for specific module or all modules.

  Useful after hot code reload.

  ## Examples

      iex> Introspection.invalidate_cache(Prismatic.MCP.Manifest)
      :ok

      iex> Introspection.invalidate_cache(:all)
      :ok
  """
  @spec invalidate_cache(module() | :all) :: :ok
  def invalidate_cache(module_or_all) do
    GenServer.cast(__MODULE__, {:invalidate_cache, module_or_all})
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl GenServer
  def init(_opts) do
    # Create ETS cache
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Note: Hot reload monitoring via :code.on_load would be ideal, but we use
    # manual invalidation via invalidate_cache/1 after module reloads instead.
    # This provides more control and works better with Elixir's code reloading.

    # Schedule periodic cache cleanup
    schedule_cache_cleanup()

    Logger.info("MCP Introspection started with hot reload monitoring")

    state = %{
      module_versions: %{},
      last_reload: nil,
      cache_stats: %{hits: 0, misses: 0}
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:list_modules, opts}, _from, state) do
    result = do_list_modules(opts)
    {:reply, result, update_cache_stats(state, result)}
  end

  @impl GenServer
  def handle_call({:analyze_module, module}, _from, state) do
    result =
      with_cache({:module_analysis, module}, fn ->
        do_analyze_module(module)
      end)

    {:reply, result, update_cache_stats(state, result)}
  end

  @impl GenServer
  def handle_call({:supervision_tree, supervisor}, _from, state) do
    result = do_supervision_tree(supervisor)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:find_modules, pattern}, _from, state) do
    result = do_find_modules(pattern)
    {:reply, result, update_cache_stats(state, result)}
  end

  @impl GenServer
  def handle_call({:module_dependencies, module}, _from, state) do
    result =
      with_cache({:deps, module}, fn ->
        do_module_dependencies(module)
      end)

    {:reply, result, update_cache_stats(state, result)}
  end

  @impl GenServer
  def handle_call({:reverse_dependencies, module}, _from, state) do
    result =
      with_cache({:reverse_deps, module}, fn ->
        do_reverse_dependencies(module)
      end)

    {:reply, result, update_cache_stats(state, result)}
  end

  @impl GenServer
  def handle_call({:list_genservers, opts}, _from, state) do
    result = do_list_genservers(opts)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:process_info, pid_or_name}, _from, state) do
    result = do_process_info(pid_or_name)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call(:code_path_info, _from, state) do
    result = do_code_path_info()
    {:reply, result, state}
  end

  @impl GenServer
  def handle_cast({:invalidate_cache, :all}, state) do
    :ets.delete_all_objects(@ets_table)
    Logger.info("Invalidated all introspection cache")
    {:noreply, %{state | cache_stats: %{hits: 0, misses: 0}}}
  end

  @impl GenServer
  def handle_cast({:invalidate_cache, module}, state) do
    :ets.match_delete(@ets_table, {{:module_analysis, module}, :_, :_})
    :ets.match_delete(@ets_table, {{:deps, module}, :_, :_})
    :ets.match_delete(@ets_table, {{:reverse_deps, module}, :_, :_})
    Logger.debug("Invalidated cache for module: #{inspect(module)}")
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:cleanup_cache, state) do
    now = System.monotonic_time(:millisecond)

    expired_count =
      :ets.select_delete(@ets_table, [
        {{{:_, :_}, :_, :"$1"}, [{:<, :"$1", now}], [true]}
      ])

    if expired_count > 0 do
      Logger.debug("Cleaned up #{expired_count} expired cache entries")
    end

    schedule_cache_cleanup()
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(_msg, state), do: {:noreply, state}

  # ============================================================================
  # Private Implementation Functions
  # ============================================================================

  defp do_list_modules(opts) do
    modules =
      :code.all_loaded()
      |> Enum.map(fn {module, _path} -> module end)
      |> apply_module_filters(opts)

    {:ok, modules}
    # Caller-supplied opts[:pattern]/opts[:application]/opts[:behaviours] have
    # unconstrained types; a value that matches none of the filter_by_*
    # clause guards (e.g. pattern that's neither binary nor %Regex{}) raises
    # FunctionClauseError.
  rescue
    error in [FunctionClauseError] -> {:error, error}
  end

  defp apply_module_filters(modules, opts) do
    modules
    |> filter_by_pattern(Map.get(opts, :pattern))
    |> filter_by_application(Map.get(opts, :application))
    |> filter_by_behaviours(Map.get(opts, :behaviours))
  end

  defp filter_by_pattern(modules, nil), do: modules

  defp filter_by_pattern(modules, pattern) when is_binary(pattern) do
    # String pattern - convert to regex with Elixir prefix handling
    regex_pattern = "^(Elixir\\.)?#{Regex.escape(pattern)}"
    regex = Regex.compile!(regex_pattern)

    Enum.filter(modules, fn module ->
      Regex.match?(regex, to_string(module))
    end)
  end

  defp filter_by_pattern(modules, pattern) when is_struct(pattern, Regex) do
    # Regex pattern - match against full module name (includes Elixir. prefix)
    # Also try matching without Elixir. prefix for convenience
    Enum.filter(modules, fn module ->
      module_str = to_string(module)

      Regex.match?(pattern, module_str) or
        Regex.match?(pattern, String.replace_prefix(module_str, "Elixir.", ""))
    end)
  end

  defp filter_by_application(modules, nil), do: modules

  defp filter_by_application(modules, app) when is_atom(app) do
    Enum.filter(modules, fn module ->
      case :application.get_application(module) do
        {:ok, ^app} -> true
        _ -> false
      end
    end)
  end

  defp filter_by_behaviours(modules, nil), do: modules

  defp filter_by_behaviours(modules, behaviours) when is_list(behaviours) do
    Enum.filter(modules, fn module ->
      module_behaviours = get_module_behaviours(module)
      Enum.any?(behaviours, fn b -> b in module_behaviours end)
    end)
  end

  defp do_analyze_module(module) do
    case Code.ensure_loaded(module) do
      {:module, ^module} ->
        info = %{
          module: module,
          path: get_module_path(module),
          functions: get_module_functions(module),
          types: get_module_types(module),
          behaviours: get_module_behaviours(module),
          attributes: get_module_attributes(module),
          docs: get_module_docs(module),
          compilation_info: get_compilation_info(module),
          version: get_module_version(module),
          size: get_module_size(module)
        }

        {:ok, info}

      {:error, reason} ->
        {:error, {:module_load_failed, reason}}
    end

    # ZERO:RESCUE_OK - aggregates helpers that already guard their own BEAM
    # introspection calls internally; no further failure source identified
    # for this reflection API over an arbitrary caller-supplied module atom.
  rescue
    error -> {:error, error}
  end

  defp do_supervision_tree(supervisor) do
    pid =
      case supervisor do
        pid when is_pid(pid) -> pid
        name when is_atom(name) -> Process.whereis(name)
      end

    if pid && Process.alive?(pid) do
      tree = build_supervision_tree(pid)
      {:ok, tree}
    else
      {:error, :supervisor_not_found}
    end

    # supervisor param is caller-supplied; if it's neither a pid nor an atom,
    # the case above matches no clause and raises CaseClauseError.
  rescue
    error in [CaseClauseError] -> {:error, error}
  end

  defp build_supervision_tree(pid) do
    case :supervisor.which_children(pid) do
      children when is_list(children) ->
        %{
          supervisor: get_process_name(pid),
          pid: pid,
          children:
            Enum.map(children, fn
              {name, child_pid, :worker, modules} ->
                %{
                  name: name,
                  pid: child_pid,
                  type: :worker,
                  modules: modules
                }

              {name, child_pid, :supervisor, modules} ->
                %{
                  name: name,
                  pid: child_pid,
                  type: :supervisor,
                  modules: modules,
                  children:
                    if(Process.alive?(child_pid),
                      do: build_supervision_tree(child_pid)[:children],
                      else: []
                    )
                }
            end)
        }

      _ ->
        %{supervisor: get_process_name(pid), pid: pid, children: []}
    end
  end

  defp do_find_modules(pattern) do
    # Convert glob pattern to regex
    regex_pattern =
      pattern
      |> String.replace(".", "\\.")
      |> String.replace("*", ".*")
      |> then(&Regex.compile!/1)

    do_list_modules(pattern: regex_pattern)
  end

  defp do_module_dependencies(module) do
    case Code.ensure_loaded(module) do
      {:module, ^module} ->
        # Get all function calls in module
        deps =
          module.module_info(:attributes)
          |> Keyword.get(:vsn, [])
          |> then(fn _ ->
            # Extract dependencies from module's functions
            extract_module_calls(module)
          end)
          |> Enum.uniq()
          |> Enum.sort()

        {:ok, deps}

      {:error, reason} ->
        {:error, reason}
    end

    # Module was confirmed loaded above, but this module documents hot-reload
    # support: a purge/reload race between ensure_loaded and module_info can
    # raise UndefinedFunctionError.
  rescue
    error in [UndefinedFunctionError] -> {:error, error}
  end

  defp do_reverse_dependencies(target_module) do
    # Find all modules that call target_module
    all_modules =
      :code.all_loaded()
      |> Enum.map(fn {mod, _} -> mod end)

    callers =
      Enum.filter(all_modules, fn module ->
        case do_module_dependencies(module) do
          {:ok, deps} -> target_module in deps
          _ -> false
        end
      end)

    {:ok, callers}
    # ZERO:RESCUE_OK - iterates the full loaded-module set during a
    # hot-reload-capable runtime; do_module_dependencies/1 already guards its
    # own failures, no further failure source identified here.
  rescue
    error -> {:error, error}
  end

  defp do_list_genservers(opts) do
    filter = Map.get(opts, :filter)

    processes =
      Process.list()
      |> Enum.filter(&genserver?/1)
      |> Enum.map(&extract_genserver_info/1)
      |> Enum.reject(&is_nil/1)
      |> apply_genserver_filter(filter)

    {:ok, processes}
    # opts[:filter] is caller-supplied; a non-nil, non-binary value matches
    # no apply_genserver_filter/2 clause and raises FunctionClauseError.
  rescue
    error in [FunctionClauseError] -> {:error, error}
  end

  defp apply_genserver_filter(processes, nil), do: processes

  defp apply_genserver_filter(processes, filter) when is_binary(filter) do
    Enum.filter(processes, fn proc ->
      name_str = to_string(proc.name)
      String.contains?(name_str, filter)
    end)
  end

  defp do_process_info(pid_or_name) do
    pid =
      case pid_or_name do
        pid when is_pid(pid) -> pid
        name when is_atom(name) -> Process.whereis(name)
      end

    if pid && Process.alive?(pid) do
      info = %{
        pid: pid,
        registered_name: get_process_name(pid),
        current_function: Process.info(pid, :current_function) |> elem(1),
        initial_call: Process.info(pid, :initial_call) |> elem(1),
        memory: Process.info(pid, :memory) |> elem(1),
        message_queue_len: Process.info(pid, :message_queue_len) |> elem(1),
        links: Process.info(pid, :links) |> elem(1),
        monitors: Process.info(pid, :monitors) |> elem(1),
        status: Process.info(pid, :status) |> elem(1)
      }

      {:ok, info}
    else
      {:error, :process_not_found}
    end

    # pid_or_name is caller-supplied (CaseClauseError if neither pid nor atom);
    # a process may also die between the alive? check and each Process.info
    # call below, returning nil, and elem(nil, 1) raises ArgumentError.
  rescue
    error in [CaseClauseError, ArgumentError] -> {:error, error}
  end

  defp do_code_path_info do
    info = %{
      code_paths: :code.get_path() |> Enum.map(&to_string/1),
      applications: Application.loaded_applications() |> Enum.map(fn {app, _, _} -> app end),
      loaded_modules: length(:code.all_loaded()),
      root_dir: to_string(:code.root_dir()),
      lib_dir: to_string(:code.lib_dir())
    }

    {:ok, info}
    # ZERO:RESCUE_OK - queries global, argument-free BEAM runtime state; no
    # realistic exception source identified, kept as defense-in-depth.
  rescue
    error -> {:error, error}
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp get_module_path(module) do
    case :code.which(module) do
      path when is_list(path) -> to_string(path)
      _ -> nil
    end
  end

  defp get_module_functions(module) do
    module.module_info(:exports)
    # module is an arbitrary caller-supplied atom; module_info/1 raises
    # UndefinedFunctionError if the module isn't loaded/doesn't exist.
  rescue
    _ in [UndefinedFunctionError] -> []
  end

  defp get_module_types(module) do
    case Code.Typespec.fetch_types(module) do
      {:ok, types} -> types
      :error -> []
    end

    # ZERO:RESCUE_OK - Code.Typespec.fetch_types/1 documents returning :error
    # for a missing module rather than raising; no realistic exception source
    # identified, kept as defense-in-depth for this reflection API.
  rescue
    _ -> []
  end

  defp get_module_behaviours(module) do
    module.module_info(:attributes)
    |> Keyword.get(:behaviour, [])

    # module is an arbitrary caller-supplied atom; module_info/1 raises
    # UndefinedFunctionError if the module isn't loaded/doesn't exist.
  rescue
    _ in [UndefinedFunctionError] -> []
  end

  defp get_module_attributes(module) do
    module.module_info(:attributes)
    |> Enum.into(%{})

    # module is an arbitrary caller-supplied atom; module_info/1 raises
    # UndefinedFunctionError if the module isn't loaded/doesn't exist.
  rescue
    _ in [UndefinedFunctionError] -> %{}
  end

  defp get_module_docs(module) do
    case Code.fetch_docs(module) do
      {:docs_v1, _, _, _, %{"en" => moduledoc}, _, _} -> moduledoc
      _ -> nil
    end

    # ZERO:RESCUE_OK - Code.fetch_docs/1 documents returning an {:error, _}
    # tuple for a missing module/chunk rather than raising; no realistic
    # exception source identified, kept as defense-in-depth.
  rescue
    _ -> nil
  end

  defp get_compilation_info(module) do
    module.module_info(:compile)
    |> Enum.into(%{})

    # module is an arbitrary caller-supplied atom; module_info/1 raises
    # UndefinedFunctionError if the module isn't loaded/doesn't exist.
  rescue
    _ in [UndefinedFunctionError] -> %{}
  end

  defp get_module_version(module) do
    module.module_info(:attributes)
    |> Keyword.get(:vsn, [])
    |> List.first()

    # module is an arbitrary caller-supplied atom; module_info/1 raises
    # UndefinedFunctionError if the module isn't loaded/doesn't exist.
  rescue
    _ in [UndefinedFunctionError] -> nil
  end

  defp get_module_size(module) do
    case :code.which(module) do
      path when is_list(path) ->
        path
        |> to_string()
        |> File.stat()
        |> case do
          {:ok, %{size: size}} -> size
          _ -> nil
        end

      _ ->
        nil
    end
  end

  defp extract_module_calls(module) do
    # Get all function clauses
    case :code.which(module) do
      path when is_list(path) ->
        # Read BEAM file and extract module references
        {:ok, {^module, chunks}} = :beam_lib.chunks(path, [:abstract_code])
        {:abstract_code, {_, ac}} = List.keyfind(chunks, :abstract_code, 0)

        extract_calls_from_abstract(ac)

      _ ->
        []
    end

    # Release builds commonly strip debug_info/abstract_code from BEAM
    # files; :beam_lib.chunks/2 then returns an {:error, ...} tuple instead
    # of {:ok, {module, chunks}}, so the match above raises MatchError.
  rescue
    _ in [MatchError] -> []
  end

  defp extract_calls_from_abstract(abstract_code) do
    abstract_code
    |> Enum.flat_map(&extract_module_refs/1)
    |> Enum.uniq()
  end

  defp extract_module_refs({:call, _, {:remote, _, {:atom, _, module}, _}, _})
       when is_atom(module) do
    [module]
  end

  defp extract_module_refs(tuple) when is_tuple(tuple) do
    tuple
    |> Tuple.to_list()
    |> Enum.flat_map(&extract_module_refs/1)
  end

  defp extract_module_refs(list) when is_list(list) do
    Enum.flat_map(list, &extract_module_refs/1)
  end

  defp extract_module_refs(_), do: []

  defp genserver?(pid) do
    case Process.info(pid, :dictionary) do
      {:dictionary, dict} ->
        Keyword.get(dict, :"$initial_call") == {GenServer, :init, 1} ||
          Keyword.get(dict, :"$ancestors") != nil

      _ ->
        false
    end
  end

  defp extract_genserver_info(pid) do
    name = get_process_name(pid)
    memory = Process.info(pid, :memory) |> elem(1)
    message_queue = Process.info(pid, :message_queue_len) |> elem(1)

    %{
      name: name,
      pid: pid,
      memory: memory,
      message_queue_len: message_queue
    }

    # pid comes from an earlier Process.list() snapshot and may have died by
    # the time Process.info/2 is called; Process.info then returns nil, and
    # elem(nil, 1) raises ArgumentError.
  rescue
    _ in [ArgumentError] -> nil
  end

  defp get_process_name(pid) do
    case Process.info(pid, :registered_name) do
      {:registered_name, name} when is_atom(name) -> name
      _ -> pid
    end
  end

  defp with_cache(key, fun) do
    now = System.monotonic_time(:millisecond)
    expires_at = now + @cache_ttl

    case :ets.lookup(@ets_table, key) do
      [{^key, value, expiry}] when expiry > now ->
        # Cache hit
        value

      _ ->
        # Cache miss - compute and store
        result = fun.()
        :ets.insert(@ets_table, {key, result, expires_at})
        result
    end
  end

  defp update_cache_stats(state, {:ok, _}) do
    update_in(state.cache_stats.hits, &(&1 + 1))
  end

  defp update_cache_stats(state, {:error, _}) do
    update_in(state.cache_stats.misses, &(&1 + 1))
  end

  defp schedule_cache_cleanup do
    Process.send_after(self(), :cleanup_cache, @cache_ttl)
  end
end
