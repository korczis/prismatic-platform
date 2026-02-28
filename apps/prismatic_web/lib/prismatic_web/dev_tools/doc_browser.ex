defmodule PrismaticWeb.DevTools.DocBrowser do
  @moduledoc """
  Documentation browser and generator for the Prismatic Platform.

  Features:
  - Auto-generates documentation from umbrella apps using ExDoc
  - Provides browsable documentation tree
  - Search functionality across all documentation
  - Module and function documentation display
  - @spec and @type extraction via Code.Typespec
  - Stats API for documentation and spec coverage
  - Real-time regeneration capabilities
  """

  use GenServer

  require Logger

  @docs_table :dev_tools_docs
  @modules_table :dev_tools_modules
  @functions_table :dev_tools_functions

  @type spec_entry :: %{
          name: atom(),
          arity: non_neg_integer(),
          spec_string: String.t()
        }

  @type type_entry :: %{
          name: atom(),
          arity: non_neg_integer(),
          type_string: String.t(),
          kind: :type | :typep | :opaque
        }

  @type callback_entry :: %{
          name: atom(),
          arity: non_neg_integer(),
          spec_string: String.t()
        }

  @type doc_entry :: %{
          app: String.t(),
          module: atom(),
          function: atom() | nil,
          arity: non_neg_integer() | nil,
          type: :module | :function | :type | :callback,
          title: String.t(),
          doc: String.t(),
          metadata: map()
        }

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # Public API

  @spec list_apps() :: [%{app: String.t(), modules: [atom()], status: :ready | :generating}]
  def list_apps do
    case :ets.whereis(@docs_table) do
      :undefined ->
        []

      _ref ->
        @docs_table
        |> :ets.tab2list()
        |> Enum.group_by(fn {_key, entry} -> entry.app end)
        |> Enum.map(fn {app, entries} ->
          modules = entries |> Enum.map(fn {_key, entry} -> entry.module end) |> Enum.uniq()
          %{app: app, modules: modules, status: :ready}
        end)
        |> Enum.sort_by(& &1.app)
    end
  end

  @spec get_app_docs(String.t()) :: [doc_entry()]
  def get_app_docs(app_name) when is_binary(app_name) do
    case :ets.whereis(@docs_table) do
      :undefined ->
        []

      _ref ->
        @docs_table
        |> :ets.match({{:"$1", :"$2"}, :"$3"})
        |> Enum.filter(fn [_app_mod, _type, entry] -> entry.app == app_name end)
        |> Enum.map(fn [_app_mod, _type, entry] -> entry end)
        |> Enum.sort_by(&{&1.module, &1.function, &1.arity})
    end
  end

  @spec get_module_doc(atom()) :: {:ok, doc_entry()} | {:error, :not_found}
  def get_module_doc(module) when is_atom(module) do
    case :ets.whereis(@docs_table) do
      :undefined ->
        {:error, :not_found}

      _ref ->
        case :ets.lookup(@docs_table, {module, :module}) do
          [{_key, entry}] -> {:ok, entry}
          [] -> {:error, :not_found}
        end
    end
  end

  @spec get_function_docs(atom()) :: [doc_entry()]
  def get_function_docs(module) when is_atom(module) do
    case :ets.whereis(@docs_table) do
      :undefined ->
        []

      _ref ->
        @docs_table
        |> :ets.match({{module, :"$1"}, :"$2"})
        |> Enum.filter(fn [type, _entry] -> type in [:function, :callback, :type] end)
        |> Enum.map(fn [_type, entry] -> entry end)
        |> Enum.sort_by(&{&1.function, &1.arity})
    end
  end

  @spec get_module_specs(atom()) :: [spec_entry()]
  def get_module_specs(module) when is_atom(module) do
    case Code.Typespec.fetch_specs(module) do
      {:ok, specs} ->
        Enum.map(specs, fn {{name, arity}, spec_ast} ->
          spec_string = format_spec(name, spec_ast)

          %{
            name: name,
            arity: arity,
            spec_string: spec_string
          }
        end)

      :error ->
        []
    end
  end

  @spec get_module_types(atom()) :: [type_entry()]
  def get_module_types(module) when is_atom(module) do
    case Code.Typespec.fetch_types(module) do
      {:ok, types} ->
        Enum.map(types, fn {kind, {name, type_ast, args}} ->
          arity = length(args)

          type_string =
            try do
              Code.Typespec.type_to_quoted({name, type_ast, args})
              |> Macro.to_string()
            rescue
              _ -> "#{name}/#{arity}"
            end

          %{
            name: name,
            arity: arity,
            type_string: type_string,
            kind: kind
          }
        end)

      :error ->
        []
    end
  end

  @spec get_module_callbacks(atom()) :: [callback_entry()]
  def get_module_callbacks(module) when is_atom(module) do
    case Code.Typespec.fetch_callbacks(module) do
      {:ok, callbacks} ->
        Enum.map(callbacks, fn {{name, arity}, spec_ast} ->
          spec_string = format_spec(name, spec_ast)

          %{
            name: name,
            arity: arity,
            spec_string: spec_string
          }
        end)

      :error ->
        []
    end
  end

  @spec get_stats() :: %{
          total_modules: non_neg_integer(),
          documented_modules: non_neg_integer(),
          total_functions: non_neg_integer(),
          specs_count: non_neg_integer(),
          total_apps: non_neg_integer()
        }
  def get_stats do
    apps = list_apps()

    all_docs =
      case :ets.whereis(@docs_table) do
        :undefined -> []
        _ref -> :ets.tab2list(@docs_table) |> Enum.map(fn {_key, entry} -> entry end)
      end

    module_docs = Enum.filter(all_docs, &(&1.type == :module))
    function_docs = Enum.filter(all_docs, &(&1.type == :function))

    documented_modules =
      Enum.count(module_docs, fn doc ->
        doc.doc != "No documentation available." and doc.doc != ""
      end)

    specs_count =
      module_docs
      |> Enum.map(& &1.module)
      |> Enum.reduce(0, fn module, acc ->
        acc + length(get_module_specs(module))
      end)

    %{
      total_modules: length(module_docs),
      documented_modules: documented_modules,
      total_functions: length(function_docs),
      specs_count: specs_count,
      total_apps: length(apps)
    }
  end

  @spec get_app_stats(String.t()) :: %{
          total_modules: non_neg_integer(),
          documented_modules: non_neg_integer(),
          total_functions: non_neg_integer(),
          specs_count: non_neg_integer(),
          spec_coverage: float()
        }
  def get_app_stats(app_name) when is_binary(app_name) do
    app_docs = get_app_docs(app_name)
    module_docs = Enum.filter(app_docs, &(&1.type == :module))
    function_docs = Enum.filter(app_docs, &(&1.type == :function))

    documented_modules =
      Enum.count(module_docs, fn doc ->
        doc.doc != "No documentation available." and doc.doc != ""
      end)

    total_functions = length(function_docs)

    specs_count =
      module_docs
      |> Enum.map(& &1.module)
      |> Enum.reduce(0, fn module, acc ->
        acc + length(get_module_specs(module))
      end)

    spec_coverage =
      if total_functions > 0 do
        Float.round(specs_count / total_functions * 100.0, 1)
      else
        0.0
      end

    %{
      total_modules: length(module_docs),
      documented_modules: documented_modules,
      total_functions: total_functions,
      specs_count: specs_count,
      spec_coverage: spec_coverage
    }
  end

  @spec search_docs(String.t()) :: [doc_entry()]
  def search_docs(query) when is_binary(query) and query != "" do
    query_lower = String.downcase(query)

    case :ets.whereis(@docs_table) do
      :undefined ->
        []

      _ref ->
        @docs_table
        |> :ets.tab2list()
        |> Enum.map(fn {_key, entry} -> entry end)
        |> Enum.filter(fn entry ->
          searchable_text =
            [
              Atom.to_string(entry.module),
              entry.title,
              entry.doc,
              if(entry.function, do: Atom.to_string(entry.function), else: "")
            ]
            |> Enum.join(" ")
            |> String.downcase()

          String.contains?(searchable_text, query_lower)
        end)
        # Limit results
        |> Enum.take(50)
    end
  end

  def search_docs(_query), do: []

  @spec regenerate_docs() :: :ok
  def regenerate_docs do
    GenServer.cast(__MODULE__, :regenerate_docs)
  end

  @spec regenerate_app_docs(String.t()) :: :ok
  def regenerate_app_docs(app_name) when is_binary(app_name) do
    GenServer.cast(__MODULE__, {:regenerate_app_docs, app_name})
  end

  @spec get_generation_status() :: %{status: :idle | :generating, progress: float(), current_app: String.t() | nil}
  def get_generation_status do
    GenServer.call(__MODULE__, :get_status)
  end

  # GenServer callbacks

  @impl true
  def init(_opts) do
    init_tables()

    # Initial documentation generation
    Process.send_after(self(), :generate_initial_docs, 1000)

    state = %{
      status: :idle,
      progress: 0.0,
      current_app: nil,
      total_apps: 0,
      completed_apps: 0
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      status: state.status,
      progress: state.progress,
      current_app: state.current_app
    }

    {:reply, status, state}
  end

  @impl true
  def handle_cast(:regenerate_docs, state) do
    if state.status == :idle do
      send(self(), :generate_all_docs)
      {:noreply, %{state | status: :generating, progress: 0.0}}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_cast({:regenerate_app_docs, app_name}, state) do
    if state.status == :idle do
      send(self(), {:generate_app_docs, app_name})
      {:noreply, %{state | status: :generating, current_app: app_name}}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(:generate_initial_docs, state) do
    send(self(), :generate_all_docs)
    {:noreply, %{state | status: :generating}}
  end

  @impl true
  def handle_info(:generate_all_docs, state) do
    umbrella_apps = get_umbrella_apps()
    total_apps = length(umbrella_apps)

    new_state = %{state | total_apps: total_apps, completed_apps: 0, progress: 0.0}

    # Generate docs for each app
    final_state =
      Enum.reduce(umbrella_apps, new_state, fn app, acc_state ->
        Logger.info("[DocBrowser] Generating docs for #{app}")

        updated_state = %{acc_state | current_app: app}

        case generate_app_documentation(app) do
          :ok ->
            completed = acc_state.completed_apps + 1
            progress = if total_apps > 0, do: completed / total_apps * 100.0, else: 100.0

            %{updated_state | completed_apps: completed, progress: progress}

          {:error, reason} ->
            Logger.warning("[DocBrowser] Failed to generate docs for #{app}: #{inspect(reason)}")
            updated_state
        end
      end)

    Logger.info("[DocBrowser] Documentation generation completed")

    {:noreply, %{final_state | status: :idle, current_app: nil}}
  rescue
    error ->
      Logger.error("[DocBrowser] Documentation generation failed: #{inspect(error)}")
      {:noreply, %{state | status: :idle, current_app: nil}}
  end

  @impl true
  def handle_info({:generate_app_docs, app_name}, state) do
    Logger.info("[DocBrowser] Regenerating docs for #{app_name}")

    case generate_app_documentation(app_name) do
      :ok ->
        Logger.info("[DocBrowser] Successfully regenerated docs for #{app_name}")

      {:error, reason} ->
        Logger.warning("[DocBrowser] Failed to regenerate docs for #{app_name}: #{inspect(reason)}")
    end

    {:noreply, %{state | status: :idle, current_app: nil}}
  rescue
    error ->
      Logger.error("[DocBrowser] App documentation regeneration failed: #{inspect(error)}")
      {:noreply, %{state | status: :idle, current_app: nil}}
  end

  # Private functions

  defp init_tables do
    for table <- [@docs_table, @modules_table, @functions_table] do
      case :ets.whereis(table) do
        :undefined ->
          :ets.new(table, [:named_table, :public, :bag, {:read_concurrency, true}])

        _ref ->
          table
      end
    end
  end

  defp get_umbrella_apps do
    case Application.spec(:prismatic_web, :applications) do
      nil ->
        []

      apps ->
        # Filter to only Prismatic apps in the umbrella
        apps
        |> Enum.map(&Atom.to_string/1)
        |> Enum.filter(&String.starts_with?(&1, "prismatic"))
        |> Enum.sort()
    end
  end

  defp generate_app_documentation(app_name) when is_binary(app_name) do
    app_atom = String.to_existing_atom(app_name)

    case Application.spec(app_atom, :modules) do
      nil ->
        {:error, :app_not_found}

      modules ->
        # Clear existing docs for this app
        clear_app_docs(app_name)

        # Generate docs for each module
        Enum.each(modules, fn module ->
          generate_module_documentation(app_name, module)
        end)

        :ok
    end
  rescue
    ArgumentError ->
      {:error, :invalid_app_name}
  end

  defp clear_app_docs(app_name) do
    @docs_table
    |> :ets.match({{:"$1", :"$2"}, :"$3"})
    |> Enum.filter(fn [_mod, _type, entry] -> entry.app == app_name end)
    |> Enum.each(fn [mod, type, _entry] ->
      :ets.delete(@docs_table, {mod, type})
    end)
  end

  defp generate_module_documentation(app_name, module) do
    specs = get_module_specs(module)
    types = get_module_types(module)
    callbacks = get_module_callbacks(module)

    # Generate module documentation
    case Code.fetch_docs(module) do
      {:docs_v1, _annotation, _beam_language, _format, module_doc, _metadata, docs} ->
        # Store module documentation with spec/type metadata
        module_entry = %{
          app: app_name,
          module: module,
          function: nil,
          arity: nil,
          type: :module,
          title: inspect(module),
          doc: extract_doc_content(module_doc),
          metadata: %{
            beam_available: true,
            specs: specs,
            types: types,
            callbacks: callbacks
          }
        }

        :ets.insert(@docs_table, {{module, :module}, module_entry})

        # Store function documentation with matching specs
        Enum.each(docs, fn doc_entry ->
          generate_function_documentation(app_name, module, doc_entry, specs)
        end)

      {:error, _reason} ->
        # Module without docs, create basic entry
        module_entry = %{
          app: app_name,
          module: module,
          function: nil,
          arity: nil,
          type: :module,
          title: inspect(module),
          doc: "No documentation available.",
          metadata: %{
            beam_available: false,
            specs: specs,
            types: types,
            callbacks: callbacks
          }
        }

        :ets.insert(@docs_table, {{module, :module}, module_entry})
    end
  rescue
    error ->
      Logger.warning("[DocBrowser] Failed to generate docs for #{inspect(module)}: #{inspect(error)}")
  end

  defp generate_function_documentation(app_name, module, {{type, name, arity}, _annotation, _signature, doc, _metadata}, specs) do
    matching_spec =
      Enum.find(specs, fn spec -> spec.name == name and spec.arity == arity end)

    entry = %{
      app: app_name,
      module: module,
      function: name,
      arity: arity,
      type: type,
      title: "#{name}/#{arity}",
      doc: extract_doc_content(doc),
      metadata: %{
        spec: matching_spec
      }
    }

    :ets.insert(@docs_table, {{module, type}, entry})
  end

  defp format_spec(name, spec_ast_list) do
    spec_ast_list
    |> Enum.map(fn spec_ast ->
      try do
        quoted = Code.Typespec.spec_to_quoted(name, spec_ast)
        Macro.to_string(quoted)
      rescue
        _ -> "#{name}(...)"
      end
    end)
    |> Enum.join("\n")
  end

  defp extract_doc_content(%{"en" => content}), do: content
  defp extract_doc_content(content) when is_binary(content), do: content
  defp extract_doc_content(_), do: "No documentation available."
end
