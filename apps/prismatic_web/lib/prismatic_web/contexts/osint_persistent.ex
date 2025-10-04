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

  # Initialize the OSINT reports adapter with multi-backend support
  @reports_adapter OsintReports.new(
                     # Will be :ecto in production
                     primary_backend: :ets,
                     cache_backend: :ets,
                     search_backend: :meilisearch,
                     emit_telemetry: true
                   )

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
  def list_reports(opts \\ []) do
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
        # Fallback to empty list if storage fails
        []
    end
  end

  @doc """
  Gets a single OSINT report by ID.
  Raises an exception if the report is not found.
  """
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
  def update_report(report_id, attrs, modified_by \\ "system")

  def update_report(report_id, attrs, modified_by) when is_binary(report_id) do
    case get_report(report_id) do
      nil -> {:error, "Report not found"}
      %OsintReport{} = report -> update_report(report, attrs, modified_by)
    end
  end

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
  def delete_report(report_id, deleted_by \\ "system")

  def delete_report(report_id, deleted_by) when is_binary(report_id) do
    case get_report(report_id) do
      nil -> {:error, "Report not found"}
      %OsintReport{} = report -> delete_report(report, deleted_by)
    end
  end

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
  def advanced_search(criteria) do
    case OsintReports.advanced_search(@reports_adapter, criteria) do
      {:ok, reports} -> reports
      {:error, _reason} -> []
    end
  end

  @doc """
  Gets recent reports with optional limit.
  """
  def get_recent_reports(limit \\ 10) do
    [limit: limit]
    |> list_reports()
    |> Enum.sort_by(fn report -> report.created_at end, {:desc, DateTime})
  end

  @doc """
  Gets reports by analyst.
  """
  def get_reports_by_analyst(analyst, opts \\ []) do
    list_reports([analyst: analyst] ++ opts)
  end

  @doc """
  Gets reports by status.
  """
  def get_reports_by_status(status, opts \\ []) do
    list_reports([status: status] ++ opts)
  end

  ## Report Enhancement Operations

  @doc """
  Adds a finding to an existing report.
  """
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
  def export_reports(report_ids, format, opts \\ []) do
    OsintReports.export_reports(@reports_adapter, report_ids, format, opts)
  end

  @doc """
  Exports a single report.
  """
  def export_report(report_id, format, opts \\ []) do
    export_reports([report_id], format, opts)
  end

  ## Analytics and Aggregation

  @doc """
  Gets report statistics.
  """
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
  def get_completion_metrics do
    # TODO: Implement PrismaticStorage.aggregate/3 function
    # case PrismaticStorage.aggregate(@reports_adapter, :all, :average_completion) do
    #   {:ok, avg_completion} -> %{average_completion: avg_completion}
    #   {:error, _reason} -> %{average_completion: 0.0}
    # end
    %{average_completion: 0.0}
  end

  ## Investigation Management

  @doc """
  Starts an investigation for a report.
  """
  def start_investigation(report_id, investigator \\ "system") do
    update_status(report_id, :in_review, investigator)
  end

  @doc """
  Completes an investigation.
  """
  def complete_investigation(report_id, investigator \\ "system") do
    update_status(report_id, :active, investigator)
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
    if length(reports) > 0 do
      total = Enum.sum(Enum.map(reports, fn r -> r.status.completion_percentage end))
      total / length(reports)
    else
      0.0
    end
  end

  defp count_recent_activity(reports) do
    yesterday = DateTime.add(DateTime.utc_now(), -24 * 60 * 60, :second)

    Enum.count(reports, fn report ->
      DateTime.after?(report.status.last_activity, yesterday)
    end)
  end

  ## Investigation Management Functions (for OsintInvestigateLive)

  @doc """
  List investigations with filtering and pagination.
  """
  def list_investigations(opts \\ []) do
    filter = Keyword.get(opts, :filter, %{})
    sort_by = Keyword.get(opts, :sort_by, "created_at_desc")
    page = Keyword.get(opts, :page, 1)
    page_size = Keyword.get(opts, :page_size, 25)

    # Mock investigations data for now
    # In production, this would query the actual storage backend
    mock_investigations = [
      %{
        id: "inv_001",
        target: "suspicious@example.com",
        type: "email",
        status: :active,
        verification_status: :pending,
        created_at: DateTime.add(DateTime.utc_now(), -3600, :second),
        completed_at: nil,
        updated_at: DateTime.utc_now()
      },
      %{
        id: "inv_002",
        target: "malicious-domain.com",
        type: "domain",
        status: :completed,
        verification_status: :verified,
        created_at: DateTime.add(DateTime.utc_now(), -7200, :second),
        completed_at: DateTime.add(DateTime.utc_now(), -1800, :second),
        updated_at: DateTime.utc_now()
      }
    ]

    # Apply filters
    filtered_investigations = apply_investigation_filters(mock_investigations, filter)

    # Apply sorting
    sorted_investigations = apply_investigation_sorting(filtered_investigations, sort_by)

    # Apply pagination
    total_count = length(sorted_investigations)
    offset = (page - 1) * page_size
    paginated_investigations = Enum.slice(sorted_investigations, offset, page_size)

    {:ok, %{
      investigations: paginated_investigations,
      total_count: total_count
    }}
  end

  @doc """
  Get investigation by ID with details.
  """
  def get_investigation(id) do
    # Mock implementation - in production, query storage
    case id do
      "inv_001" ->
        {:ok, %{
          id: "inv_001",
          target: "suspicious@example.com",
          type: "email",
          status: :active,
          verification_status: :pending,
          created_at: DateTime.add(DateTime.utc_now(), -3600, :second),
          completed_at: nil,
          updated_at: DateTime.utc_now(),
          description: "Investigation into suspicious email activity",
          metadata: %{},
          priority: "normal",
          modules: ["email_analysis", "domain_check"],
          version: 1
        }}

      "inv_002" ->
        {:ok, %{
          id: "inv_002",
          target: "malicious-domain.com",
          type: "domain",
          status: :completed,
          verification_status: :verified,
          created_at: DateTime.add(DateTime.utc_now(), -7200, :second),
          completed_at: DateTime.add(DateTime.utc_now(), -1800, :second),
          updated_at: DateTime.utc_now(),
          description: "Domain reputation analysis",
          metadata: %{},
          priority: "high",
          modules: ["domain_analysis", "ssl_check"],
          version: 1
        }}

      _ ->
        {:error, :not_found}
    end
  end

  @doc """
  Get investigation with comprehensive details.
  """
  def get_investigation_with_details(id) do
    case get_investigation(id) do
      {:ok, investigation} ->
        # Add detailed analysis results
        detailed_investigation = Map.put(investigation, :details, %{
          sources_analyzed: 25,
          confidence_score: 0.85,
          risk_level: "medium",
          findings: []
        })
        {:ok, detailed_investigation}

      error -> error
    end
  end

  @doc """
  Get investigation details (analysis results, etc.).
  """
  def get_investigation_details(id) do
    # Mock implementation
    {:ok, %{
      sources_analyzed: 25,
      verification_results: [],
      analysis_timeline: [],
      risk_assessment: %{},
      recommendations: []
    }}
  end

  @doc """
  Get investigation metrics for dashboard.
  """
  def get_investigation_metrics do
    {:ok, %{
      total: 2,
      active: 1,
      completed: 1,
      failed: 0,
      success_rate: 50.0
    }}
  end

  @doc """
  Create new investigation.
  """
  def create_investigation(params) do
    investigation = %{
      id: params.id,
      target: params.target,
      type: params.type,
      description: params.description,
      status: params.status,
      verification_status: params.verification_status,
      created_at: params.created_at,
      updated_at: params.created_at,
      completed_at: nil,
      metadata: params.metadata,
      priority: params.priority,
      modules: params.modules,
      version: params.version
    }

    # In production, this would persist to storage backend
    {:ok, investigation}
  end

  @doc """
  Update investigation.
  """
  def update_investigation(id, params) do
    case get_investigation(id) do
      {:ok, investigation} ->
        updated_investigation =
          investigation
          |> Map.merge(Map.new(params, fn {k, v} -> {String.to_atom(k), v} end))
          |> Map.put(:updated_at, DateTime.utc_now())
          |> Map.update(:version, 1, &(&1 + 1))

        {:ok, updated_investigation}

      error -> error
    end
  end

  @doc """
  Archive investigation (soft delete).
  """
  def archive_investigation(id) do
    case get_investigation(id) do
      {:ok, investigation} ->
        archived =
          investigation
          |> Map.put(:status, :archived)
          |> Map.put(:updated_at, DateTime.utc_now())

        {:ok, archived}

      error -> error
    end
  end

  @doc """
  Soft delete investigation.
  """
  def soft_delete_investigation(id) do
    case get_investigation(id) do
      {:ok, investigation} ->
        deleted =
          investigation
          |> Map.put(:status, :deleted)
          |> Map.put(:deleted_at, DateTime.utc_now())
          |> Map.put(:updated_at, DateTime.utc_now())

        {:ok, deleted}

      error -> error
    end
  end

  @doc """
  List investigations with pagination.
  """
  def list_investigations_paginated(filter_params) do
    # Enhanced pagination with metadata
    case list_investigations(
      filter: filter_params,
      page: filter_params.page,
      page_size: filter_params.page_size,
      sort_by: filter_params.sort_by
    ) do
      {:ok, %{investigations: investigations, total_count: total_count}} ->
        total_pages = div(total_count + filter_params.page_size - 1, filter_params.page_size)

        result = %{
          data: investigations,
          total_count: total_count,
          page: filter_params.page,
          page_size: filter_params.page_size,
          total_pages: total_pages,
          has_next: filter_params.page < total_pages,
          has_prev: filter_params.page > 1
        }

        {:ok, result}

      error -> error
    end
  end

  # Private helper functions for investigations

  defp apply_investigation_filters(investigations, filter) do
    investigations
    |> filter_by_investigation_status(filter[:status])
    |> filter_by_investigation_type(filter[:type])
    |> filter_by_date_range(filter[:date_range])
  end

  defp filter_by_investigation_status(investigations, nil), do: investigations
  defp filter_by_investigation_status(investigations, "all"), do: investigations
  defp filter_by_investigation_status(investigations, status) do
    status_atom = String.to_atom(status)
    Enum.filter(investigations, fn inv -> inv.status == status_atom end)
  end

  defp filter_by_investigation_type(investigations, nil), do: investigations
  defp filter_by_investigation_type(investigations, "all"), do: investigations
  defp filter_by_investigation_type(investigations, type) do
    Enum.filter(investigations, fn inv -> inv.type == type end)
  end

  defp filter_by_date_range(investigations, nil), do: investigations
  defp filter_by_date_range(investigations, "all"), do: investigations
  defp filter_by_date_range(investigations, "today") do
    today = DateTime.utc_now() |> DateTime.beginning_of_day()
    Enum.filter(investigations, fn inv ->
      DateTime.after?(inv.created_at, today)
    end)
  end

  defp apply_investigation_sorting(investigations, "created_at_desc") do
    Enum.sort_by(investigations, & &1.created_at, {:desc, DateTime})
  end
  defp apply_investigation_sorting(investigations, "created_at_asc") do
    Enum.sort_by(investigations, & &1.created_at, {:asc, DateTime})
  end
  defp apply_investigation_sorting(investigations, "status") do
    Enum.sort_by(investigations, & &1.status)
  end
  defp apply_investigation_sorting(investigations, _), do: investigations
end
