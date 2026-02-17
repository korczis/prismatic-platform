defmodule PrismaticApi.Discovery.Inspector do
  @moduledoc """
  Runtime inspection and debugging tool for the API discovery engine.

  Provides comprehensive analysis of discovered endpoints, module filtering
  decisions, and diagnostic information for troubleshooting API discovery issues.

  ## Use Cases

  - Debug why a module or function is not appearing in the API
  - Get detailed statistics about the discovery process
  - Inspect endpoint definitions at runtime
  - Generate diagnostic reports for support

  ## Examples

      # Get full discovery statistics
      PrismaticApi.Discovery.Inspector.stats()

      # Inspect why a specific module is not exposed
      PrismaticApi.Discovery.Inspector.inspect_module(PrismaticPerimeter)

      # Search endpoints by pattern
      PrismaticApi.Discovery.Inspector.search_endpoints("discover")

      # Get a health summary of the discovery system
      PrismaticApi.Discovery.Inspector.health_summary()
  """

  alias PrismaticApi.Discovery.{Registry, ModuleFilter, FunctionFilter, EndpointDef}

  @doc """
  Returns comprehensive statistics about the discovery engine.

  Includes counts of discovered modules, endpoints, filtering statistics,
  and categorized endpoint breakdowns.
  """
  @spec stats() :: map()
  def stats do
    endpoints = Registry.all_endpoints()
    modules = endpoints |> Enum.map(& &1.module) |> Enum.uniq()

    by_method =
      endpoints
      |> Enum.group_by(& &1.http_method)
      |> Enum.map(fn {method, eps} -> {method, length(eps)} end)
      |> Map.new()

    by_app =
      endpoints
      |> Enum.group_by(& &1.app_name)
      |> Enum.map(fn {app, eps} -> {app, length(eps)} end)
      |> Map.new()

    by_arity =
      endpoints
      |> Enum.group_by(& &1.arity)
      |> Enum.map(fn {arity, eps} -> {arity, length(eps)} end)
      |> Map.new()

    filter_stats = ModuleFilter.stats()

    %{
      discovery: %{
        total_endpoints: length(endpoints),
        total_modules: length(modules),
        modules: Enum.map(modules, &inspect/1),
        by_http_method: by_method,
        by_app: by_app,
        by_arity: by_arity,
        has_opts_count: Enum.count(endpoints, & &1.has_opts_param),
        documented_count: Enum.count(endpoints, &(&1.doc != nil))
      },
      filtering: %{
        total_prismatic_modules: filter_stats.total_prismatic_modules,
        allowed_modules: filter_stats.allowed_count,
        blocked_modules: filter_stats.blocked_count,
        blocklist_size: filter_stats.core_blocklist_size + filter_stats.config_blocklist_size,
        allowlist_size: filter_stats.allowlist_size
      },
      registry: %{
        status: registry_status(),
        endpoint_count: Registry.count()
      },
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  @doc """
  Inspects a specific module and reports why it is or is not exposed.

  Returns the filtering decision, all public functions, and which functions
  would be exposed as API endpoints.
  """
  @spec inspect_module(module()) :: map()
  def inspect_module(module) when is_atom(module) do
    filter_reason = ModuleFilter.filter_reason(module)
    is_allowed = ModuleFilter.allowed?(module)

    function_analysis =
      if Code.ensure_loaded?(module) and function_exported?(module, :__info__, 1) do
        FunctionFilter.analyze_module(module)
      else
        %{error: "Module not loaded or not an Elixir module"}
      end

    registered_endpoints =
      Registry.all_endpoints()
      |> Enum.filter(&(&1.module == module))
      |> Enum.map(fn ep ->
        %{
          action: ep.action_name,
          method: ep.http_method,
          arity: ep.arity,
          has_opts: ep.has_opts_param,
          documented: ep.doc != nil,
          path: "/api/v1/#{ep.app_name}/#{ep.action_name}"
        }
      end)

    %{
      module: inspect(module),
      allowed: is_allowed,
      filter_reason: filter_reason,
      has_moduledoc: has_moduledoc?(module),
      has_specs: ModuleFilter.has_specs?(module),
      has_documented_functions: ModuleFilter.has_public_documented_functions?(module),
      function_analysis: function_analysis,
      registered_endpoints: registered_endpoints,
      registered_endpoint_count: length(registered_endpoints)
    }
  end

  @doc """
  Searches endpoints by pattern matching on app name, action name, or doc.

  Returns all endpoints whose app_name, action_name, function name, or
  documentation contains the given pattern (case-insensitive).
  """
  @spec search_endpoints(String.t()) :: [map()]
  def search_endpoints(pattern) when is_binary(pattern) do
    downcased = String.downcase(pattern)

    Registry.all_endpoints()
    |> Enum.filter(fn ep ->
      String.contains?(String.downcase(ep.app_name), downcased) or
        String.contains?(String.downcase(ep.action_name), downcased) or
        String.contains?(String.downcase(Atom.to_string(ep.function)), downcased) or
        (ep.doc != nil and String.contains?(String.downcase(ep.doc), downcased))
    end)
    |> Enum.map(&endpoint_to_summary/1)
  end

  @doc """
  Returns a health summary of the discovery system.

  Checks registry availability, endpoint count, and reports any anomalies.
  """
  @spec health_summary() :: map()
  def health_summary do
    registry_health = Registry.health()
    endpoint_count = Registry.count()
    endpoints = Registry.all_endpoints()

    # Detect anomalies
    anomalies = detect_anomalies(endpoints)

    %{
      status: if(registry_health == :ok and anomalies == [], do: :healthy, else: :degraded),
      registry: %{
        status: registry_health,
        endpoint_count: endpoint_count
      },
      anomalies: anomalies,
      top_modules:
        endpoints
        |> Enum.group_by(& &1.module)
        |> Enum.map(fn {mod, eps} -> {inspect(mod), length(eps)} end)
        |> Enum.sort_by(fn {_, count} -> count end, :desc)
        |> Enum.take(10),
      checked_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  @doc """
  Returns details about a specific endpoint by app name and action name.
  """
  @spec endpoint_details(String.t(), String.t()) :: {:ok, map()} | {:error, :not_found}
  def endpoint_details(app_name, action_name) do
    case Registry.lookup(app_name, action_name) do
      {:ok, endpoint} ->
        {:ok, endpoint_to_detail(endpoint)}

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  Lists all discovered app namespaces with their endpoint counts.
  """
  @spec list_apps() :: [map()]
  def list_apps do
    Registry.all_endpoints()
    |> Enum.group_by(& &1.app_name)
    |> Enum.map(fn {app, endpoints} ->
      modules = endpoints |> Enum.map(& &1.module) |> Enum.uniq()

      %{
        app: app,
        endpoint_count: length(endpoints),
        modules: Enum.map(modules, &inspect/1),
        methods: endpoints |> Enum.map(& &1.http_method) |> Enum.uniq() |> Enum.sort()
      }
    end)
    |> Enum.sort_by(& &1.endpoint_count, :desc)
  end

  @doc """
  Triggers a rescan of all modules and returns the before/after comparison.
  """
  @spec rescan_with_diff() :: map()
  def rescan_with_diff do
    before_count = Registry.count()
    before_endpoints = Registry.all_endpoints() |> Enum.map(&{&1.app_name, &1.action_name})

    Registry.rescan()
    # Allow time for async rescan
    Process.sleep(100)

    after_count = Registry.count()
    after_endpoints = Registry.all_endpoints() |> Enum.map(&{&1.app_name, &1.action_name})

    added = after_endpoints -- before_endpoints
    removed = before_endpoints -- after_endpoints

    %{
      before_count: before_count,
      after_count: after_count,
      difference: after_count - before_count,
      added: added,
      removed: removed,
      rescanned_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  # Private helpers

  defp registry_status do
    case Registry.health() do
      :ok -> :available
      :error -> :unavailable
    end
  end

  defp has_moduledoc?(module) do
    case Code.fetch_docs(module) do
      {:docs_v1, _, _, _, %{"en" => doc}, _, _} when is_binary(doc) and doc != "" ->
        true

      {:docs_v1, _, _, _, moduledoc, _, _} when moduledoc != :hidden and moduledoc != :none ->
        true

      _ ->
        false
    end
  rescue
    _ -> false
  end

  defp endpoint_to_summary(%EndpointDef{} = ep) do
    %{
      app: ep.app_name,
      action: ep.action_name,
      method: ep.http_method,
      path: "/api/v1/#{ep.app_name}/#{ep.action_name}",
      module: inspect(ep.module),
      function: "#{ep.function}/#{ep.arity}",
      doc_preview: truncate_doc(ep.doc)
    }
  end

  defp endpoint_to_detail(%EndpointDef{} = ep) do
    %{
      app: ep.app_name,
      action: ep.action_name,
      method: ep.http_method,
      path: "/api/v1/#{ep.app_name}/#{ep.action_name}",
      module: inspect(ep.module),
      function: "#{ep.function}/#{ep.arity}",
      arity: ep.arity,
      has_opts_param: ep.has_opts_param,
      doc: ep.doc,
      param_specs:
        Enum.map(ep.param_specs, fn ps ->
          %{
            name: ps.name,
            type: ps.type,
            required: ps.required,
            doc: ps.doc,
            default: inspect(ps.default)
          }
        end),
      return_spec: inspect(ep.return_spec),
      spec_ast: inspect(ep.spec_ast)
    }
  end

  defp truncate_doc(nil), do: nil

  defp truncate_doc(doc) when is_binary(doc) do
    doc
    |> String.split("\n")
    |> List.first()
    |> String.slice(0, 120)
  end

  defp detect_anomalies(endpoints) do
    anomalies = []

    # Check for duplicate paths
    paths = Enum.map(endpoints, fn ep -> {ep.app_name, ep.action_name} end)
    duplicates = paths -- Enum.uniq(paths)

    anomalies =
      if duplicates != [] do
        [{:duplicate_paths, duplicates} | anomalies]
      else
        anomalies
      end

    # Check for undocumented endpoints
    undocumented_count = Enum.count(endpoints, &(&1.doc == nil))

    anomalies =
      if undocumented_count > 0 do
        [{:undocumented_endpoints, undocumented_count} | anomalies]
      else
        anomalies
      end

    # Check for zero endpoints (likely startup issue)
    anomalies =
      if endpoints == [] do
        [{:no_endpoints, "Registry is empty - possible startup issue"} | anomalies]
      else
        anomalies
      end

    anomalies
  end
end
