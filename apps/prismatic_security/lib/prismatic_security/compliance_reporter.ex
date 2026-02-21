defmodule PrismaticSecurity.ComplianceReporter do
  @moduledoc """
  Compliance reporting and audit trail system for security monitoring.

  Tracks security scan results, policy compliance, and generates reports
  for audit purposes and regulatory compliance requirements.
  """

  use GenServer
  require Logger

  @type scan_record :: %{
          scan_id: String.t(),
          repository: String.t(),
          timestamp: DateTime.t(),
          status: :pass | :warning | :blocked,
          findings: list(),
          metadata: map()
        }

  @type compliance_report :: %{
          report_id: String.t(),
          generated_at: DateTime.t(),
          period_start: DateTime.t(),
          period_end: DateTime.t(),
          repositories: list(),
          summary: map(),
          details: map()
        }

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def record_scan_result(repository, scan_result) do
    GenServer.cast(__MODULE__, {:record_scan, repository, scan_result})
  end

  def generate_report(period_start, period_end, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_report, period_start, period_end, opts}, 30_000)
  end

  def get_scan_history(repository, opts \\ []) do
    GenServer.call(__MODULE__, {:get_scan_history, repository, opts})
  end

  def get_compliance_status(repository \\ :all) do
    GenServer.call(__MODULE__, {:get_compliance_status, repository})
  end

  def export_audit_trail(format \\ :json) do
    GenServer.call(__MODULE__, {:export_audit_trail, format}, 60_000)
  end

  # Server Implementation

  @impl GenServer
  def init(_opts) do
    Logger.info("Starting Prismatic Security Compliance Reporter")

    # Initialize ETS tables for data storage
    scan_records_table = :ets.new(:scan_records, [:ordered_set, :protected, :named_table])
    reports_table = :ets.new(:compliance_reports, [:ordered_set, :protected, :named_table])

    state = %{
      scan_records: scan_records_table,
      reports: reports_table,
      stats: %{
        total_scans: 0,
        failed_scans: 0,
        repositories_monitored: MapSet.new(),
        last_report_generated: nil
      }
    }

    # Schedule periodic report generation
    schedule_periodic_reports()

    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:record_scan, repository, scan_result}, state) do
    # Create scan record
    scan_record = %{
      scan_id: scan_result.scan_id,
      repository: repository,
      timestamp: DateTime.utc_now(),
      status: scan_result.status,
      findings: scan_result.findings,
      metadata: %{
        duration_ms: Map.get(scan_result, :duration_ms),
        files_scanned: scan_result.summary.files_scanned,
        critical_count: scan_result.summary.critical_count,
        high_count: scan_result.summary.high_count,
        medium_count: scan_result.summary.medium_count,
        low_count: scan_result.summary.low_count
      }
    }

    # Store in ETS table
    :ets.insert(state.scan_records, {generate_record_key(repository, scan_result.scan_id), scan_record})

    # Update statistics
    new_stats = %{state.stats |
      total_scans: state.stats.total_scans + 1,
      failed_scans: state.stats.failed_scans + (if scan_result.status == :blocked, do: 1, else: 0),
      repositories_monitored: MapSet.put(state.stats.repositories_monitored, repository)
    }

    new_state = %{state | stats: new_stats}

    Logger.debug("Recorded scan result for repository: #{repository} (#{scan_result.status})")

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_call({:generate_report, period_start, period_end, opts}, _from, state) do
    Logger.info("Generating compliance report for period: #{period_start} to #{period_end}")

    try do
      report = build_compliance_report(period_start, period_end, opts, state)

      # Store the generated report
      :ets.insert(state.reports, {report.report_id, report})

      # Update stats
      new_stats = %{state.stats | last_report_generated: DateTime.utc_now()}
      new_state = %{state | stats: new_stats}

      {:reply, {:ok, report}, new_state}
    catch
      error ->
        Logger.error("Failed to generate compliance report: #{inspect(error)}")
        {:reply, {:error, "Report generation failed"}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_scan_history, repository, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    # Query scan records for the repository
    pattern = {:"$1", %{repository: repository, timestamp: :"$2", status: :"$3"}}

    records = :ets.select(state.scan_records, [{pattern, [], [:"$_"]}])
              |> Enum.map(fn {_key, record} -> record end)
              |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
              |> Enum.drop(offset)
              |> Enum.take(limit)

    {:reply, records, state}
  end

  @impl GenServer
  def handle_call({:get_compliance_status, repository}, _from, state) do
    status = case repository do
      :all ->
        get_overall_compliance_status(state)

      repo_name ->
        get_repository_compliance_status(repo_name, state)
    end

    {:reply, status, state}
  end

  @impl GenServer
  def handle_call({:export_audit_trail, format}, _from, state) do
    Logger.info("Exporting audit trail in format: #{format}")

    try do
      # Get all scan records
      all_records = :ets.tab2list(state.scan_records)
                   |> Enum.map(fn {_key, record} -> record end)
                   |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})

      # Format the export
      export_data = case format do
        :json ->
          Jason.encode!(all_records, pretty: true)

        :csv ->
          convert_to_csv(all_records)

        :xml ->
          convert_to_xml(all_records)

        _ ->
          Jason.encode!(all_records)
      end

      {:reply, {:ok, export_data}, state}
    catch
      error ->
        Logger.error("Failed to export audit trail: #{inspect(error)}")
        {:reply, {:error, "Export failed"}, state}
    end
  end

  @impl GenServer
  def handle_info(:generate_periodic_report, state) do
    Logger.info("Generating periodic compliance report")

    # Generate weekly report for the last 7 days
    period_end = DateTime.utc_now()
    period_start = DateTime.add(period_end, -7 * 24 * 60 * 60, :second)

    report = build_compliance_report(period_start, period_end, [type: :periodic], state)
    :ets.insert(state.reports, {report.report_id, report})
    Logger.info("Generated periodic report: #{report.report_id}")

    # Schedule next periodic report
    schedule_periodic_reports()

    {:noreply, state}
  end

  # Private Helper Functions

  defp generate_record_key(repository, scan_id) do
    "#{repository}_#{scan_id}_#{DateTime.utc_now() |> DateTime.to_unix()}"
  end

  defp build_compliance_report(period_start, period_end, opts, state) do
    report_id = generate_report_id()
    report_type = Keyword.get(opts, :type, :manual)

    # Get all scan records in the period
    records = get_records_in_period(period_start, period_end, state)

    # Group records by repository
    records_by_repo = Enum.group_by(records, & &1.repository)

    # Calculate summary statistics
    summary = %{
      total_scans: length(records),
      repositories_scanned: map_size(records_by_repo),
      passed_scans: count_records_by_status(records, :pass),
      warning_scans: count_records_by_status(records, :warning),
      blocked_scans: count_records_by_status(records, :blocked),
      compliance_rate: calculate_compliance_rate(records),
      average_scan_duration: calculate_average_duration(records),
      most_active_repository: find_most_active_repository(records_by_repo),
      trend_analysis: calculate_trend_analysis(records, period_start, period_end)
    }

    # Generate repository details
    repository_details = Enum.map(records_by_repo, fn {repo, repo_records} ->
      %{
        repository: repo,
        scan_count: length(repo_records),
        last_scan: get_latest_scan(repo_records),
        compliance_status: determine_repo_compliance_status(repo_records),
        critical_findings: count_critical_findings(repo_records),
        high_findings: count_high_findings(repo_records),
        risk_score: calculate_risk_score(repo_records),
        improvement_suggestions: generate_improvement_suggestions(repo_records)
      }
    end)

    # Build the full report
    %{
      report_id: report_id,
      generated_at: DateTime.utc_now(),
      period_start: period_start,
      period_end: period_end,
      report_type: report_type,
      repositories: Enum.map(records_by_repo, fn {repo, _} -> repo end),
      summary: summary,
      details: %{
        repository_analysis: repository_details,
        finding_categories: analyze_finding_categories(records),
        security_trends: analyze_security_trends(records),
        recommendations: generate_report_recommendations(summary, repository_details)
      }
    }
  end

  defp generate_report_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    "compliance_#{timestamp}_#{:rand.uniform(999)}"
  end

  defp get_records_in_period(period_start, period_end, state) do
    :ets.tab2list(state.scan_records)
    |> Enum.map(fn {_key, record} -> record end)
    |> Enum.filter(fn record ->
      DateTime.compare(record.timestamp, period_start) != :lt and
      DateTime.compare(record.timestamp, period_end) != :gt
    end)
  end

  defp count_records_by_status(records, status) do
    Enum.count(records, &(&1.status == status))
  end

  defp calculate_compliance_rate(records) when length(records) == 0, do: 0.0
  defp calculate_compliance_rate(records) do
    passed = count_records_by_status(records, :pass)
    (passed / length(records)) * 100.0
  end

  defp calculate_average_duration(records) when length(records) == 0, do: 0.0
  defp calculate_average_duration(records) do
    durations = Enum.map(records, &get_in(&1, [:metadata, :duration_ms]))
               |> Enum.filter(&is_number/1)

    case durations do
      [] -> 0.0
      _ -> Enum.sum(durations) / length(durations)
    end
  end

  defp find_most_active_repository(records_by_repo) when map_size(records_by_repo) == 0, do: nil
  defp find_most_active_repository(records_by_repo) do
    {repo, records} = Enum.max_by(records_by_repo, fn {_repo, records} -> length(records) end)
    %{repository: repo, scan_count: length(records)}
  end

  defp calculate_trend_analysis(records, period_start, period_end) do
    # Simple trend analysis - compare first half vs second half of period
    period_midpoint = DateTime.add(period_start, DateTime.diff(period_end, period_start) |> div(2), :second)

    first_half = Enum.filter(records, &(DateTime.compare(&1.timestamp, period_midpoint) == :lt))
    second_half = Enum.filter(records, &(DateTime.compare(&1.timestamp, period_midpoint) != :lt))

    first_half_compliance = calculate_compliance_rate(first_half)
    second_half_compliance = calculate_compliance_rate(second_half)

    trend = cond do
      second_half_compliance > first_half_compliance + 5 -> :improving
      second_half_compliance < first_half_compliance - 5 -> :declining
      true -> :stable
    end

    %{
      trend: trend,
      first_half_compliance: first_half_compliance,
      second_half_compliance: second_half_compliance,
      change_percentage: second_half_compliance - first_half_compliance
    }
  end

  defp get_latest_scan(repo_records) do
    Enum.max_by(repo_records, & &1.timestamp, DateTime).timestamp
  end

  defp determine_repo_compliance_status(repo_records) do
    latest_record = Enum.max_by(repo_records, & &1.timestamp, DateTime)

    case latest_record.status do
      :pass -> :compliant
      :warning -> :partial
      :blocked -> :non_compliant
    end
  end

  defp count_critical_findings(repo_records) do
    repo_records
    |> Enum.map(&(get_in(&1, [:metadata, :critical_count]) || 0))
    |> Enum.sum()
  end

  defp count_high_findings(repo_records) do
    repo_records
    |> Enum.map(&(get_in(&1, [:metadata, :high_count]) || 0))
    |> Enum.sum()
  end

  defp calculate_risk_score(repo_records) do
    latest_record = Enum.max_by(repo_records, & &1.timestamp, DateTime)

    critical = get_in(latest_record, [:metadata, :critical_count]) || 0
    high = get_in(latest_record, [:metadata, :high_count]) || 0
    medium = get_in(latest_record, [:metadata, :medium_count]) || 0

    # Simple risk scoring: Critical=10, High=5, Medium=1
    risk_score = critical * 10 + high * 5 + medium * 1

    case risk_score do
      0 -> :low
      score when score <= 10 -> :medium
      score when score <= 50 -> :high
      _ -> :critical
    end
  end

  defp generate_improvement_suggestions(repo_records) do
    latest_record = Enum.max_by(repo_records, & &1.timestamp, DateTime)
    findings = latest_record.findings || []

    # Analyze finding patterns and generate suggestions
    suggestions = []

    # Check for credential-related findings
    credential_findings = Enum.filter(findings, &(&1.category == :credentials))
    suggestions = if length(credential_findings) > 0 do
      ["Implement secrets management solution", "Use environment variables for credentials" | suggestions]
    else
      suggestions
    end

    # Check for infrastructure findings
    infra_findings = Enum.filter(findings, &(&1.category == :infrastructure))
    suggestions = if length(infra_findings) > 0 do
      ["Anonymize infrastructure references", "Use configuration templates" | suggestions]
    else
      suggestions
    end

    Enum.take(suggestions, 5)  # Limit to top 5 suggestions
  end

  defp analyze_finding_categories(records) do
    all_findings = Enum.flat_map(records, & &1.findings || [])

    categories = Enum.group_by(all_findings, & &1.category)

    Enum.map(categories, fn {category, findings} ->
      %{
        category: category,
        count: length(findings),
        severities: Enum.frequencies_by(findings, & &1.severity),
        common_patterns: find_common_patterns(findings)
      }
    end)
  end

  defp analyze_security_trends(records) do
    # Group records by day and analyze trends
    records_by_day = Enum.group_by(records, fn record ->
      record.timestamp |> DateTime.to_date()
    end)

    daily_stats = Enum.map(records_by_day, fn {date, day_records} ->
      %{
        date: date,
        scan_count: length(day_records),
        compliance_rate: calculate_compliance_rate(day_records),
        critical_findings: day_records |> Enum.map(&(get_in(&1, [:metadata, :critical_count]) || 0)) |> Enum.sum()
      }
    end) |> Enum.sort_by(& &1.date, Date)

    %{
      daily_statistics: daily_stats,
      overall_trend: determine_overall_trend(daily_stats)
    }
  end

  defp find_common_patterns(findings) do
    # Find the most common file patterns where issues occur
    file_patterns = Enum.map(findings, fn finding ->
      Path.extname(finding.file_path)
    end)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_ext, count} -> count end, :desc)
    |> Enum.take(5)

    %{file_extensions: file_patterns}
  end

  defp determine_overall_trend(daily_stats) when length(daily_stats) < 2, do: :insufficient_data
  defp determine_overall_trend(daily_stats) do
    first_third = Enum.take(daily_stats, div(length(daily_stats), 3))
    last_third = Enum.take(daily_stats, -div(length(daily_stats), 3))

    first_avg_compliance = first_third |> Enum.map(& &1.compliance_rate) |> Enum.sum() |> then(&(&1 / length(first_third)))
    last_avg_compliance = last_third |> Enum.map(& &1.compliance_rate) |> Enum.sum() |> then(&(&1 / length(last_third)))

    cond do
      last_avg_compliance > first_avg_compliance + 10 -> :improving
      last_avg_compliance < first_avg_compliance - 10 -> :declining
      true -> :stable
    end
  end

  defp generate_report_recommendations(summary, repository_details) do
    recommendations = []

    # Low compliance rate recommendation
    recommendations = if summary.compliance_rate < 80.0 do
      ["Improve overall compliance rate by addressing high-priority findings" | recommendations]
    else
      recommendations
    end

    # High-risk repositories
    high_risk_repos = Enum.filter(repository_details, &(&1.risk_score in [:high, :critical]))
    recommendations = if length(high_risk_repos) > 0 do
      repo_names = Enum.map(high_risk_repos, & &1.repository) |> Enum.join(", ")
      ["Focus security efforts on high-risk repositories: #{repo_names}" | recommendations]
    else
      recommendations
    end

    # Frequent scanning recommendation
    infrequent_repos = Enum.filter(repository_details, &(&1.scan_count < 5))
    recommendations = if length(infrequent_repos) > 0 do
      ["Increase scanning frequency for repositories with low scan counts" | recommendations]
    else
      recommendations
    end

    Enum.take(recommendations, 10)
  end

  defp get_overall_compliance_status(state) do
    # Get recent records (last 7 days)
    cutoff_date = DateTime.add(DateTime.utc_now(), -7 * 24 * 60 * 60, :second)

    recent_records = :ets.tab2list(state.scan_records)
                    |> Enum.map(fn {_key, record} -> record end)
                    |> Enum.filter(&(DateTime.compare(&1.timestamp, cutoff_date) != :lt))

    %{
      total_repositories: MapSet.size(state.stats.repositories_monitored),
      recent_scans: length(recent_records),
      compliance_rate: calculate_compliance_rate(recent_records),
      critical_issues: count_records_by_status(recent_records, :blocked),
      last_report: state.stats.last_report_generated
    }
  end

  defp get_repository_compliance_status(repo_name, state) do
    # Get recent records for the specific repository
    cutoff_date = DateTime.add(DateTime.utc_now(), -30 * 24 * 60 * 60, :second)

    repo_records = :ets.tab2list(state.scan_records)
                  |> Enum.map(fn {_key, record} -> record end)
                  |> Enum.filter(&(&1.repository == repo_name and DateTime.compare(&1.timestamp, cutoff_date) != :lt))

    case repo_records do
      [] ->
        %{status: :no_data, message: "No recent scan data available"}

      records ->
        latest_record = Enum.max_by(records, & &1.timestamp, DateTime)

        %{
          status: determine_repo_compliance_status([latest_record]),
          last_scan: latest_record.timestamp,
          recent_scans: length(records),
          compliance_rate: calculate_compliance_rate(records),
          risk_score: calculate_risk_score([latest_record]),
          findings_summary: %{
            critical: get_in(latest_record, [:metadata, :critical_count]) || 0,
            high: get_in(latest_record, [:metadata, :high_count]) || 0,
            medium: get_in(latest_record, [:metadata, :medium_count]) || 0,
            low: get_in(latest_record, [:metadata, :low_count]) || 0
          }
        }
    end
  end

  defp convert_to_csv(records) do
    headers = "Scan ID,Repository,Timestamp,Status,Critical Count,High Count,Medium Count,Low Count\n"

    rows = Enum.map(records, fn record ->
      [
        record.scan_id,
        record.repository,
        DateTime.to_iso8601(record.timestamp),
        record.status,
        get_in(record, [:metadata, :critical_count]) || 0,
        get_in(record, [:metadata, :high_count]) || 0,
        get_in(record, [:metadata, :medium_count]) || 0,
        get_in(record, [:metadata, :low_count]) || 0
      ] |> Enum.join(",")
    end) |> Enum.join("\n")

    headers <> rows
  end

  defp convert_to_xml(records) do
    # Simple XML conversion - in production, use a proper XML library
    xml_records = Enum.map(records, fn record ->
      """
      <scan_record>
        <scan_id>#{record.scan_id}</scan_id>
        <repository>#{record.repository}</repository>
        <timestamp>#{DateTime.to_iso8601(record.timestamp)}</timestamp>
        <status>#{record.status}</status>
        <findings>
          <critical>#{get_in(record, [:metadata, :critical_count]) || 0}</critical>
          <high>#{get_in(record, [:metadata, :high_count]) || 0}</high>
          <medium>#{get_in(record, [:metadata, :medium_count]) || 0}</medium>
          <low>#{get_in(record, [:metadata, :low_count]) || 0}</low>
        </findings>
      </scan_record>
      """
    end) |> Enum.join("\n")

    "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<audit_trail>\n#{xml_records}</audit_trail>"
  end

  defp schedule_periodic_reports do
    # Generate reports every 7 days
    Process.send_after(self(), :generate_periodic_report, 7 * 24 * 60 * 60 * 1000)
  end
end