defmodule Prismatic.NCLB.DocUpdater do
  @moduledoc """
  Dynamic document updater for NCLB (No Claim Left Behind) enforcement.

  Automatically updates documentation with real-time metrics, replacing all
  hardcoded claims with live data from the platform metrics system.

  ## Features

  - Template-based document generation with dynamic substitution
  - Real-time metric injection into documentation
  - Automated documentation refresh on metric changes
  - Rollback support for failed updates
  - Version tracking and change detection

  ## Supported Documents

  - CLAUDE.md (main platform documentation)
  - AGENTS.md (agent ecosystem documentation)
  - Module documentation across .claude/ hierarchy
  - App-specific CLAUDE.md files
  """

  use GenServer
  require Logger

  alias Prismatic.NCLB.{PlatformMetrics, ClaimRegistry, EvidenceCollector}

  @update_interval_ms 300_000  # 5 minutes
  @template_dir ".claude/templates"
  @backup_dir ".claude/backups"

  @supported_documents [
    %{
      source: "CLAUDE.md",
      template: "CLAUDE.md.eex",
      priority: :critical,
      auto_update: true
    },
    %{
      source: "AGENTS.md",
      template: "AGENTS.md.eex",
      priority: :high,
      auto_update: true
    },
    %{
      source: ".claude/modules/core/core-platform.md",
      template: "core-platform.md.eex",
      priority: :high,
      auto_update: true
    }
  ]

  defmodule UpdateResult do
    @moduledoc "Result of document update operation"

    defstruct [
      :document,
      :status,
      :changes_made,
      :backup_path,
      :errors,
      :updated_at,
      :metrics_snapshot
    ]

    @type status :: :success | :partial | :failed | :no_changes

    @type t :: %__MODULE__{
      document: String.t(),
      status: status(),
      changes_made: [String.t()],
      backup_path: String.t() | nil,
      errors: [String.t()],
      updated_at: DateTime.t(),
      metrics_snapshot: map()
    }
  end

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Update a specific document with current metrics.
  """
  def update_document(document_path) do
    GenServer.call(__MODULE__, {:update_document, document_path}, 5_000)
  end

  @doc """
  Update all supported documents.
  """
  def update_all_documents do
    GenServer.cast(__MODULE__, :update_all_documents)
  end

  @doc """
  Get the status of the last update operation.
  """
  def get_update_status do
    GenServer.call(__MODULE__, :get_update_status, 5_000)
  end

  @doc """
  Create or update document templates.
  """
  def create_template(document_path, template_content) do
    GenServer.call(__MODULE__, {:create_template, document_path, template_content}, 5_000)
  end

  @doc """
  Get available templates.
  """
  def list_templates do
    GenServer.call(__MODULE__, :list_templates, 5_000)
  end

  @doc """
  Rollback a document to its previous version.
  """
  def rollback_document(document_path) do
    GenServer.call(__MODULE__, {:rollback_document, document_path}, 5_000)
  end

  @doc """
  Subscribe to document update events.
  """
  def subscribe do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "document_updates")
  end

  # GenServer Callbacks

  @impl true
  def init(opts) do
    # Create directories
    ensure_directories()

    # Create ETS table for update status
    :ets.new(:doc_update_status, [:named_table, :public, read_concurrency: true])

    # Initialize templates if they don't exist
    initialize_templates()

    # Schedule initial update
    interval = Keyword.get(opts, :update_interval_ms, @update_interval_ms)
    timer = Process.send_after(self(), :update_documents, 10_000)  # Initial delay

    state = %{
      update_interval_ms: interval,
      timer: timer,
      updating: false,
      last_update: nil,
      update_stats: %{
        total_updates: 0,
        successful_updates: 0,
        failed_updates: 0
      }
    }

    Logger.info("DocUpdater started with #{interval}ms update interval")
    {:ok, state}
  end

  @impl true
  def handle_call({:update_document, document_path}, _from, state) do
    case find_document_config(document_path) do
      {:ok, doc_config} ->
        result = update_single_document(doc_config)
        store_update_result(document_path, result)
        {:reply, {:ok, result}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call(:get_update_status, _from, state) do
    status = %{
      last_update: state.last_update,
      update_stats: state.update_stats,
      updating: state.updating,
      supported_documents: length(@supported_documents)
    }
    {:reply, status, state}
  end

  def handle_call({:create_template, document_path, template_content}, _from, state) do
    case create_template_file(document_path, template_content) do
      :ok ->
        {:reply, :ok, state}
      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call(:list_templates, _from, state) do
    templates = list_available_templates()
    {:reply, templates, state}
  end

  def handle_call({:rollback_document, document_path}, _from, state) do
    case perform_rollback(document_path) do
      {:ok, backup_path} ->
        {:reply, {:ok, backup_path}, state}
      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_cast(:update_all_documents, state) do
    send(self(), :update_documents)
    {:noreply, state}
  end

  @impl true
  def handle_info(:update_documents, %{updating: true} = state) do
    Logger.debug("Document update already in progress, skipping")
    schedule_next_update(state)
    {:noreply, state}
  end

  def handle_info(:update_documents, state) do
    Logger.debug("Starting document updates")

    # Mark as updating
    state = %{state | updating: true}

    # Update documents asynchronously
    task = Task.async(fn -> update_all_documents_sync() end)

    # Schedule next update
    schedule_next_update(state)

    {:noreply, Map.put(state, :update_task, task)}
  end

  def handle_info({ref, update_results}, state) when is_reference(ref) do
    # Document updates completed
    Process.demonitor(ref, [:flush])

    # Store all update results
    Enum.each(update_results, fn {doc_path, result} ->
      store_update_result(doc_path, result)
    end)

    # Update stats
    stats = update_stats(state.update_stats, update_results)

    # Broadcast completion
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "document_updates",
      {:documents_updated, length(update_results)})

    Logger.info("Document updates completed: #{length(update_results)} documents processed")

    {:noreply, %{state |
      updating: false,
      update_task: nil,
      last_update: DateTime.utc_now(),
      update_stats: stats
    }}
  end

  def handle_info({:DOWN, ref, :process, _pid, reason}, state) when is_reference(ref) do
    # Document update failed
    Logger.error("Document update failed: #{inspect(reason)}")

    {:noreply, %{state |
      updating: false,
      update_task: nil
    }}
  end

  # Private Functions

  defp update_all_documents_sync do
    # Get current metrics
    case PlatformMetrics.get_metrics() do
      {:ok, metrics} ->
        # Update each supported document
        results = Enum.map(@supported_documents, fn doc_config ->
          {doc_config.source, update_single_document(doc_config, metrics)}
        end)

        results

      {:error, reason} ->
        Logger.error("Failed to get metrics for document update: #{reason}")
        []
    end
  end

  defp update_single_document(doc_config, metrics \\ nil) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Get current metrics if not provided
      metrics = metrics || get_current_metrics()

      # Read current document
      platform_root = get_platform_root()
      doc_path = Path.join(platform_root, doc_config.source)
      original_content = File.read!(doc_path)

      # Read template
      template_path = get_template_path(doc_config.template)
      template_content = File.read!(template_path)

      # Generate new content
      new_content = render_template(template_content, metrics)

      # Check for changes
      if original_content == new_content do
        %UpdateResult{
          document: doc_config.source,
          status: :no_changes,
          changes_made: [],
          backup_path: nil,
          errors: [],
          updated_at: DateTime.utc_now(),
          metrics_snapshot: metrics
        }
      else
        # Create backup
        backup_path = create_backup(doc_path, original_content)

        # Write new content
        File.write!(doc_path, new_content)

        # Analyze changes
        changes = analyze_changes(original_content, new_content)

        update_time = System.monotonic_time(:millisecond) - start_time

        %UpdateResult{
          document: doc_config.source,
          status: :success,
          changes_made: changes,
          backup_path: backup_path,
          errors: [],
          updated_at: DateTime.utc_now(),
          metrics_snapshot: metrics
        }
      end
    rescue
      e ->
        Logger.error("Failed to update document #{doc_config.source}: #{inspect(e)}")

        %UpdateResult{
          document: doc_config.source,
          status: :failed,
          changes_made: [],
          backup_path: nil,
          errors: [inspect(e)],
          updated_at: DateTime.utc_now(),
          metrics_snapshot: %{}
        }
    end
  end

  defp get_current_metrics do
    case PlatformMetrics.get_metrics() do
      {:ok, metrics} -> metrics
      {:error, _} -> get_fallback_metrics()
    end
  end

  defp get_fallback_metrics do
    # Fallback metrics when platform metrics are not available
    %{
      agents: %{aiad_agents: 0, runtime_agents: 0, total_agents: 0},
      commands: %{aiad_commands: 0, mix_tasks: 0, total_commands: 0},
      platform: %{apps: %{total_count: 0, prismatic_count: 0}, loc: %{total_loc: 0}},
      quality: %{overall_score: 0, compilation_warnings: 0},
      infrastructure: %{trinity_gate_layers: 0, osint_tool_count: 0},
      evolution: %{current_generation: 0, apex_fitness: 0.0}
    }
  end

  defp render_template(template_content, metrics) do
    # Use EEx to render template with metrics
    try do
      EEx.eval_string(template_content, [metrics: metrics])
    rescue
      e ->
        Logger.error("Template rendering failed: #{inspect(e)}")
        template_content  # Return original template on error
    end
  end

  defp analyze_changes(original_content, new_content) do
    # Simple diff analysis
    original_lines = String.split(original_content, "\n")
    new_lines = String.split(new_content, "\n")

    changes = []

    # Check for line count changes
    changes = if length(original_lines) != length(new_lines) do
      ["Line count changed from #{length(original_lines)} to #{length(new_lines)}"] ++ changes
    else
      changes
    end

    # Check for specific metric changes
    changes = check_metric_changes(original_content, new_content) ++ changes

    changes
  end

  defp check_metric_changes(original, new) do
    changes = []

    # Agent count changes
    changes = check_pattern_change(original, new, ~r/(\d{1,3}(?:,\d{3})*)\s+AIAD agents/, "AIAD agents") ++ changes

    # Command count changes
    changes = check_pattern_change(original, new, ~r/(\d{1,3}(?:,\d{3})*)\s+AIAD commands/, "AIAD commands") ++ changes

    # LOC changes
    changes = check_pattern_change(original, new, ~r/([\d.]+[KM]?)\s+LOC/, "lines of code") ++ changes

    # Quality score changes
    changes = check_pattern_change(original, new, ~r/Quality (\d+)\/100/, "quality score") ++ changes

    changes
  end

  defp check_pattern_change(original, new, pattern, description) do
    original_match = Regex.run(pattern, original)
    new_match = Regex.run(pattern, new)

    case {original_match, new_match} do
      {[_, old_value], [_, new_value]} when old_value != new_value ->
        ["#{description} changed from #{old_value} to #{new_value}"]

      _ ->
        []
    end
  end

  defp create_backup(doc_path, content) do
    backup_dir = Path.join(get_platform_root(), @backup_dir)
    File.mkdir_p!(backup_dir)

    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    filename = Path.basename(doc_path) <> ".#{timestamp}.bak"
    backup_path = Path.join(backup_dir, filename)

    File.write!(backup_path, content)
    backup_path
  end

  # Template Management

  defp ensure_directories do
    platform_root = get_platform_root()
    template_dir = Path.join(platform_root, @template_dir)
    backup_dir = Path.join(platform_root, @backup_dir)

    File.mkdir_p!(template_dir)
    File.mkdir_p!(backup_dir)
  end

  defp initialize_templates do
    # Create default templates if they don't exist
    Enum.each(@supported_documents, fn doc_config ->
      template_path = get_template_path(doc_config.template)

      unless File.exists?(template_path) do
        create_default_template(doc_config.source, template_path)
      end
    end)
  end

  defp create_default_template(source_path, template_path) do
    platform_root = get_platform_root()
    source_full_path = Path.join(platform_root, source_path)

    case File.read(source_full_path) do
      {:ok, content} ->
        # Convert static content to dynamic template
        template_content = convert_to_template(content)
        File.write!(template_path, template_content)
        Logger.info("Created template: #{template_path}")

      {:error, reason} ->
        Logger.warning("Could not create template for #{source_path}: #{reason}")
    end
  end

  defp convert_to_template(content) do
    # Replace common hardcoded values with EEx expressions
    content
    |> replace_metric_patterns()
    |> add_template_header()
  end

  defp replace_metric_patterns(content) do
    # Replace agent counts
    content = Regex.replace(~r/\d{1,3}(?:,\d{3})*\s+AIAD agents/,
                           content,
                           "<%= get_in(metrics, [:agents, :aiad_agents]) || 0 %> AIAD agents")

    # Replace command counts
    content = Regex.replace(~r/\d{1,3}(?:,\d{3})*\s+AIAD commands/,
                           content,
                           "<%= get_in(metrics, [:commands, :aiad_commands]) || 0 %> AIAD commands")

    # Replace mix tasks
    content = Regex.replace(~r/(\d+)\s+mix tasks/,
                           content,
                           "<%= get_in(metrics, [:commands, :mix_tasks]) || 0 %> mix tasks")

    # Replace app counts
    content = Regex.replace(~r/(\d+)\s+apps \((\d+)\s+Prismatic\)/,
                           content,
                           "<%= get_in(metrics, [:platform, :apps, :total_count]) || 0 %> apps (<%= get_in(metrics, [:platform, :apps, :prismatic_count]) || 0 %> Prismatic)")

    # Replace LOC
    content = Regex.replace(~r/([\d.]+[KM]?)\s+LOC/,
                           content,
                           "<%= get_in(metrics, [:platform, :loc, :formatted_total]) || \"0\" %> LOC")

    # Replace quality scores
    content = Regex.replace(~r/Quality (\d+)\/100/,
                           content,
                           "Quality <%= get_in(metrics, [:quality, :overall_score]) || 0 %>/100")

    content
  end

  defp add_template_header(content) do
    header = """
    <%#
    This is a dynamic template for NCLB (No Claim Left Behind) enforcement.
    All metrics are automatically updated from live platform data.
    Generated at: <%= DateTime.utc_now() |> DateTime.to_iso8601() %>
    %>
    """

    header <> content
  end

  defp get_template_path(template_filename) do
    platform_root = get_platform_root()
    Path.join([platform_root, @template_dir, template_filename])
  end

  defp create_template_file(document_path, template_content) do
    try do
      # Derive template filename from document path
      template_filename = Path.basename(document_path) <> ".eex"
      template_path = get_template_path(template_filename)

      File.write!(template_path, template_content)
      Logger.info("Created template: #{template_path}")

      :ok
    rescue
      e ->
        {:error, inspect(e)}
    end
  end

  defp list_available_templates do
    template_dir = Path.join(get_platform_root(), @template_dir)

    case File.ls(template_dir) do
      {:ok, files} ->
        files
        |> Enum.filter(fn file -> String.ends_with?(file, ".eex") end)
        |> Enum.map(fn file ->
          template_path = Path.join(template_dir, file)
          %{
            filename: file,
            path: template_path,
            size: File.stat!(template_path).size,
            modified: File.stat!(template_path).mtime
          }
        end)

      {:error, _} ->
        []
    end
  end

  defp perform_rollback(document_path) do
    backup_dir = Path.join(get_platform_root(), @backup_dir)
    filename = Path.basename(document_path)

    # Find the most recent backup
    backup_pattern = Path.join(backup_dir, "#{filename}.*.bak")

    case Path.wildcard(backup_pattern) |> Enum.sort() |> List.last() do
      nil ->
        {:error, :no_backup_found}

      backup_path ->
        platform_root = get_platform_root()
        doc_path = Path.join(platform_root, document_path)

        case File.cp(backup_path, doc_path) do
          :ok ->
            Logger.info("Rolled back #{document_path} from #{backup_path}")
            {:ok, backup_path}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  # Utility Functions

  defp find_document_config(document_path) do
    case Enum.find(@supported_documents, fn doc -> doc.source == document_path end) do
      nil -> {:error, :unsupported_document}
      doc_config -> {:ok, doc_config}
    end
  end

  defp store_update_result(document_path, result) do
    :ets.insert(:doc_update_status, {document_path, result})

    # Broadcast update result
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "document_updates",
      {:document_updated, document_path, result.status})
  end

  defp schedule_next_update(state) do
    if state.timer, do: Process.cancel_timer(state.timer)
    timer = Process.send_after(self(), :update_documents, state.update_interval_ms)
    %{state | timer: timer}
  end

  defp update_stats(stats, update_results) do
    successful = Enum.count(update_results, fn {_doc, result} ->
      result.status in [:success, :no_changes]
    end)

    failed = Enum.count(update_results, fn {_doc, result} ->
      result.status == :failed
    end)

    %{stats |
      total_updates: stats.total_updates + length(update_results),
      successful_updates: stats.successful_updates + successful,
      failed_updates: stats.failed_updates + failed
    }
  end

  defp get_platform_root do
    case Application.get_env(:prismatic, :platform_root) do
      nil -> File.cwd!()
      root -> root
    end
  end
end
