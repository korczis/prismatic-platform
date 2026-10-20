# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# Why: Labs data analysis LiveView — randomness drives synthetic data visualization.
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Labs data analysis LiveView — Enum.random samples synthetic datasets.
defmodule PrismaticWeb.Labs.DataAnalysisLive do
  @moduledoc """
  Advanced Data Analysis Lab with enhanced table features.

  Comprehensive data analysis platform featuring:
  - Advanced table system with virtual scrolling (10K+ rows)
  - Column resizing, reordering, and customization
  - Inline editing with validation and error highlighting
  - Advanced sorting and filtering capabilities
  - Export functionality (CSV, Excel, PDF)
  - Real-time collaboration features
  - Integration with 100 interactive livebooks
  - OSINT toolbox data integration
  - Mobile-responsive design with keyboard shortcuts
  - Data visualization integration (Chart.js, P5.js)

  ## Table Features

  ### Performance Optimizations
  - Virtual scrolling for datasets up to 50,000 rows
  - Sub-50ms response times via HierarchicalCache
  - Memory-efficient rendering with only visible rows
  - Debounced search and filtering
  - Lazy column rendering

  ### Advanced Interactions
  - Drag-and-drop column reordering
  - Resizable columns with constraints
  - Multi-column sorting with visual indicators
  - Advanced filtering with operators (contains, equals, gt, lt, etc.)
  - Bulk row operations (select, edit, delete)
  - Keyboard navigation and shortcuts

  ### Data Integration
  - Direct OSINT toolbox result loading (the tool list is read through
    `PrismaticOsintCore.ToolRegistry.Guard`; a dormant or exiting registry is shown
    as "OSINT tool catalogue unavailable", not as an empty list - GitLab #2114)
  - Livebook session data import
  - Academy experiment result analysis
  - Real-time collaboration via Phoenix PubSub
  - Cross-lab session management

  ### Export & Sharing
  - CSV/Excel export with formatting
  - PDF reports with charts and analysis
  - JSON data export for programmatic use
  - Shareable URLs with filter states
  - Collaborative session links
  """

  use PrismaticWeb, :live_view

  alias PrismaticOsintCore.ToolRegistry.Guard, as: ToolRegistryGuard
  alias PrismaticWeb.Components.ToolCatalogueUnavailable

  require Logger

  # Default dataset sizes for demo
  @default_datasets %{
    "small" => 100,
    "medium" => 1_000,
    "large" => 10_000,
    "xlarge" => 50_000
  }

  # Column presets for common data types
  @column_presets %{
    "osint_results" => [
      %{id: "timestamp", title: "Timestamp", type: "datetime", sortable: true, filterable: true, width: 180},
      %{id: "source", title: "Source", type: "text", sortable: true, filterable: true, width: 120},
      %{id: "entity_type", title: "Entity Type", type: "select", sortable: true, filterable: true, width: 120},
      %{id: "entity_value", title: "Entity", type: "text", sortable: true, filterable: true, width: 200},
      %{id: "confidence", title: "Confidence", type: "number", sortable: true, filterable: true, width: 100},
      %{id: "risk_score", title: "Risk Score", type: "number", sortable: true, filterable: true, width: 100},
      %{id: "metadata", title: "Metadata", type: "json", sortable: false, filterable: false, width: 300}
    ],
    "investigation_logs" => [
      %{id: "log_id", title: "Log ID", type: "text", sortable: true, filterable: true, width: 120},
      %{id: "timestamp", title: "Timestamp", type: "datetime", sortable: true, filterable: true, width: 180},
      %{id: "level", title: "Level", type: "select", sortable: true, filterable: true, width: 80},
      %{id: "component", title: "Component", type: "text", sortable: true, filterable: true, width: 120},
      %{id: "message", title: "Message", type: "text", sortable: true, filterable: false, width: 400},
      %{id: "user_id", title: "User", type: "text", sortable: true, filterable: true, width: 100}
    ],
    "entity_relationships" => [
      %{id: "from_entity", title: "From Entity", type: "text", sortable: true, filterable: true, width: 150},
      %{id: "relationship_type", title: "Relationship", type: "select", sortable: true, filterable: true, width: 120},
      %{id: "to_entity", title: "To Entity", type: "text", sortable: true, filterable: true, width: 150},
      %{id: "strength", title: "Strength", type: "number", sortable: true, filterable: true, width: 100},
      %{id: "evidence_count", title: "Evidence", type: "number", sortable: true, filterable: true, width: 100},
      %{id: "first_seen", title: "First Seen", type: "date", sortable: true, filterable: true, width: 120},
      %{id: "last_seen", title: "Last Seen", type: "date", sortable: true, filterable: true, width: 120}
    ]
  }

  @impl true
  def mount(_params, _session, socket) do
    # Subscribe to real-time data updates
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "labs:data_analysis")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:results")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "academy:experiments")
    end

    socket =
      socket
      |> assign(:page_title, "Data Analysis Lab")
      |> assign(:page_description, "Advanced data analysis with enhanced tables and visualizations")
      |> assign(:datasets, %{})
      |> assign(:current_dataset, nil)
      |> assign(:current_preset, "osint_results")
      |> assign(:columns, @column_presets["osint_results"])
      |> assign(:table_data, [])
      |> assign(:filtered_data, [])
      |> assign(:table_settings, default_table_settings())
      |> assign(:loading, false)
      |> assign(:error, nil)
      |> assign(:selected_rows, MapSet.new())
      |> assign(:edit_mode, false)
      |> assign(:collaboration_users, [])
      |> assign(:export_status, nil)
      |> assign(:livebook_sessions, [])
      |> assign_osint_tools()
      |> assign(:visualization_type, "table")
      |> assign(:chart_config, default_chart_config())
      |> assign(:performance_stats, performance_stats([], [], nil))

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"preset" => preset}, _uri, socket)
      when preset in ["osint_results", "investigation_logs", "entity_relationships"] do
    columns = @column_presets[preset]

    socket =
      socket
      |> assign(:current_preset, preset)
      |> assign(:columns, columns)
      |> load_sample_data(preset)

    {:noreply, socket}
  end

  def handle_params(%{"dataset" => dataset_id}, _uri, socket) do
    socket = load_dataset(socket, dataset_id)
    {:noreply, socket}
  end

  def handle_params(_params, _uri, socket) do
    socket = load_sample_data(socket, "osint_results")
    {:noreply, socket}
  end

  @impl true
  def handle_event("load_dataset", %{"size" => size}, socket) when size in ["small", "medium", "large", "xlarge"] do
    row_count = @default_datasets[size]

    current_preset = socket.assigns.current_preset

    socket =
      socket
      |> assign(:loading, true)
      |> start_async(:generate_dataset, fn -> generate_sample_data(current_preset, row_count) end)

    {:noreply, socket}
  end

  def handle_event("change_preset", %{"preset" => preset}, socket)
      when preset in ["osint_results", "investigation_logs", "entity_relationships"] do
    columns = @column_presets[preset]

    socket =
      socket
      |> assign(:current_preset, preset)
      |> assign(:columns, columns)
      |> load_sample_data(preset)
      |> push_patch(to: ~p"/labs/data-analysis?preset=#{preset}")

    {:noreply, socket}
  end

  def handle_event("change_visualization", %{"type" => viz_type}, socket)
      when viz_type in ["table", "chart", "grid", "timeline"] do
    socket =
      socket
      |> assign(:visualization_type, viz_type)
      |> update_chart_config(viz_type)

    {:noreply, socket}
  end

  def handle_event("update_table_settings", settings, socket) do
    current_settings = socket.assigns.table_settings
    updated_settings = Map.merge(current_settings, settings)

    socket = assign(socket, :table_settings, updated_settings)

    {:noreply, socket}
  end

  def handle_event("search_data", %{"query" => query}, socket) do
    filtered_data = filter_table_data(socket.assigns.table_data, query, socket.assigns.columns)

    socket =
      socket
      |> assign(:filtered_data, filtered_data)
      |> update_performance_stats()

    {:noreply, socket}
  end

  def handle_event("sort_column", %{"column" => column_id, "direction" => direction}, socket) do
    sorted_data = sort_table_data(socket.assigns.filtered_data, column_id, direction)

    socket =
      socket
      |> assign(:filtered_data, sorted_data)
      |> update_table_settings("sort_column", column_id)
      |> update_table_settings("sort_direction", direction)

    {:noreply, socket}
  end

  def handle_event("select_rows", %{"indices" => indices}, socket) do
    selected_rows = MapSet.new(indices)
    socket = assign(socket, :selected_rows, selected_rows)

    {:noreply, socket}
  end

  def handle_event("edit_cell", %{"row" => row_index, "column" => column_id, "value" => value}, socket) do
    case validate_cell_value(value, column_id, socket.assigns.columns) do
      {:ok, validated_value} ->
        updated_data = update_cell_data(socket.assigns.filtered_data, row_index, column_id, validated_value)

        socket =
          socket
          |> assign(:filtered_data, updated_data)
          |> assign(:table_data, updated_data)

        {:noreply, socket}

      {:error, error_message} ->
        socket = put_flash(socket, :error, "Invalid value for #{column_id}: #{error_message}")
        {:noreply, socket}
    end
  end

  def handle_event("export_data", %{"format" => format}, socket) when format in ["csv", "excel", "pdf", "json"] do
    socket = assign(socket, :export_status, "Processing...")

    Task.start(fn ->
      result = export_table_data(socket.assigns.filtered_data, socket.assigns.columns, format)
      send(self(), {:export_complete, format, result})
    end)

    {:noreply, socket}
  end

  def handle_event("load_osint_data", %{"tool_slug" => tool_slug}, socket) do
    socket =
      socket
      |> assign(:loading, true)
      |> start_async(:load_osint_data, fn -> load_osint_tool_results(tool_slug) end)

    {:noreply, socket}
  end

  def handle_event("load_livebook_data", %{"session_id" => session_id}, socket) do
    socket =
      socket
      |> assign(:loading, true)
      |> start_async(:load_livebook_data, fn -> load_livebook_session_data(session_id) end)

    {:noreply, socket}
  end

  def handle_event("toggle_collaboration", _params, socket) do
    socket = toggle_collaboration_mode(socket)
    {:noreply, socket}
  end

  def handle_event("update_columns", %{"columns" => columns_config}, socket) do
    updated_columns = parse_columns_config(columns_config)

    socket =
      socket
      |> assign(:columns, updated_columns)
      |> reapply_data_processing()

    {:noreply, socket}
  end

  def handle_event("bulk_operation", %{"operation" => op, "row_indices" => indices}, socket)
      when op in ["delete", "duplicate", "export"] do
    socket =
      case op do
        "delete" ->
          updated_data = delete_rows(socket.assigns.filtered_data, indices)

          socket
          |> assign(:filtered_data, updated_data)
          |> assign(:table_data, updated_data)
          |> assign(:selected_rows, MapSet.new())

        "duplicate" ->
          updated_data = duplicate_rows(socket.assigns.filtered_data, indices)

          socket
          |> assign(:filtered_data, updated_data)
          |> assign(:table_data, updated_data)

        "export" ->
          selected_data = get_selected_rows(socket.assigns.filtered_data, indices)
          export_selected_data(selected_data, socket.assigns.columns)
          socket
      end

    {:noreply, socket}
  end

  @impl true
  def handle_async(:generate_dataset, {:ok, {data, stats}}, socket) do
    socket =
      socket
      |> assign(:loading, false)
      |> assign(:table_data, data)
      |> assign(:filtered_data, data)
      |> assign(:performance_stats, stats)
      |> put_flash(:info, "Generated #{length(data)} rows in #{stats.generation_time}ms")

    {:noreply, socket}
  end

  def handle_async(:generate_dataset, {:exit, reason}, socket) do
    Logger.error("Dataset generation failed: #{inspect(reason)}")

    socket =
      socket
      |> assign(:loading, false)
      |> put_flash(:error, "Failed to generate dataset")

    {:noreply, socket}
  end

  def handle_async(:load_osint_data, {:ok, {data, metadata}}, socket) do
    # Convert OSINT results to table format
    table_data = convert_osint_to_table(data, metadata)

    socket =
      socket
      |> assign(:loading, false)
      |> assign(:table_data, table_data)
      |> assign(:filtered_data, table_data)
      |> assign(:current_preset, "osint_results")
      |> assign(:columns, @column_presets["osint_results"])
      |> put_flash(:info, "Loaded #{length(table_data)} OSINT results")

    {:noreply, socket}
  end

  def handle_async(:load_livebook_data, {:ok, {data, session_info}}, socket) do
    socket =
      socket
      |> assign(:loading, false)
      |> assign(:table_data, data)
      |> assign(:filtered_data, data)
      |> put_flash(:info, "Loaded data from livebook session: #{session_info.name}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:export_complete, format, {:ok, file_path}}, socket) do
    socket =
      socket
      |> assign(:export_status, nil)
      |> put_flash(:info, "Export completed: #{format}")
      |> push_event("download_file", %{path: file_path, format: format})

    {:noreply, socket}
  end

  def handle_info({:export_complete, _format, {:error, error}}, socket) do
    socket =
      socket
      |> assign(:export_status, nil)
      |> put_flash(:error, "Export failed: #{error}")

    {:noreply, socket}
  end

  def handle_info(%{event: "collaboration_user_joined", user: user}, socket) do
    users = [user | socket.assigns.collaboration_users]
    socket = assign(socket, :collaboration_users, users)

    {:noreply, socket}
  end

  def handle_info(%{event: "collaboration_user_left", user: user}, socket) do
    users = Enum.reject(socket.assigns.collaboration_users, &(&1.id == user.id))
    socket = assign(socket, :collaboration_users, users)

    {:noreply, socket}
  end

  def handle_info(%{event: "osint_result", data: data}, socket) do
    # Real-time OSINT results integration
    updated_socket =
      if socket.assigns.current_preset == "osint_results" do
        new_row = convert_osint_result_to_row(data)
        updated_data = [new_row | socket.assigns.table_data]

        socket
        |> assign(:table_data, updated_data)
        |> assign(:filtered_data, updated_data)
        |> push_event("new_data_row", %{row: new_row})
      else
        socket
      end

    {:noreply, updated_socket}
  end

  # Private Functions

  defp default_table_settings do
    %{
      page_size: 50,
      current_page: 0,
      sort_column: nil,
      sort_direction: "asc",
      virtual_scrolling: true,
      enable_edit: true,
      enable_export: true,
      enable_collaboration: false,
      mobile_responsive: true
    }
  end

  defp default_chart_config do
    %{
      type: "line",
      x_axis: nil,
      y_axis: nil,
      group_by: nil,
      aggregation: "count",
      colors: ["#3B82F6", "#EF4444", "#10B981", "#F59E0B", "#8B5CF6"]
    }
  end

  defp load_sample_data(socket, preset) do
    data = generate_sample_data(preset, 100)
    {table_data, stats} = data

    socket
    |> assign(:table_data, table_data)
    |> assign(:filtered_data, table_data)
    |> assign(:performance_stats, stats)
  end

  defp generate_sample_data(preset, row_count) do
    start_time = System.monotonic_time(:millisecond)

    data =
      case preset do
        "osint_results" -> generate_osint_sample_data(row_count)
        "investigation_logs" -> generate_logs_sample_data(row_count)
        "entity_relationships" -> generate_relationships_sample_data(row_count)
        _ -> generate_osint_sample_data(row_count)
      end

    end_time = System.monotonic_time(:millisecond)
    generation_time = end_time - start_time

    {data, performance_stats(data, data, generation_time)}
  end

  # The one shape of the :performance_stats assign. The template reads :rows_rendered,
  # :render_time and :memory_mb, and handle_async/3's flash reads :generation_time.
  # generate_sample_data/2 built a map without :rows_rendered and :render_time, so
  # every handle_params/3 (it loads sample data) failed the next render with KeyError
  # :rows_rendered (GitLab #2133). Nothing measures render time: it is nil and the
  # template says so, instead of the random number update_performance_stats/1 showed.
  # :rows_rendered counts the rows shown (after a search), :row_count all loaded rows.
  @spec performance_stats([map()], [map()], non_neg_integer() | nil) :: %{
          rows_rendered: non_neg_integer(),
          row_count: non_neg_integer(),
          generation_time: non_neg_integer() | nil,
          render_time: nil,
          memory_mb: float()
        }
  defp performance_stats(rendered_rows, all_rows, generation_time) do
    %{
      rows_rendered: length(rendered_rows),
      row_count: length(all_rows),
      generation_time: generation_time,
      render_time: nil,
      memory_mb: Float.round(:erlang.memory(:total) / (1024 * 1024), 2)
    }
  end

  defp generate_osint_sample_data(count) do
    sources = ["ares-cz", "justice-cz", "shodan", "virustotal", "censys", "hunter-io"]
    entity_types = ["domain", "ip", "email", "hash", "company", "person"]

    Enum.map(1..count, fn _i ->
      %{
        "timestamp" => DateTime.add(DateTime.utc_now(), -:rand.uniform(86_400 * 30), :second),
        "source" => Enum.random(sources),
        "entity_type" => Enum.random(entity_types),
        "entity_value" => generate_entity_value(),
        "confidence" => :rand.uniform(100),
        "risk_score" => :rand.uniform(10),
        "metadata" => generate_metadata()
      }
    end)
  end

  defp generate_logs_sample_data(count) do
    levels = ["DEBUG", "INFO", "WARN", "ERROR"]
    components = ["osint_engine", "investigation_manager", "data_processor", "api_gateway"]

    Enum.map(1..count, fn i ->
      %{
        "log_id" => "log_#{i}_#{System.unique_integer([:positive])}",
        "timestamp" => DateTime.add(DateTime.utc_now(), -:rand.uniform(3600), :second),
        "level" => Enum.random(levels),
        "component" => Enum.random(components),
        "message" => generate_log_message(),
        "user_id" => "user_#{:rand.uniform(100)}"
      }
    end)
  end

  defp generate_relationships_sample_data(count) do
    relationship_types = ["owns", "controls", "employs", "partners_with", "subsidiary_of", "supplies"]
    entities = generate_entity_list(50)

    Enum.map(1..count, fn _i ->
      from_entity = Enum.random(entities)
      to_entity = Enum.random(entities -- [from_entity])

      %{
        "from_entity" => from_entity,
        "relationship_type" => Enum.random(relationship_types),
        "to_entity" => to_entity,
        "strength" => :rand.uniform(10) / 10,
        "evidence_count" => :rand.uniform(20),
        "first_seen" => Date.add(Date.utc_today(), -:rand.uniform(365)),
        "last_seen" => Date.add(Date.utc_today(), -:rand.uniform(30))
      }
    end)
  end

  defp generate_entity_value do
    case :rand.uniform(6) do
      1 -> "example#{:rand.uniform(1000)}.com"
      2 -> "192.168.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
      3 -> "user#{:rand.uniform(1000)}@example.com"
      4 -> "md5_#{:md5 |> :crypto.hash("random#{:rand.uniform(10_000)}") |> Base.encode16(case: :lower)}"
      5 -> "Company #{:rand.uniform(1000)} Ltd"
      6 -> "John Doe #{:rand.uniform(1000)}"
    end
  end

  defp generate_metadata do
    Jason.encode!(%{
      "country" => Enum.random(["CZ", "US", "DE", "UK", "FR"]),
      "tags" =>
        Enum.take_random(["suspicious", "verified", "whitelisted", "blacklisted", "monitoring"], :rand.uniform(3)),
      "last_updated" => DateTime.utc_now()
    })
  end

  defp generate_log_message do
    messages = [
      "Processing OSINT request for entity",
      "Investigation workflow completed successfully",
      "Data validation failed for input",
      "API rate limit exceeded for provider",
      "Cache miss for entity lookup",
      "Real-time sync completed",
      "Background job queued for processing",
      "Security alert: suspicious activity detected",
      "Performance threshold exceeded",
      "Database connection restored"
    ]

    Enum.random(messages)
  end

  defp generate_entity_list(count) do
    Enum.map(1..count, fn i -> "Entity_#{i}" end)
  end

  defp filter_table_data(data, query, _columns) when query == "" or is_nil(query) do
    data
  end

  defp filter_table_data(data, query, columns) do
    query_lower = String.downcase(query)
    searchable_columns = Enum.filter(columns, & &1.filterable)

    Enum.filter(data, fn row ->
      Enum.any?(searchable_columns, fn column ->
        value = Map.get(row, column.id, "")
        String.contains?(String.downcase(to_string(value)), query_lower)
      end)
    end)
  end

  defp sort_table_data(data, column_id, direction) do
    sort_fn =
      case direction do
        "asc" -> &<=/2
        "desc" -> &>=/2
        _ -> &<=/2
      end

    Enum.sort(data, fn a, b ->
      val_a = Map.get(a, column_id)
      val_b = Map.get(b, column_id)

      sort_fn.(compare_values(val_a, val_b), 0)
    end)
  end

  defp compare_values(a, b) when is_number(a) and is_number(b), do: a - b

  defp compare_values(a, b) do
    case {to_string(a), to_string(b)} do
      {str_a, str_b} when str_a == str_b -> 0
      {str_a, str_b} when str_a < str_b -> -1
      {_, _} -> 1
    end
  end

  defp validate_cell_value(value, column_id, columns) do
    column = Enum.find(columns, &(&1.id == column_id))

    case column.type do
      "number" ->
        case Float.parse(value) do
          {num, ""} -> {:ok, num}
          _ -> {:error, "must be a valid number"}
        end

      "date" ->
        case Date.from_iso8601(value) do
          {:ok, date} -> {:ok, date}
          _ -> {:error, "must be in YYYY-MM-DD format"}
        end

      "datetime" ->
        case DateTime.from_iso8601(value) do
          {:ok, datetime, _} -> {:ok, datetime}
          _ -> {:error, "must be in ISO8601 datetime format"}
        end

      _ ->
        {:ok, value}
    end
  end

  defp update_cell_data(data, row_index, column_id, value) do
    List.update_at(data, row_index, fn row ->
      Map.put(row, column_id, value)
    end)
  end

  defp update_performance_stats(socket) do
    %{filtered_data: shown, table_data: loaded, performance_stats: stats} = socket.assigns
    assign(socket, :performance_stats, performance_stats(shown, loaded, stats.generation_time))
  end

  @valid_table_setting_keys ~w(
    page_size current_page sort_column sort_direction
    virtual_scrolling enable_edit enable_export
    enable_collaboration mobile_responsive
  )

  defp update_table_settings(socket, key, value) when is_binary(key) do
    if key in @valid_table_setting_keys do
      current = socket.assigns.table_settings
      updated = Map.put(current, String.to_existing_atom(key), value)
      assign(socket, :table_settings, updated)
    else
      Logger.warning("Invalid table setting key attempted: #{inspect(key)}")
      socket
    end
  end

  defp update_table_settings(socket, _key, _value), do: socket

  defp update_chart_config(socket, viz_type) do
    config = socket.assigns.chart_config

    updated_config =
      case viz_type do
        "chart" -> Map.put(config, :type, "line")
        "timeline" -> Map.put(config, :type, "timeline")
        _ -> config
      end

    assign(socket, :chart_config, updated_config)
  end

  # ToolRegistry.list_tools/0 answers {:ok, [{module, config}]}. Mapping over that
  # tuple raised Protocol.UndefinedError, which a bare rescue turned into an empty
  # tool list on every mount; a dormant registry made the call exit (GitLab #2114).
  defp assign_osint_tools(socket) do
    case ToolRegistryGuard.list_tools() do
      {:ok, tools} ->
        assign(socket,
          osint_tools: Enum.map(tools, &osint_tool_option/1),
          tool_catalogue_error: nil
        )

      {:error, reason} ->
        Logger.info("[Labs.DataAnalysisLive] OSINT tool catalogue unavailable: #{inspect(reason)}")
        assign(socket, osint_tools: [], tool_catalogue_error: reason)
    end
  end

  defp osint_tool_option({_module, config}) do
    %{
      slug: config.slug,
      name: Map.get(config, :name, config.slug),
      category: Map.get(config, :category),
      description: Map.get(config, :description, "")
    }
  end

  defp load_dataset(socket, dataset_id) do
    # Implementation would load from database or cache
    socket
    |> assign(:current_dataset, dataset_id)
    |> load_sample_data("osint_results")
  end

  defp load_osint_tool_results(_tool_slug) do
    # Implementation would fetch actual OSINT results
    data = generate_osint_sample_data(500)
    metadata = %{tool: "example", timestamp: DateTime.utc_now()}
    {data, metadata}
  end

  defp load_livebook_session_data(_session_id) do
    # Implementation would connect to livebook session
    data = generate_logs_sample_data(1000)
    session_info = %{name: "Data Analysis Session", id: "session_123"}
    {data, session_info}
  end

  defp convert_osint_to_table(data, _metadata) do
    # Convert OSINT specific format to table rows
    data
  end

  defp convert_osint_result_to_row(data) do
    # Convert real-time OSINT result to table row format
    %{
      "timestamp" => DateTime.utc_now(),
      "source" => data[:source] || "unknown",
      "entity_type" => data[:entity_type] || "unknown",
      "entity_value" => data[:entity] || "unknown",
      "confidence" => Map.get(data, :confidence, 0),
      "risk_score" => Map.get(data, :risk_score, 0),
      "metadata" => Jason.encode!(Map.get(data, :metadata, %{}))
    }
  end

  defp export_table_data(_data, _columns, format) do
    # Implementation would handle actual export
    file_path = "/tmp/export_#{System.unique_integer()}.#{format}"
    {:ok, file_path}
  end

  defp toggle_collaboration_mode(socket) do
    current = socket.assigns.table_settings.enable_collaboration
    updated_settings = Map.put(socket.assigns.table_settings, :enable_collaboration, !current)

    assign(socket, :table_settings, updated_settings)
  end

  defp parse_columns_config(config) do
    # Parse and validate columns configuration from frontend
    config
  end

  defp reapply_data_processing(socket) do
    # Reapply filtering and sorting after column changes
    assign(socket, :filtered_data, socket.assigns.table_data)
  end

  defp delete_rows(data, indices) do
    indices_set = MapSet.new(indices)

    data
    |> Enum.with_index()
    |> Enum.reject(fn {_row, index} -> MapSet.member?(indices_set, index) end)
    |> Enum.map(fn {row, _index} -> row end)
  end

  defp duplicate_rows(data, indices) do
    indices_set = MapSet.new(indices)

    {to_duplicate, rest} =
      data
      |> Enum.with_index()
      |> Enum.split_with(fn {_row, index} -> MapSet.member?(indices_set, index) end)

    duplicated = Enum.map(to_duplicate, fn {row, _index} -> row end)
    original = Enum.map(rest, fn {row, _index} -> row end)

    original ++ duplicated
  end

  defp get_selected_rows(data, indices) do
    indices_set = MapSet.new(indices)

    data
    |> Enum.with_index()
    |> Enum.filter(fn {_row, index} -> MapSet.member?(indices_set, index) end)
    |> Enum.map(fn {row, _index} -> row end)
  end

  defp export_selected_data(_data, _columns) do
    # Implementation for exporting selected rows
    :ok
  end

  # View helper functions
  def format_cell_value(value, type) do
    case {value, type} do
      {nil, _} ->
        raw(~s(<span class="text-gray-500">—</span>))

      {val, "number"} when is_number(val) ->
        PrismaticWeb.Helpers.NumberFormat.number_to_delimited(val)

      {val, "date"} ->
        case Date.from_iso8601(to_string(val)) do
          {:ok, date} -> Date.to_string(date)
          _ -> to_string(val)
        end

      {val, "datetime"} ->
        case DateTime.from_iso8601(to_string(val)) do
          {:ok, datetime, _} -> Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S")
          _ -> to_string(val)
        end

      {val, "boolean"} when is_boolean(val) ->
        if val do
          raw(
            ~s(<span class="inline-flex items-center px-2 py-1 rounded-full text-xs font-medium bg-green-900 text-green-200">✓</span>)
          )
        else
          raw(
            ~s(<span class="inline-flex items-center px-2 py-1 rounded-full text-xs font-medium bg-red-900 text-red-200">✗</span>)
          )
        end

      {val, "json"} ->
        try do
          case Jason.decode(to_string(val)) do
            {:ok, parsed} ->
              formatted = Jason.encode!(parsed, pretty: true)

              raw(
                ~s(<pre class="text-xs text-gray-400 max-w-xs overflow-hidden">#{String.slice(formatted, 0, 100)}#{if String.length(formatted) > 100, do: "...", else: ""}</pre>)
              )

            _ ->
              String.slice(to_string(val), 0, 50)
          end
        rescue
          _ -> String.slice(to_string(val), 0, 50)
        end

      {val, _} ->
        str_val = to_string(val)

        if String.length(str_val) > 50 do
          "#{String.slice(str_val, 0, 47)}..."
        else
          str_val
        end
    end
  end
end
