defmodule PrismaticWeb.Contexts.OsintPersistent do
  @moduledoc """
  Enhanced OSINT context with persistent storage using Prismatic Storage traits.
  Enterprise-grade multi-domain intelligence consolidation system with full CRUD operations.

  ## Key Features:
  - Persistent OSINT reports with version control
  - Advanced search and filtering capabilities
  - Multi-backend storage (ETS, PostgreSQL, Meilisearch)
  - Export and sharing with redaction support
  - Compliance and retention policies
  - Real-time notifications and telemetry

  ## Storage Architecture:
  - Primary storage: ETS (development), PostgreSQL (production)
  - Cache layer: ETS for frequently accessed reports
  - Search index: Meilisearch for advanced search capabilities
  - Archive storage: Long-term retention for old/archived reports
  """

  alias PrismaticStorageCore.Adapters.OsintReports
  alias PrismaticStorageCore.Canonical.OsintReport
  alias PrismaticWeb.Contexts.Investigations

  require Logger

  # Security: Whitelists for investigation status values (prevents atom exhaustion)
  @valid_investigation_statuses ~w(pending in_progress completed failed archived)a
  @valid_verification_statuses ~w(unverified partial_verified verified triple_verified failed)a

  # Initialize the OSINT reports adapter with multi-backend support
  @reports_adapter OsintReports.new(
                     # Will be :ecto in production
                     primary_backend: :ets,
                     cache_backend: :ets,
                     search_backend: :meilisearch,
                     emit_telemetry: true
                   )

  # Type definitions
  @type report_id :: String.t()
  @type report_attrs :: map()
  @type user_id :: String.t()

  ## Report CRUD Operations

  @doc """
  Returns the list of OSINT reports with optional filtering and pagination.

  ## Options
  - `:limit` - Maximum number of reports to return
  - `:offset` - Number of reports to skip
  - `:status` - Filter by report status
  - `:analyst` - Filter by analyst
  - `:date_range` - Filter by date range
  """
  @spec list_reports(keyword()) :: [OsintReport.t()]
  def list_reports(opts \\ []) do
    # Query the actual storage backend
    query =
      case {Keyword.get(opts, :status), Keyword.get(opts, :analyst)} do
        {nil, nil} -> :all
        {status, nil} -> {:by_status, status}
        {nil, analyst} -> {:by_analyst, analyst}
        {status, analyst} -> {:filter, [status: status, analyst: analyst]}
      end

    case PrismaticStorage.query(@reports_adapter, query) do
      {:ok, reports} ->
        reports
        |> apply_date_filter(Keyword.get(opts, :date_range))
        |> apply_pagination(Keyword.get(opts, :limit), Keyword.get(opts, :offset))

      {:error, _reason} ->
        # If storage fails, return empty list instead of mock data
        []
    end
  end

  @doc """
  Gets a single OSINT report by ID.
  Raises an exception if the report is not found.
  """
  @spec get_report!(report_id()) :: OsintReport.t()
  def get_report!(id) do
    case PrismaticStorage.get(@reports_adapter, id) do
      {:ok, %OsintReport{} = report} -> report
      {:error, :not_found} -> raise "OSINT Report not found: #{id}"
      {:error, reason} -> raise "Failed to retrieve OSINT Report #{id}: #{inspect(reason)}"
    end
  end

  @doc """
  Gets a single OSINT report by ID.
  Returns nil if the report is not found.
  """
  @spec get_report(report_id()) :: OsintReport.t() | nil
  def get_report(id) do
    case PrismaticStorage.get(@reports_adapter, id) do
      {:ok, %OsintReport{} = report} -> report
      {:error, _reason} -> nil
    end
  end

  @doc """
  Creates a new OSINT report with the given attributes.

  ## Required Attributes
  - `:title` - Report title
  - `:analyst` - Analyst creating the report
  - `:investigation_type` - Type of investigation

  ## Optional Attributes
  - `:summary` - Executive summary
  - `:classification` - Security classification
  - `:priority` - Report priority
  - `:target_entities` - List of target entities
  - `:tags` - List of tags
  - `:deadline` - Report deadline
  """
  @spec create_report(report_attrs()) :: {:ok, OsintReport.t()} | {:error, String.t()}
  def create_report(attrs \\ %{}) do
    with {:ok, title} <- validate_required_field(attrs, "title"),
         {:ok, analyst} <- validate_required_field(attrs, "analyst"),
         {:ok, investigation_type} <- validate_required_field(attrs, "investigation_type") do
      # Create canonical OSINT report
      report =
        OsintReport.new(
          title,
          analyst,
          investigation_type,
          summary: Map.get(attrs, "summary", ""),
          classification: parse_classification(Map.get(attrs, "classification")),
          priority: parse_priority(Map.get(attrs, "priority")),
          target_entities: Map.get(attrs, "target_entities", []),
          tags: Map.get(attrs, "tags", []),
          keywords: Map.get(attrs, "keywords", []),
          geographical_scope: Map.get(attrs, "geographical_scope", []),
          deadline: parse_datetime(Map.get(attrs, "deadline")),
          organization: Map.get(attrs, "organization", "")
        )

      case OsintReports.create_report(@reports_adapter, report) do
        {:ok, created_report} ->
          # Emit telemetry for report creation
          :telemetry.execute(
            [:osint, :report, :created],
            %{count: 1},
            %{analyst: analyst, investigation_type: investigation_type}
          )

          {:ok, created_report}

        {:error, reason} ->
          {:error, "Failed to create report: #{inspect(reason)}"}
      end
    else
      {:error, field, message} ->
        {:error, "#{field}: #{message}"}
    end
  end

  @doc """
  Updates an existing OSINT report with new attributes.
  Maintains version control and audit trail.
  """
  @spec update_report(report_id() | OsintReport.t(), report_attrs(), user_id()) ::
          {:ok, OsintReport.t()} | {:error, String.t()}
  def update_report(report_id, attrs, modified_by \\ "system")

  @spec update_report(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_report(report_id, attrs, modified_by) when is_binary(report_id) do
    case get_report(report_id) do
      nil -> {:error, "Report not found"}
      %OsintReport{} = report -> update_report(report, attrs, modified_by)
    end
  end

  @spec update_report(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_report(%OsintReport{} = report, attrs, modified_by) do
    # Build update map from attributes
    updates = build_update_map(attrs)

    case OsintReports.update_report(@reports_adapter, report.id, updates, modified_by) do
      {:ok, updated_report} ->
        # Emit telemetry for report update
        :telemetry.execute(
          [:osint, :report, :updated],
          %{count: 1},
          %{
            report_id: report.id,
            modified_by: modified_by,
            changes: Map.keys(updates)
          }
        )

        {:ok, updated_report}

      {:error, reason} ->
        {:error, "Failed to update report: #{inspect(reason)}"}
    end
  end

  @doc """
  Deletes an OSINT report (performs soft delete by archiving).
  """
  @spec delete_report(report_id() | OsintReport.t(), user_id()) ::
          {:ok, OsintReport.t()} | {:error, String.t()}
  def delete_report(report_id, deleted_by \\ "system")

  @spec delete_report(term(), term()) :: :ok | {:error, term()}
  def delete_report(report_id, deleted_by) when is_binary(report_id) do
    case get_report(report_id) do
      nil -> {:error, "Report not found"}
      %OsintReport{} = report -> delete_report(report, deleted_by)
    end
  end

  @spec delete_report(term(), term()) :: :ok | {:error, term()}
  def delete_report(%OsintReport{} = report, deleted_by) do
    case OsintReports.archive_report(@reports_adapter, report.id, deleted_by) do
      {:ok, archived_report} ->
        # Emit telemetry for report deletion
        :telemetry.execute(
          [:osint, :report, :deleted],
          %{count: 1},
          %{report_id: report.id, deleted_by: deleted_by}
        )

        {:ok, archived_report}

      {:error, reason} ->
        {:error, "Failed to delete report: #{inspect(reason)}"}
    end
  end

  @doc """
  Permanently deletes an OSINT report (hard delete).
  Use with caution - this cannot be undone.
  """
  @spec permanently_delete_report(report_id(), user_id()) ::
          {:ok, :deleted} | {:error, String.t()}
  @spec permanently_delete_report(term(), term()) :: term()
  def permanently_delete_report(report_id, deleted_by \\ "system") do
    case PrismaticStorage.delete(@reports_adapter, report_id) do
      :ok ->
        :telemetry.execute(
          [:osint, :report, :permanently_deleted],
          %{count: 1},
          %{report_id: report_id, deleted_by: deleted_by}
        )

        :ok

      {:error, reason} ->
        {:error, "Failed to permanently delete report: #{inspect(reason)}"}
    end
  end

  ## Search and Query Operations

  @doc """
  Searches OSINT reports using advanced criteria and semantic matching.

  ## Search Options
  - `:text` - Full-text search query
  - `:status` - Filter by report status
  - `:analyst` - Filter by analyst
  - `:classification` - Filter by security classification
  - `:priority` - Filter by priority level
  - `:date_range` - Filter by date range
  - `:tags` - Filter by tags
  - `:investigation_type` - Filter by investigation type
  - `:limit` - Maximum results to return
  - `:offset` - Results offset for pagination
  """
  @spec search_reports(String.t() | nil, map()) :: [OsintReport.t()]
  def search_reports(query_text \\ nil, filters \\ %{}) do
    # Build search criteria
    criteria =
      %{
        text: query_text,
        status: parse_atom(Map.get(filters, "status")),
        analyst: Map.get(filters, "analyst"),
        classification: parse_atom(Map.get(filters, "classification")),
        priority: parse_atom(Map.get(filters, "priority")),
        date_range: parse_date_range(Map.get(filters, "date_range")),
        tags: Map.get(filters, "tags", []),
        investigation_type: Map.get(filters, "investigation_type")
      }
      |> Enum.reject(fn {_k, v} -> is_nil(v) end)
      |> Map.new()

    case PrismaticStorage.query(@reports_adapter, {:search, criteria}) do
      {:ok, reports} ->
        apply_pagination(reports, Map.get(filters, "limit"), Map.get(filters, "offset"))

      {:error, _reason} ->
        # Fallback to basic filtering
        fallback_search(query_text, filters)
    end
  end

  @doc """
  Advanced search with complex criteria and ranking.
  """
  @spec advanced_search(map()) :: {:ok, [OsintReport.t()]}
  def advanced_search(criteria) do
    # advanced_search always returns {:ok, reports}
    {:ok, reports} = OsintReports.advanced_search(@reports_adapter, criteria)
    reports
  end

  @doc """
  Gets recent reports with optional limit.
  """
  @spec get_recent_reports(integer()) :: [OsintReport.t()]
  def get_recent_reports(limit \\ 10) do
    [limit: limit]
    |> list_reports()
    |> Enum.sort_by(fn report -> report.created_at end, {:desc, DateTime})
  end

  @doc """
  Gets reports by analyst.
  """
  @spec get_reports_by_analyst(String.t(), keyword()) :: [OsintReport.t()]
  def get_reports_by_analyst(analyst, opts \\ []) do
    list_reports([analyst: analyst] ++ opts)
  end

  @doc """
  Gets reports by status.
  """
  @spec get_reports_by_status(String.t(), keyword()) :: [OsintReport.t()]
  def get_reports_by_status(status, opts \\ []) do
    list_reports([status: status] ++ opts)
  end

  ## Report Enhancement Operations

  @doc """
  Adds a finding to an existing report.
  """
  @spec add_finding(report_id(), map(), user_id()) ::
          {:ok, OsintReport.t()} | {:error, String.t()}
  @spec add_finding(term(), term(), term()) :: term()
  def add_finding(report_id, finding_attrs, _added_by \\ "system") do
    case get_report(report_id) do
      nil ->
        {:error, "Report not found"}

      %OsintReport{} = report ->
        updated_report =
          OsintReport.add_finding(
            report,
            Map.get(finding_attrs, "category", ""),
            Map.get(finding_attrs, "title", ""),
            Map.get(finding_attrs, "description", ""),
            confidence: Map.get(finding_attrs, "confidence", 0.8),
            severity: parse_atom(Map.get(finding_attrs, "severity", "medium")),
            tags: Map.get(finding_attrs, "tags", []),
            sources: Map.get(finding_attrs, "sources", []),
            evidence: Map.get(finding_attrs, "evidence", []),
            related_entities: Map.get(finding_attrs, "related_entities", [])
          )

        case PrismaticStorage.put(@reports_adapter, report_id, updated_report) do
          :ok -> {:ok, updated_report}
          {:error, reason} -> {:error, reason}
        end
    end
  end

  @doc """
  Updates report status.
  """
  @spec update_status(report_id(), String.t(), user_id()) ::
          {:ok, OsintReport.t()} | {:error, String.t()}
  @spec update_status(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_status(report_id, new_status, modified_by \\ "system") do
    case get_report(report_id) do
      nil ->
        {:error, "Report not found"}

      %OsintReport{} = report ->
        updated_report = OsintReport.update_status(report, new_status, modified_by)

        case PrismaticStorage.put(@reports_adapter, report_id, updated_report) do
          :ok -> {:ok, updated_report}
          {:error, reason} -> {:error, reason}
        end
    end
  end

  @doc """
  Creates a new version of a report.
  """
  @spec create_version(report_id(), String.t(), String.t(), user_id()) ::
          {:ok, OsintReport.t()} | {:error, String.t()}
  @spec create_version(term(), term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def create_version(report_id, new_version, change_summary, changed_by \\ "system") do
    case get_report(report_id) do
      nil ->
        {:error, "Report not found"}

      %OsintReport{} = report ->
        updated_report =
          OsintReport.create_version(report, new_version, change_summary, changed_by)

        case PrismaticStorage.put(@reports_adapter, report_id, updated_report) do
          :ok -> {:ok, updated_report}
          {:error, reason} -> {:error, reason}
        end
    end
  end

  ## Export and Sharing Operations

  @doc """
  Exports reports in various formats with redaction support.
  """
  @spec export_reports([report_id()], atom(), keyword()) :: {:ok, binary()} | {:error, term()}
  def export_reports(report_ids, format, opts \\ []) do
    OsintReports.export_reports(@reports_adapter, report_ids, format, opts)
  end

  @doc """
  Exports a single report.
  """
  @spec export_report(report_id(), atom(), keyword()) :: {:ok, binary()} | {:error, term()}
  def export_report(report_id, format, opts \\ []) do
    export_reports([report_id], format, opts)
  end

  ## Analytics and Aggregation

  @doc """
  Gets report statistics.
  """
  @spec get_report_statistics() :: map()
  def get_report_statistics do
    case PrismaticStorage.query(@reports_adapter, :all) do
      {:ok, reports} ->
        %{
          total_reports: length(reports),
          by_status: count_by_status(reports),
          by_analyst: count_by_analyst(reports),
          by_priority: count_by_priority(reports),
          by_classification: count_by_classification(reports),
          average_completion: calculate_average_completion(reports),
          recent_activity: count_recent_activity(reports)
        }

      {:error, _reason} ->
        %{
          total_reports: 0,
          by_status: %{},
          by_analyst: %{},
          by_priority: %{},
          by_classification: %{},
          average_completion: 0.0,
          recent_activity: 0
        }
    end
  end

  @doc """
  Gets completion metrics for the dashboard.
  """
  @spec get_completion_metrics() :: map()
  def get_completion_metrics do
    if function_exported?(PrismaticStorage, :aggregate, 3) do
      case apply(PrismaticStorage, :aggregate, [@reports_adapter, :all, :average_completion]) do
        {:ok, avg_completion} -> %{average_completion: avg_completion}
        {:error, _reason} -> %{average_completion: 0.0}
      end
    else
      # Fallback implementation when PrismaticStorage.aggregate/3 is not available
      %{average_completion: 0.0}
    end
  end

  ## Investigation Management

  @doc """
  Starts an investigation for a report.
  """
  @spec start_investigation(term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_investigation(report_id, investigator \\ "system") do
    update_status(report_id, :in_review, investigator)
  end

  @doc """
  Completes an investigation.
  """
  @spec complete_investigation(term(), term()) :: term()
  def complete_investigation(report_id, investigator \\ "system") do
    update_status(report_id, :active, investigator)
  end

  @doc """
  Deletes an investigation (soft delete by archiving the report).
  """
  @spec delete_investigation(term()) :: :ok | {:error, term()}
  def delete_investigation(report_id) do
    delete_report(report_id, "system")
  end

  ## Utility Functions

  defp validate_required_field(attrs, field_name) do
    case Map.get(attrs, field_name) do
      nil -> {:error, field_name, "is required"}
      "" -> {:error, field_name, "cannot be empty"}
      value -> {:ok, value}
    end
  end

  defp parse_classification(nil), do: :unclassified
  defp parse_classification("unclassified"), do: :unclassified
  defp parse_classification("restricted"), do: :restricted
  defp parse_classification("confidential"), do: :confidential
  defp parse_classification("secret"), do: :secret
  defp parse_classification(_), do: :unclassified

  defp parse_priority(nil), do: :medium
  defp parse_priority("critical"), do: :critical
  defp parse_priority("high"), do: :high
  defp parse_priority("medium"), do: :medium
  defp parse_priority("low"), do: :low
  defp parse_priority(_), do: :medium

  defp parse_atom(nil), do: nil
  defp parse_atom(value) when is_atom(value), do: value

  defp parse_atom(value) when is_binary(value) do
    String.to_existing_atom(value)
  rescue
    ArgumentError -> nil
  end

  defp parse_datetime(nil), do: nil

  defp parse_datetime(value) when is_binary(value) do
    case DateTime.from_iso8601(value) do
      {:ok, datetime, _} -> datetime
      {:error, _} -> nil
    end
  end

  defp parse_datetime(%DateTime{} = datetime), do: datetime
  defp parse_datetime(_), do: nil

  defp parse_date_range(nil), do: nil

  defp parse_date_range(%{"start" => start_str, "end" => end_str}) do
    with {:ok, start_date} <- Date.from_iso8601(start_str),
         {:ok, end_date} <- Date.from_iso8601(end_str) do
      {start_date, end_date}
    else
      _ -> nil
    end
  end

  defp parse_date_range(_), do: nil

  defp build_update_map(attrs) do
    %{}
    |> maybe_put(:metadata, build_metadata_updates(attrs))
    |> maybe_put(:findings, Map.get(attrs, "findings"))
    |> maybe_put(:executive_summary, Map.get(attrs, "executive_summary"))
    |> maybe_put(:detailed_analysis, Map.get(attrs, "detailed_analysis"))
    |> maybe_put(:recommendations, Map.get(attrs, "recommendations"))
    |> maybe_put(:status, build_status_updates(attrs))
  end

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)

  defp build_metadata_updates(attrs) do
    metadata_updates =
      %{}
      |> maybe_put(:title, Map.get(attrs, "title"))
      |> maybe_put(:summary, Map.get(attrs, "summary"))
      |> maybe_put(:classification, parse_classification(Map.get(attrs, "classification")))
      |> maybe_put(:priority, parse_priority(Map.get(attrs, "priority")))
      |> maybe_put(:tags, Map.get(attrs, "tags"))
      |> maybe_put(:keywords, Map.get(attrs, "keywords"))

    if map_size(metadata_updates) > 0, do: metadata_updates
  end

  defp build_status_updates(attrs) do
    status_updates =
      %{}
      |> maybe_put(:current_status, parse_atom(Map.get(attrs, "status")))
      |> maybe_put(:assigned_analysts, Map.get(attrs, "assigned_analysts"))
      |> maybe_put(:reviewers, Map.get(attrs, "reviewers"))

    if map_size(status_updates) > 0, do: status_updates
  end

  defp apply_date_filter(reports, nil), do: reports

  defp apply_date_filter(reports, {start_date, end_date}) do
    Enum.filter(reports, fn report ->
      report_date = DateTime.to_date(report.created_at)

      Date.compare(report_date, start_date) != :lt and
        Date.compare(report_date, end_date) != :gt
    end)
  end

  defp apply_pagination(reports, nil, nil), do: reports
  defp apply_pagination(reports, limit, nil), do: Enum.take(reports, limit || 50)
  defp apply_pagination(reports, nil, offset), do: Enum.drop(reports, offset || 0)

  defp apply_pagination(reports, limit, offset) do
    reports
    |> Enum.drop(offset || 0)
    |> Enum.take(limit || 50)
  end

  defp fallback_search(query_text, filters) do
    case list_reports() do
      [] ->
        []

      reports ->
        reports
        |> filter_by_text(query_text)
        |> filter_by_status(Map.get(filters, "status"))
        |> filter_by_analyst(Map.get(filters, "analyst"))
    end
  end

  defp filter_by_text(reports, nil), do: reports
  defp filter_by_text(reports, ""), do: reports

  defp filter_by_text(reports, query) do
    search_term = String.downcase(query)

    Enum.filter(reports, fn report ->
      content = String.downcase(report.full_text_content)
      String.contains?(content, search_term)
    end)
  end

  defp filter_by_status(reports, nil), do: reports
  defp filter_by_status(reports, "all"), do: reports

  defp filter_by_status(reports, status_str) do
    status = parse_atom(status_str)
    Enum.filter(reports, fn report -> report.status.current_status == status end)
  end

  defp filter_by_analyst(reports, nil), do: reports
  defp filter_by_analyst(reports, ""), do: reports

  defp filter_by_analyst(reports, analyst) do
    Enum.filter(reports, fn report -> report.metadata.analyst == analyst end)
  end

  # Analytics helper functions

  defp count_by_status(reports) do
    reports
    |> Enum.group_by(fn r -> r.status.current_status end)
    |> Map.new(fn {status, list} -> {status, length(list)} end)
  end

  defp count_by_analyst(reports) do
    reports
    |> Enum.group_by(fn r -> r.metadata.analyst end)
    |> Map.new(fn {analyst, list} -> {analyst, length(list)} end)
  end

  defp count_by_priority(reports) do
    reports
    |> Enum.group_by(fn r -> r.metadata.priority end)
    |> Map.new(fn {priority, list} -> {priority, length(list)} end)
  end

  defp count_by_classification(reports) do
    reports
    |> Enum.group_by(fn r -> r.metadata.classification end)
    |> Map.new(fn {classification, list} -> {classification, length(list)} end)
  end

  defp calculate_average_completion(reports) do
    if reports == [] do
      0.0
    else
      total = Enum.sum(Enum.map(reports, fn r -> r.status.completion_percentage end))
      total / length(reports)
    end
  end

  defp count_recent_activity(reports) do
    yesterday = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-24 * 60 * 60, :second)

    Enum.count(reports, fn report ->
      DateTime.after?(report.status.last_activity, yesterday)
    end)
  end

  ## Investigation Management Functions (for OsintInvestigateLive)

  @doc """
  List investigations with filtering and pagination.
  """
  @spec list_investigations(term()) :: list()
  def list_investigations(opts \\ []) do
    # Delegate to the new Investigations context
    params = %{
      page: Keyword.get(opts, :page, 1),
      page_size: Keyword.get(opts, :page_size, 25),
      sort_by: Keyword.get(opts, :sort_by, "created_at_desc"),
      status: get_in(Keyword.get(opts, :filter, %{}), [:status]),
      type: get_in(Keyword.get(opts, :filter, %{}), [:type]),
      date_range: get_in(Keyword.get(opts, :filter, %{}), [:date_range])
    }

    case Investigations.list_investigations_paginated(params) do
      {:ok, result} ->
        {:ok,
         %{
           investigations: result.data,
           total_count: result.total_count
         }}

      error ->
        error
    end
  rescue
    e in [RuntimeError, ArgumentError] ->
      Logger.warning("[OsintPersistent] Failed to list investigations: #{inspect(e)}")
      {:error, "Database query failed: #{Exception.message(e)}"}
  end

  @doc """
  Get investigation by ID with details.
  """
  @spec get_investigation(term()) :: {:ok, term()} | {:error, term()}
  def get_investigation(id) do
    case Investigations.get_investigation(id) do
      nil -> {:error, :not_found}
      investigation -> {:ok, format_investigation_for_compatibility(investigation)}
    end
  end

  @doc """
  Get investigation with comprehensive details.
  """
  @spec get_investigation_with_details(term()) :: {:ok, term()} | {:error, term()}
  def get_investigation_with_details(id) do
    case Investigations.get_investigation_with_details(id) do
      {:ok, investigation} -> {:ok, format_investigation_for_compatibility(investigation)}
      error -> error
    end
  end

  @doc """
  Get investigation details (analysis results, etc.).
  """
  @spec get_investigation_details(term()) :: {:ok, term()} | {:error, term()}
  def get_investigation_details(_id) do
    # Mock implementation - returns static data until real implementation
    details = %{
      sources_analyzed: 25,
      verification_results: [],
      analysis_timeline: [],
      risk_assessment: %{},
      recommendations: []
    }

    {:ok, details}
  rescue
    e in [RuntimeError, ArgumentError] -> {:error, Exception.message(e)}
  end

  @doc """
  Get investigation metrics for dashboard.
  """
  @spec get_investigation_metrics() :: {:ok, term()} | {:error, term()}
  def get_investigation_metrics do
    Investigations.get_investigation_metrics()
  rescue
    e in [RuntimeError, ArgumentError] ->
      Logger.warning("[OsintPersistent] Failed to get investigation metrics: #{inspect(e)}")

      {:ok,
       %{
         total: 0,
         active: 0,
         completed: 0,
         failed: 0,
         success_rate: 0.0
       }}
  end

  @doc """
  Create new investigation.
  """
  @spec create_investigation(term()) :: {:ok, term()} | {:error, term()}
  def create_investigation(params) do
    investigation_attrs = %{
      "investigation_id" => Map.get(params, :id) || params["id"],
      "target" => Map.get(params, :target) || params["target"],
      "type" => Map.get(params, :type) || params["type"],
      "description" => Map.get(params, :description) || params["description"],
      "status" => to_string(Map.get(params, :status) || params["status"] || "active"),
      "verification_status" =>
        to_string(Map.get(params, :verification_status) || params["verification_status"] || "pending"),
      "metadata" => Map.get(params, :metadata) || params["metadata"] || %{},
      "priority" => Map.get(params, :priority) || params["priority"] || "normal",
      "selected_modules" => Map.get(params, :modules) || params["modules"] || [],
      "version" => Map.get(params, :version) || params["version"] || 1,
      "created_by" => "osint_persistent"
    }

    case Investigations.create_investigation(investigation_attrs) do
      {:ok, investigation} -> {:ok, format_investigation_for_compatibility(investigation)}
      error -> error
    end
  end

  @doc """
  Update investigation.
  """
  @spec update_investigation(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_investigation(id, params) do
    case Investigations.get_investigation(id) do
      nil ->
        {:error, :not_found}

      investigation ->
        case Investigations.update_investigation(investigation, params, "osint_persistent") do
          {:ok, updated_investigation} -> {:ok, format_investigation_for_compatibility(updated_investigation)}
          error -> error
        end
    end
  end

  @doc """
  Archive investigation (soft delete).
  """
  @spec archive_investigation(term()) :: term()
  def archive_investigation(id) do
    case Investigations.get_investigation(id) do
      nil ->
        {:error, :not_found}

      investigation ->
        case Investigations.archive_investigation(investigation, "osint_persistent") do
          {:ok, archived_investigation} -> {:ok, format_investigation_for_compatibility(archived_investigation)}
          error -> error
        end
    end
  end

  @doc """
  Soft delete investigation.
  """
  @spec soft_delete_investigation(term()) :: term()
  def soft_delete_investigation(id) do
    case Investigations.get_investigation(id) do
      nil ->
        {:error, :not_found}

      investigation ->
        case Investigations.soft_delete_investigation(investigation, "osint_persistent") do
          {:ok, deleted_investigation} -> {:ok, format_investigation_for_compatibility(deleted_investigation)}
          error -> error
        end
    end
  end

  @doc """
  List investigations with pagination.
  """
  @spec list_investigations_paginated(term()) :: list()
  def list_investigations_paginated(filter_params) do
    Investigations.list_investigations_paginated(filter_params)
  end

  # Helper function to format investigations for backward compatibility
  defp format_investigation_for_compatibility(investigation) do
    # Security: Validate status values against whitelists
    status =
      Support.AtomValidator.validate_atom(
        investigation.status,
        @valid_investigation_statuses,
        :pending
      )

    verification_status =
      Support.AtomValidator.validate_atom(
        investigation.verification_status,
        @valid_verification_statuses,
        :unverified
      )

    %{
      id: investigation.id,
      investigation_id: investigation.investigation_id,
      target: investigation.target,
      type: investigation.type,
      description: investigation.description,
      status: status,
      verification_status: verification_status,
      created_at: investigation.inserted_at,
      updated_at: investigation.updated_at,
      completed_at: investigation.completed_at,
      metadata: investigation.metadata || %{},
      priority: investigation.priority,
      modules: investigation.selected_modules || [],
      version: investigation.version,
      progress: investigation.progress,
      confidence_score: investigation.confidence_score,
      quality_score: investigation.quality_score,
      results: investigation.results,
      findings: investigation.findings,
      summary: investigation.summary
    }
  end
end
