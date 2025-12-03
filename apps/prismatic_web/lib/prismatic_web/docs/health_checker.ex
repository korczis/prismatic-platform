defmodule PrismaticWeb.Docs.HealthChecker do
  @moduledoc """
  Documentation health checker that orchestrates scanning and validation.

  This module provides the main interface for documentation health checking,
  combining the Scanner and LinkValidator to provide comprehensive health reports.
  """

  use GenServer

  alias PrismaticWeb.Docs.LinkValidator
  alias PrismaticWeb.Docs.Scanner
  alias PrismaticWeb.Telemetry.DocsHealth

  require Logger

  defstruct [
    :last_check_id,
    :last_report,
    :check_interval,
    :auto_check_enabled,
    :check_in_progress
  ]

  @default_check_interval to_timeout(hour: 1)

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get the latest health report.
  """
  @spec get_latest_report() :: {:ok, term()} | {:error, term()}
  def get_latest_report do
    GenServer.call(__MODULE__, :get_latest_report, 30_000)
  end

  @doc """
  Run a health check asynchronously and return check ID.
  """
  @spec run_health_check_async(term()) :: term()
  def run_health_check_async(opts \\ []) do
    GenServer.call(__MODULE__, {:run_health_check_async, opts}, 30_000)
  end

  @doc """
  Run a health check synchronously and return the report.
  """
  @spec run_health_check_sync(term()) :: term()
  def run_health_check_sync(opts \\ []) do
    GenServer.call(__MODULE__, {:run_health_check_sync, opts}, to_timeout(minute: 5))
  end

  @doc """
  Export health report in specified format.
  """
  @spec export_report(term(), term()) :: term()
  def export_report(report, format) do
    case format do
      "csv" -> export_csv(report)
      "json" -> export_json(report)
      "html" -> export_html(report)
      _ -> {:error, "Unsupported format: #{format}"}
    end
  end

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(opts) do
    check_interval = Keyword.get(opts, :check_interval, @default_check_interval)
    auto_check_enabled = Keyword.get(opts, :auto_check_enabled, true)

    state = %__MODULE__{
      last_check_id: nil,
      last_report: nil,
      check_interval: check_interval,
      auto_check_enabled: auto_check_enabled,
      check_in_progress: false
    }

    # Schedule initial health check
    if auto_check_enabled do
      Process.send_after(self(), :run_scheduled_check, 5_000)
    end

    Logger.info("Documentation health checker started")
    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:get_latest_report, _from, state) do
    {:reply, state.last_report, state}
  end

  @impl true
  def handle_call({:run_health_check_async, opts}, _from, state) do
    if state.check_in_progress do
      {:reply, {:error, "Health check already in progress"}, state}
    else
      check_id = generate_check_id()

      # Start async health check
      Task.start(fn ->
        perform_health_check(check_id, opts)
      end)

      updated_state = %{state | last_check_id: check_id, check_in_progress: true}

      {:reply, {:ok, check_id}, updated_state}
    end
  end

  @impl true
  def handle_call({:run_health_check_sync, opts}, _from, state) do
    if state.check_in_progress do
      {:reply, {:error, "Health check already in progress"}, state}
    else
      check_id = generate_check_id()

      case perform_health_check(check_id, opts) do
        {:ok, report} ->
          updated_state = %{state | last_check_id: check_id, last_report: report, check_in_progress: false}

          {:reply, {:ok, report}, updated_state}

        {:error, reason} ->
          updated_state = %{state | check_in_progress: false}
          {:reply, {:error, reason}, updated_state}
      end
    end
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:run_scheduled_check, state) do
    if not state.check_in_progress and state.auto_check_enabled do
      check_id = generate_check_id()

      Task.start(fn ->
        perform_health_check(check_id, [])
      end)

      # Schedule next check
      Process.send_after(self(), :run_scheduled_check, state.check_interval)

      {:noreply, %{state | last_check_id: check_id, check_in_progress: true}}
    else
      # Reschedule if check in progress
      Process.send_after(self(), :run_scheduled_check, 30_000)
      {:noreply, state}
    end
  end

  @impl true
  def handle_info({:health_check_completed, check_id, report}, state) do
    if check_id == state.last_check_id do
      # Broadcast completion
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "docs_health_updates",
        {:health_check_completed, report}
      )

      updated_state = %{state | last_report: report, check_in_progress: false}

      {:noreply, updated_state}
    else
      {:noreply, state}
    end
  end

  # Private functions

  defp perform_health_check(check_id, opts) do
    start_time = System.monotonic_time(:millisecond)

    DocsHealth.emit_health_check_started(check_id)

    try do
      # Step 1: Scan all documentation
      Logger.info("Starting documentation scan for check #{check_id}")
      scan_start = System.monotonic_time(:millisecond)
      {:ok, scan_result} = Scanner.scan_documentation(opts)
      scan_duration = System.monotonic_time(:millisecond) - scan_start

      # Step 2: Validate all links
      Logger.info("Starting link validation for check #{check_id}")
      validation_start = System.monotonic_time(:millisecond)
      {:ok, validation_result} = LinkValidator.validate_links(scan_result.documents, opts)
      validation_duration = System.monotonic_time(:millisecond) - validation_start

      # Step 3: Generate comprehensive report with timing data
      report =
        generate_health_report(
          scan_result,
          validation_result,
          check_id,
          scan_duration,
          validation_duration
        )

      duration = System.monotonic_time(:millisecond) - start_time

      DocsHealth.emit_health_check_completed(check_id, duration, %{
        total_documents: report.summary.total_documents,
        valid_documents: report.summary.valid_documents,
        broken_links: report.summary.broken_links,
        orphaned_files: report.summary.orphaned_files
      })

      # Notify completion
      send(self(), {:health_check_completed, check_id, report})

      Logger.info("Documentation health check #{check_id} completed in #{duration}ms")
      {:ok, report}
    rescue
      error ->
        duration = System.monotonic_time(:millisecond) - start_time
        Logger.error("Documentation health check #{check_id} failed after #{duration}ms: #{inspect(error)}")
        {:error, {:health_check_failed, error}}
    end
  end

  defp generate_health_report(scan_result, validation_result, check_id, scan_duration, validation_duration) do
    # Combine scan and validation results
    documents_with_validation =
      Enum.map(scan_result.documents, fn doc ->
        # Find validation results for this document
        doc_validations = Enum.filter(validation_result.results, &(&1.source_file == doc.path))
        # Determine document status based on validation results
        status = determine_document_status(doc, doc_validations, scan_result.orphans)
        # Add validation issues
        issues = extract_validation_issues(doc_validations)

        Map.merge(doc, %{
          status: status,
          issues: issues,
          link_count: length(doc.links),
          image_count: length(doc.images),
          validation_results: doc_validations
        })
      end)

    # Generate summary
    summary = %{
      total_documents: length(documents_with_validation),
      valid_documents: Enum.count(documents_with_validation, &(&1.status == :valid)),
      broken_documents: Enum.count(documents_with_validation, &(&1.status == :broken)),
      orphaned_files: length(scan_result.orphans),
      total_links: validation_result.summary.total_links,
      valid_links: validation_result.summary.valid_count,
      broken_links: validation_result.summary.broken_count,
      unreachable_links: validation_result.summary.unreachable_count,
      timeout_links: validation_result.summary.timeout_count,
      link_success_rate: validation_result.summary.success_rate,
      coverage_percentage: scan_result.summary.coverage_percentage
    }

    %{
      check_id: check_id,
      documents: documents_with_validation,
      orphans: scan_result.orphans,
      cross_references: scan_result.cross_references,
      validation_summary: validation_result.summary,
      summary: summary,
      generated_at: DateTime.truncate(DateTime.utc_now(), :second),
      # Actual timing data tracked for performance monitoring (PLAT-329)
      scan_duration: scan_duration,
      validation_duration: validation_duration
    }
  end

  defp determine_document_status(doc, validations, orphans) do
    cond do
      doc.path in orphans -> :orphan
      Enum.any?(validations, &(&1.status in [:broken, :unreachable, :timeout])) -> :broken
      true -> :valid
    end
  end

  defp extract_validation_issues(validations) do
    validations
    |> Enum.filter(&(&1.status != :valid))
    |> Enum.map(fn validation ->
      "#{String.capitalize(to_string(validation.type))} link '#{validation.link}': #{validation.error_reason}"
    end)
  end

  defp generate_check_id do
    "check_" <> (8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower))
  end

  # Export functions

  defp export_csv(report) do
    headers = ["Path", "Type", "Status", "Issues", "Links", "Images", "Last Modified"]

    rows =
      Enum.map(report.documents, fn doc ->
        [
          doc.path,
          to_string(doc.type),
          to_string(doc.status),
          Enum.join(doc.issues, "; "),
          doc.link_count,
          doc.image_count,
          DateTime.to_iso8601(doc.last_modified)
        ]
      end)

    csv_content = Enum.map_join([headers | rows], "\n", &Enum.join(&1, ","))

    file_path = "/tmp/docs_health_report_#{report.check_id}.csv"
    File.write!(file_path, csv_content)

    {:ok, file_path}
  rescue
    error ->
      {:error, "CSV export failed: #{inspect(error)}"}
  end

  defp export_json(report) do
    json_content = Jason.encode!(report, pretty: true)
    file_path = "/tmp/docs_health_report_#{report.check_id}.json"
    File.write!(file_path, json_content)

    {:ok, file_path}
  rescue
    error ->
      {:error, "JSON export failed: #{inspect(error)}"}
  end

  defp export_html(report) do
    html_content = generate_html_report(report)
    file_path = "/tmp/docs_health_report_#{report.check_id}.html"
    File.write!(file_path, html_content)

    {:ok, file_path}
  rescue
    error ->
      {:error, "HTML export failed: #{inspect(error)}"}
  end

  defp generate_html_report(report) do
    """
    <!DOCTYPE html>
    <html>
    <head>
        <title>Documentation Health Report - #{report.check_id}</title>
        <style>
            body { font-family: Arial, sans-serif; margin: 20px; }
            .summary { background: #f5f5f5; padding: 15px; border-radius: 5px; margin-bottom: 20px; }
            .status-valid { color: green; }
            .status-broken { color: red; }
            .status-orphan { color: orange; }
            table { border-collapse: collapse; width: 100%; }
            th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }
            th { background-color: #f2f2f2; }
        </style>
    </head>
    <body>
        <h1>Documentation Health Report</h1>
        <div class="summary">
            <h2>Summary</h2>
            <p><strong>Generated:</strong> #{DateTime.to_iso8601(report.generated_at)}</p>
            <p><strong>Total Documents:</strong> #{report.summary.total_documents}</p>
            <p><strong>Valid Documents:</strong> #{report.summary.valid_documents}</p>
            <p><strong>Broken Documents:</strong> #{report.summary.broken_documents}</p>
            <p><strong>Orphaned Files:</strong> #{report.summary.orphaned_files}</p>
            <p><strong>Total Links:</strong> #{report.summary.total_links}</p>
            <p><strong>Valid Links:</strong> #{report.summary.valid_links}</p>
            <p><strong>Broken Links:</strong> #{report.summary.broken_links}</p>
            <p><strong>Link Success Rate:</strong> #{report.summary.link_success_rate}%</p>
        </div>

        <h2>Document Details</h2>
        <table>
            <thead>
                <tr>
                    <th>Path</th>
                    <th>Status</th>
                    <th>Issues</th>
                    <th>Links</th>
                    <th>Images</th>
                    <th>Last Modified</th>
                </tr>
            </thead>
            <tbody>
                #{Enum.map_join(report.documents, "\n", fn doc -> "<tr>
                    <td>#{doc.path}</td>
                    <td class=\"status-#{doc.status}\">#{String.capitalize(to_string(doc.status))}</td>
                    <td>#{Enum.join(doc.issues, "<br>")}</td>
                    <td>#{doc.link_count}</td>
                    <td>#{doc.image_count}</td>
                    <td>#{DateTime.to_iso8601(doc.last_modified)}</td>
                  </tr>" end)}
            </tbody>
        </table>
    </body>
    </html>
    """
  end
end
