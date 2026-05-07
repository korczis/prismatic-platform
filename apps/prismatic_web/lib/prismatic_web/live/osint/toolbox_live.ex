defmodule PrismaticWeb.Osint.ToolboxLive do
  @moduledoc """
  OSINT Toolbox LiveView - Dynamic access to all registered OSINT tool adapters.

  Provides a searchable, filterable grid of all OSINT intelligence sources
  across all categories with dynamic discovery and zero hardcoded lists.

  Path: /osint/tools

  ## Features

  - **Dynamic Discovery**: Zero hardcoded tools - pure ToolRegistry integration
  - **Real-time Search**: Instant filtering with debouncing (300ms)
  - **Category Filtering**: Dynamic category list from actual tools
  - **Auth Filtering**: Filter by authentication requirement
  - **Refresh**: Re-discover tools from registry without page reload
  - **Telemetry**: All operations emit telemetry events
  - **Error Recovery**: Timeout-based loading with retry capability

  ## Telemetry Events

  - `[:prismatic, :osint, :toolbox, :mount]` - Page mounted
  - `[:prismatic, :osint, :toolbox, :load]` - Tools loaded
  - `[:prismatic, :osint, :toolbox, :search]` - Search applied
  - `[:prismatic, :osint, :toolbox, :filter]` - Filter applied
  - `[:prismatic, :osint, :toolbox, :refresh]` - Refresh triggered
  - `[:prismatic, :osint, :toolbox, :error]` - Error occurred
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.HubLayout, only: [hub_layout: 1]

  alias Phoenix.LiveView.Socket
  alias PrismaticOsintCore.ToolRegistry

  require Logger

  # prismatic_osint_core is now a direct dependency (see mix.exs)

  @load_timeout_ms 15_000

  @impl true
  def mount(_params, _session, socket) when socket.assigns.live_action == :index_redirect do
    {:ok,
     socket
     |> put_flash(:info, "Redirected to new OSINT tools page")
     |> push_navigate(to: ~p"/osint/tools")}
  end

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      safe_subscribe_registry()
      send(self(), :load_tools)
      Process.send_after(self(), :load_timeout, @load_timeout_ms)
    end

    socket =
      socket
      |> assign(:tools, [])
      |> assign(:filtered_tools, [])
      |> assign(:filtered_tools_count, 0)
      |> assign(:categories, [])
      |> assign(:statistics, %{})
      |> assign(:search_query, "")
      |> assign(:selected_category, :all)
      |> assign(:selected_auth_filter, :all)
      |> assign(:loading, true)
      |> assign(:refreshing, false)
      |> assign(:error, nil)
      |> assign(:category_tool_counts, %{})
      |> assign(:tool_count, 0)
      |> assign(:sort_by, :category)
      |> assign_seo_metadata(0)

    :telemetry.execute(
      [:prismatic, :osint, :toolbox, :mount],
      %{count: 1},
      %{connected: connected?(socket)}
    )

    {:ok, socket}
  end

  ## Handle Info - Async Data Loading

  @impl true
  def handle_info(:load_tools, socket) do
    start_time = System.monotonic_time()

    socket =
      socket
      |> do_load_tools()
      |> do_load_categories()
      |> do_load_statistics()

    tool_count = length(socket.assigns.tools)
    duration = System.monotonic_time() - start_time

    :telemetry.execute(
      [:prismatic, :osint, :toolbox, :load],
      %{duration: duration, tool_count: tool_count},
      %{error: socket.assigns.error}
    )

    socket = assign_seo_metadata(socket, tool_count)

    {:noreply, socket}
  end

  @impl true
  def handle_info(:load_timeout, socket) do
    if socket.assigns.loading do
      Logger.warning("ToolboxLive: Tool loading timed out after #{@load_timeout_ms}ms")

      :telemetry.execute(
        [:prismatic, :osint, :toolbox, :error],
        %{count: 1},
        %{reason: :timeout}
      )

      {:noreply,
       socket
       |> assign(:loading, false)
       |> assign(
         :error,
         "Tool registry loading timed out. The registry may still be initializing. " <>
           "Click Refresh to try again."
       )}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:tool_registry_updated, _payload}, socket) do
    {:noreply,
     socket
     |> do_load_tools()
     |> do_load_categories()
     |> do_load_statistics()}
  end

  @impl true
  def handle_info(:do_refresh, socket) do
    # Refresh the registry itself, then reload
    case safe_call(fn -> ToolRegistry.refresh() end) do
      :ok ->
        Logger.info("ToolboxLive: Registry refresh completed")

      {:error, reason} ->
        Logger.warning("ToolboxLive: Registry refresh failed: #{inspect(reason)}")
    end

    socket =
      socket
      |> assign(:refreshing, false)
      |> do_load_tools()
      |> do_load_categories()
      |> do_load_statistics()

    tool_count = length(socket.assigns.tools)
    socket = assign_seo_metadata(socket, tool_count)

    {:noreply, socket}
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  ## Handle Events - User Interactions

  @impl true
  def handle_event("search", %{"query" => query}, socket) do
    :telemetry.execute(
      [:prismatic, :osint, :toolbox, :search],
      %{count: 1},
      %{query_length: String.length(query)}
    )

    {:noreply,
     socket
     |> assign(:search_query, query)
     |> filter_tools()}
  end

  @category_atoms %{
    "all" => :all,
    "czech" => :czech,
    "global" => :global,
    "sanctions" => :sanctions,
    "eu" => :eu,
    "uk" => :uk,
    "us" => :us,
    "universal" => :universal
  }

  @impl true
  def handle_event("filter_category", %{"category" => category}, socket) do
    selected_category = Map.get(@category_atoms, category, :all)

    :telemetry.execute(
      [:prismatic, :osint, :toolbox, :filter],
      %{count: 1},
      %{filter_type: :category, value: selected_category}
    )

    {:noreply,
     socket
     |> assign(:selected_category, selected_category)
     |> filter_tools()}
  end

  @impl true
  def handle_event("filter_auth", %{"auth" => auth}, socket) do
    selected_auth =
      case auth do
        "all" -> :all
        "required" -> true
        "optional" -> false
      end

    :telemetry.execute(
      [:prismatic, :osint, :toolbox, :filter],
      %{count: 1},
      %{filter_type: :auth, value: selected_auth}
    )

    {:noreply,
     socket
     |> assign(:selected_auth_filter, selected_auth)
     |> filter_tools()}
  end

  @impl true
  def handle_event("refresh_tools", _params, socket) do
    :telemetry.execute(
      [:prismatic, :osint, :toolbox, :refresh],
      %{count: 1},
      %{}
    )

    # Trigger async refresh
    send(self(), :do_refresh)

    {:noreply, assign(socket, :refreshing, true)}
  end

  @sort_options %{"category" => :category, "name" => :name, "auth" => :auth}

  @impl true
  def handle_event("sort_tools", %{"sort" => sort_key}, socket) do
    sort_by = Map.get(@sort_options, sort_key, :category)
    {:noreply, socket |> assign(:sort_by, sort_by) |> filter_tools()}
  end

  ## Private Functions - Data Loading

  @spec do_load_tools(Socket.t()) :: Socket.t()
  defp do_load_tools(socket) do
    case safe_call(fn -> ToolRegistry.list_tools() end) do
      {:ok, tools} ->
        formatted_tools = format_tools(tools)

        socket
        |> assign(:tools, formatted_tools)
        |> assign(:tool_count, length(formatted_tools))
        |> assign(:loading, false)
        |> assign(:error, nil)
        |> filter_tools()

      {:error, reason} ->
        Logger.error("ToolboxLive: Failed to load OSINT tools: #{inspect(reason)}")

        :telemetry.execute(
          [:prismatic, :osint, :toolbox, :error],
          %{count: 1},
          %{reason: reason, phase: :load_tools}
        )

        socket
        |> assign(:loading, false)
        |> assign(:error, format_error(reason))
    end
  end

  @spec do_load_categories(Socket.t()) :: Socket.t()
  defp do_load_categories(socket) do
    case safe_call(fn -> ToolRegistry.get_categories() end) do
      {:ok, categories} ->
        assign(socket, :categories, categories)

      {:error, reason} ->
        Logger.error("ToolboxLive: Failed to load categories: #{inspect(reason)}")
        assign(socket, :categories, [])
    end
  end

  @spec do_load_statistics(Socket.t()) :: Socket.t()
  defp do_load_statistics(socket) do
    case safe_call(fn -> ToolRegistry.get_statistics() end) do
      {:ok, stats} ->
        assign(socket, :statistics, stats)

      {:error, reason} ->
        Logger.error("ToolboxLive: Failed to load statistics: #{inspect(reason)}")
        assign(socket, :statistics, %{})
    end
  end

  @spec safe_subscribe_registry() :: :ok
  defp safe_subscribe_registry do
    Phoenix.PubSub.subscribe(PrismaticOsintCore.PubSub, "osint:tool_registry")
    :ok
  rescue
    e in [ArgumentError] ->
      Logger.warning("[ToolboxLive] PubSub subscribe failed: #{Exception.message(e)}")
      :ok
  catch
    :exit, reason ->
      Logger.warning("[ToolboxLive] PubSub subscribe exit: #{inspect(reason)}")
      :ok
  end

  @spec safe_call((-> term())) :: term()
  defp safe_call(fun) do
    fun.()
  rescue
    e in [ArgumentError, UndefinedFunctionError, RuntimeError] ->
      {:error, {:exception, Exception.message(e)}}
  catch
    :exit, {:noproc, _} ->
      {:error, :registry_not_running}

    :exit, {:timeout, _} ->
      {:error, :registry_timeout}

    :exit, reason ->
      {:error, {:exit, reason}}
  end

  @spec format_error(term()) :: String.t()
  defp format_error(:registry_not_running) do
    "OSINT Tool Registry is not running. " <>
      "The application may still be starting up. Click Refresh to try again."
  end

  defp format_error(:registry_timeout) do
    "Tool Registry did not respond in time. " <>
      "The registry may be processing a large number of tools. Click Refresh to try again."
  end

  defp format_error({:argument_error, msg}) do
    "Tool Registry configuration error: #{msg}. Please contact the administrator."
  end

  defp format_error({:exception, msg}) do
    "Tool Registry error: #{msg}. Click Refresh to try again."
  end

  defp format_error({:exit, reason}) do
    "Tool Registry encountered an unexpected error: #{inspect(reason)}. Click Refresh to try again."
  end

  defp format_error(reason) do
    "Failed to load tools: #{inspect(reason)}. Click Refresh to try again."
  end

  @spec format_tools([{module(), map()}]) :: [map()]
  defp format_tools(tools) do
    Enum.map(tools, fn {module, config} ->
      %{
        module: module,
        slug: config.slug,
        name: config.name,
        description: Map.get(config, :description, ""),
        category: config.category,
        api_style: Map.get(config, :api_style, :search),
        requires_auth: Map.get(config, :requires_auth, false),
        auth_env_var: Map.get(config, :auth_env_var),
        tags: Map.get(config, :tags, []),
        input_fields: Map.get(config, :input_fields, []),
        available: tool_available?(module)
      }
    end)
  end

  @spec filter_tools(Socket.t()) :: Socket.t()
  defp filter_tools(socket) do
    filtered =
      socket.assigns.tools
      |> filter_by_search(socket.assigns.search_query)
      |> filter_by_category(socket.assigns.selected_category)
      |> filter_by_auth(socket.assigns.selected_auth_filter)
      |> sort_tools(socket.assigns.sort_by)

    # Precompute category counts to avoid Enum.count() in templates (PERF doctrine)
    category_tool_counts = Enum.frequencies_by(socket.assigns.tools, & &1.category)

    socket
    |> assign(:filtered_tools, filtered)
    |> assign(:filtered_tools_count, length(filtered))
    |> assign(:category_tool_counts, category_tool_counts)
  end

  @spec filter_by_search([map()], String.t()) :: [map()]
  defp filter_by_search(tools, ""), do: tools

  defp filter_by_search(tools, query) do
    query_lower = String.downcase(query)

    Enum.filter(tools, fn tool ->
      searchable_text =
        [
          tool.name,
          tool.description,
          Atom.to_string(tool.category),
          Enum.join(tool.tags, " ")
        ]
        |> Enum.join(" ")
        |> String.downcase()

      String.contains?(searchable_text, query_lower)
    end)
  end

  @spec filter_by_category([map()], atom()) :: [map()]
  defp filter_by_category(tools, :all), do: tools

  defp filter_by_category(tools, category) do
    Enum.filter(tools, fn tool -> tool.category == category end)
  end

  @spec filter_by_auth([map()], atom() | boolean()) :: [map()]
  defp filter_by_auth(tools, :all), do: tools

  defp filter_by_auth(tools, requires_auth) when is_boolean(requires_auth) do
    Enum.filter(tools, fn tool -> tool.requires_auth == requires_auth end)
  end

  @spec sort_tools([map()], atom()) :: [map()]
  defp sort_tools(tools, :name) do
    Enum.sort_by(tools, fn tool -> String.downcase(tool.name) end)
  end

  defp sort_tools(tools, :auth) do
    Enum.sort_by(tools, fn tool -> {if(tool.requires_auth, do: 1, else: 0), tool.name} end)
  end

  defp sort_tools(tools, _category) do
    Enum.sort_by(tools, fn tool ->
      {category_priority(tool.category), tool.name}
    end)
  end

  @spec category_priority(atom()) :: non_neg_integer()
  defp category_priority(:czech), do: 1
  defp category_priority(:global), do: 2
  defp category_priority(:eu), do: 3
  defp category_priority(:uk), do: 4
  defp category_priority(:us), do: 5
  defp category_priority(:sanctions), do: 6
  defp category_priority(:universal), do: 7
  defp category_priority(_), do: 99

  ## Template Helper Functions

  defp category_color(:czech), do: "bg-blue-900 text-blue-300"
  defp category_color(:global), do: "bg-green-900 text-green-300"
  defp category_color(:eu), do: "bg-purple-900 text-purple-300"
  defp category_color(:uk), do: "bg-red-900 text-red-300"
  defp category_color(:us), do: "bg-indigo-900 text-indigo-300"
  defp category_color(:sanctions), do: "bg-orange-900 text-orange-300"
  defp category_color(:universal), do: "bg-gray-700 text-gray-300"
  defp category_color(_), do: "bg-gray-700 text-gray-300"

  defp api_style_badge(:search), do: {"bg-blue-500/10 text-blue-300", "SEARCH"}
  defp api_style_badge(:provider), do: {"bg-green-500/10 text-green-300", "PROVIDER"}
  defp api_style_badge(_), do: {"bg-gray-500/10 text-gray-300", "UNKNOWN"}

  defp auth_badge(true), do: {"bg-orange-500/10 text-orange-300", "AUTH REQUIRED"}
  defp auth_badge(false), do: {"bg-green-500/10 text-green-300", "NO AUTH"}

  @spec truncate_description(String.t()) :: String.t()
  defp truncate_description(description) when byte_size(description) > 120 do
    String.slice(description, 0, 117) <> "..."
  end

  defp truncate_description(description), do: description

  @spec format_category_name(atom()) :: String.t()
  defp format_category_name(category) do
    category
    |> Atom.to_string()
    |> String.upcase()
    |> String.replace("_", " ")
  end

  @spec assign_seo_metadata(Socket.t(), non_neg_integer()) ::
          Socket.t()
  defp assign_seo_metadata(socket, tool_count) do
    count_text = if tool_count > 0, do: "#{tool_count}", else: "157+"

    seo_data = %{
      title: "OSINT Tools - #{count_text} Intelligence Sources | Prismatic Platform",
      description:
        "Comprehensive collection of #{count_text} OSINT intelligence tools including Czech Republic sources, global databases, sanctions screening, and professional investigation resources.",
      keywords:
        "OSINT, intelligence tools, investigation, Czech Republic, ARES, global intelligence, sanctions screening, business registry, court records",
      canonical_url: "/osint/tools",
      breadcrumbs: [
        %{name: "Home", url: "/"},
        %{name: "OSINT Tools", url: "/osint/tools"}
      ],
      structured_data:
        build_tools_structured_data(
          Map.get(socket.assigns, :categories, []),
          tool_count
        )
    }

    assign(socket, :seo_data, seo_data)
  end

  @spec tool_available?(module()) :: boolean()
  defp tool_available?(module) do
    Code.ensure_loaded?(module) and function_exported?(module, :__info__, 1)
  end

  @spec build_tools_structured_data([atom()], non_neg_integer()) :: map()
  defp build_tools_structured_data(categories, tool_count) do
    %{
      "@context" => "https://schema.org",
      "@type" => "CollectionPage",
      "name" => "OSINT Intelligence Tools",
      "description" =>
        "Professional OSINT intelligence tools for investigators, researchers, and security professionals",
      "mainEntity" => %{
        "@type" => "ItemList",
        "numberOfItems" => tool_count,
        "itemListElement" =>
          categories
          |> Enum.take(7)
          |> Enum.map(fn category ->
            %{
              "@type" => "Thing",
              "name" => format_category_name(category),
              "url" => "https://prismatic-platform.com/osint/tools/#{category}"
            }
          end)
      }
    }
  end

  # Test helpers - @doc false public functions for test access
  @doc false
  @spec format_tools_for_test([{module(), map()}]) :: [map()]
  def format_tools_for_test(tools), do: format_tools(tools)

  @doc false
  @spec format_error_for_test(term()) :: String.t()
  def format_error_for_test(reason), do: format_error(reason)

  @doc false
  @spec safe_call_for_test((-> term())) :: term()
  def safe_call_for_test(fun), do: safe_call(fun)
end
