defmodule Mix.Tasks.Investigation.Status do
  @shortdoc "Show detailed status and progress of investigation cases"

  @moduledoc """
  Displays comprehensive status information for investigation cases.

  ## Usage

      mix investigation.status [case_slug_or_id] [options]

  ## Examples

      mix investigation.status asikm-com                 # Status for specific case
      mix investigation.status                           # Status for all active cases
      mix investigation.status --all                     # Status for all cases
      mix investigation.status asikm-com --verbose       # Detailed case information
      mix investigation.status --monitoring              # Monitoring system health
      mix investigation.status --health-report           # System health report
      mix investigation.status --performance             # Performance metrics
      mix investigation.status asikm-com --timeline      # Case timeline
      mix investigation.status asikm-com --evidence      # Evidence summary
      mix investigation.status --format json             # JSON output

  ## Options

      --all                   Show status for all cases (not just active)
      --verbose              Show detailed information
      --monitoring           Show monitoring system status
      --health-report        Generate system health report
      --performance          Show performance metrics
      --timeline             Show investigation timeline
      --evidence             Show evidence summary
      --technical            Show technical analysis status
      --format FORMAT        Output format (table, json)
      --watch                Continuous monitoring (update every 30s)
      --interval SECONDS     Watch interval in seconds (default: 30)

  ## Status Information

  For each investigation case, displays:
  - Case metadata and current phase
  - Progress indicators and completion percentage
  - Evidence collection status
  - Technical analysis progress
  - Quality metrics and confidence levels
  - Recent activity and timeline
  - Monitoring and alert status
  - Resource utilization
  """

  use Mix.Task
  require Logger
  import Ecto.Query

  alias Prismatic.Investigations
  alias Prismatic.Repo

  @switches [
    all: :boolean,
    verbose: :boolean,
    monitoring: :boolean,
    health_report: :boolean,
    performance: :boolean,
    timeline: :boolean,
    evidence: :boolean,
    technical: :boolean,
    format: :string,
    watch: :boolean,
    interval: :integer
  ]

  @valid_formats ["table", "json"]

  @impl Mix.Task
  def run(args) do
    # Start the application to access the database
    Mix.Task.run("app.start")

    {opts, argv, _errors} = OptionParser.parse(args, switches: @switches)

    case validate_options(opts) do
      :ok ->
        case_identifier = List.first(argv)

        if opts[:watch] do
          watch_status(case_identifier, opts)
        else
          show_status(case_identifier, opts)
        end

      {:error, message} ->
        Mix.shell().error("❌ #{message}")
        show_usage()
        System.halt(1)
    end
  end

  defp validate_options(opts) do
    format = opts[:format] || "table"

    if format in @valid_formats do
      :ok
    else
      {:error, "Invalid format '#{format}'. Valid formats: #{Enum.join(@valid_formats, ", ")}"}
    end
  end

  defp watch_status(case_identifier, opts) do
    interval = (opts[:interval] || 30) * 1000

    Mix.shell().info("🔄 Starting continuous monitoring (update every #{div(interval, 1000)}s)")
    Mix.shell().info("Press Ctrl+C to stop\n")

    Stream.cycle([nil])
    |> Enum.reduce_while(0, fn _, iteration ->
      if iteration > 0 do
        # Clear screen
        IO.write("\e[2J\e[H")
      end

      Mix.shell().info("📊 Investigation Status Monitor - Update #{iteration + 1} (#{format_timestamp()})")
      Mix.shell().info(String.duplicate("═", 80))

      show_status(case_identifier, opts)

      Mix.shell().info("\n🔄 Next update in #{div(interval, 1000)} seconds...")

      Process.sleep(interval)
      {:cont, iteration + 1}
    end)
  end

  defp show_status(case_identifier, opts) do
    cond do
      opts[:health_report] ->
        show_health_report()

      opts[:monitoring] ->
        show_monitoring_status()

      opts[:performance] ->
        show_performance_metrics()

      case_identifier ->
        show_case_status(case_identifier, opts)

      true ->
        show_all_cases_status(opts)
    end
  end

  defp show_case_status(case_identifier, opts) do
    case find_case(case_identifier) do
      nil ->
        Mix.shell().error("❌ Investigation case '#{case_identifier}' not found")
        suggest_similar_cases(case_identifier)

      case_data ->
        display_case_status(case_data, opts)
    end
  end

  defp find_case(identifier) do
    # Try to find in database first
    if Code.ensure_loaded?(Prismatic.Investigations) do
      case find_case_in_db(identifier) do
        nil -> find_case_in_files(identifier)
        case_data -> case_data
      end
    else
      find_case_in_files(identifier)
    end
  end

  defp find_case_in_db(identifier) do
    try do
      # Try by ID first
      case Repo.get(Prismatic.Investigations.Case, identifier) do
        nil ->
          # Try by identifier field
          query = from(c in Prismatic.Investigations.Case, where: c.identifier == ^identifier)
          case Repo.one(query) do
            nil -> nil
            case_record -> convert_db_case_to_status(case_record)
          end

        case_record ->
          convert_db_case_to_status(case_record)
      end
    rescue
      _ -> nil
    end
  end

  defp convert_db_case_to_status(db_case) do
    # Load related data
    runs = Investigations.list_runs_for_case(db_case.id)
    latest_run = List.first(runs)

    %{
      id: db_case.id,
      case_id: db_case.metadata["case_id"] || "DB-#{db_case.id}",
      slug: extract_slug_from_identifier(db_case.identifier),
      identifier: db_case.identifier,
      title: db_case.metadata["title"] || "Investigation: #{db_case.identifier}",
      type: db_case.metadata["type"] || to_string(db_case.identifier_type),
      priority: db_case.priority,
      status: db_case.status,
      classification: db_case.metadata["classification"] || "internal",
      analyst: db_case.assigned_to || db_case.metadata["analyst"] || "Unknown",
      tags: db_case.tags || [],
      created_at: db_case.inserted_at,
      updated_at: db_case.updated_at,
      metadata: db_case.metadata || %{},
      runs: runs,
      latest_run: latest_run,
      progress: calculate_progress(latest_run),
      source: :database
    }
  end

  defp calculate_progress(nil), do: %{phase: "initialization", completion: 0, details: "No active run"}
  defp calculate_progress(run) do
    %{
      phase: run.status,
      completion: run.progress["completion_pct"] || 0,
      details: run.progress["current_phase"] || run.status
    }
  end

  defp extract_slug_from_identifier(identifier) do
    identifier
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/, "-")
    |> String.trim("-")
  end

  defp find_case_in_files(identifier) do
    case_dir = ".claude/investigation-cases"

    if File.exists?(case_dir) do
      # Try direct directory match
      case_path = Path.join(case_dir, identifier)

      if File.exists?(case_path) do
        load_case_from_directory(case_path)
      else
        # Search for similar cases
        case_dir
        |> File.ls!()
        |> Enum.filter(&File.dir?(Path.join(case_dir, &1)))
        |> Enum.find_value(fn dir_name ->
          if String.contains?(dir_name, identifier) or String.contains?(identifier, dir_name) do
            load_case_from_directory(Path.join(case_dir, dir_name))
          else
            nil
          end
        end)
      end
    else
      nil
    end
  end

  defp load_case_from_directory(case_path) do
    readme_file = Path.join(case_path, "README.md")
    case_data_file = Path.join(case_path, "case-data.json")
    timeline_file = Path.join(case_path, "timeline.md")
    evidence_file = Path.join(case_path, "evidence-chain.md")
    technical_file = Path.join(case_path, "technical-analysis.md")

    case_data = cond do
      File.exists?(case_data_file) ->
        load_case_from_json(case_data_file, case_path)

      File.exists?(readme_file) ->
        load_case_from_readme(readme_file, case_path)

      true ->
        nil
    end

    if case_data do
      # Enhance with additional file data
      case_data
      |> Map.put(:timeline_data, load_timeline_data(timeline_file))
      |> Map.put(:evidence_data, load_evidence_data(evidence_file))
      |> Map.put(:technical_data, load_technical_data(technical_file))
      |> Map.put(:files_status, analyze_files_status(case_path))
    else
      nil
    end
  end

  defp load_case_from_json(json_file, case_path) do
    try do
      json_data = json_file |> File.read!() |> Jason.decode!()
      slug = Path.basename(case_path)

      %{
        id: json_data["identifier"],
        case_id: json_data["metadata"]["case_id"] || "FILE-#{slug}",
        slug: slug,
        identifier: json_data["identifier"],
        title: json_data["metadata"]["title"] || "Investigation: #{slug}",
        type: json_data["metadata"]["type"] || "unknown",
        priority: String.to_atom(json_data["priority"] || "medium"),
        status: String.to_atom(json_data["status"] || "pending"),
        classification: json_data["metadata"]["classification"] || "internal",
        analyst: json_data["metadata"]["analyst"] || "Unknown",
        tags: json_data["tags"] || [],
        created_at: parse_datetime(json_data["metadata"]["created_at"]),
        updated_at: parse_datetime(json_data["metadata"]["created_at"]),
        metadata: json_data["metadata"] || %{},
        case_path: case_path,
        source: :file_json
      }
    rescue
      _ -> nil
    end
  end

  defp load_case_from_readme(readme_file, case_path) do
    try do
      content = File.read!(readme_file)
      slug = Path.basename(case_path)

      # Extract frontmatter
      frontmatter = extract_frontmatter(content)

      %{
        id: slug,
        case_id: frontmatter["case_id"] || "FILE-#{slug}",
        slug: slug,
        identifier: slug,
        title: frontmatter["title"] || "Investigation: #{slug}",
        type: frontmatter["investigation_type"] || "unknown",
        priority: String.to_atom(frontmatter["priority"] || "medium"),
        status: String.to_atom(frontmatter["status"] || "pending"),
        classification: String.downcase(frontmatter["classification"] || "internal"),
        analyst: frontmatter["lead_analyst"] || "Unknown",
        tags: parse_frontmatter_tags(frontmatter["tags"]),
        created_at: parse_frontmatter_date(frontmatter["created"]),
        updated_at: parse_frontmatter_date(frontmatter["last_updated"]),
        confidence_level: frontmatter["confidence_level"] || "0%",
        metadata: frontmatter,
        case_path: case_path,
        source: :file_readme
      }
    rescue
      _ -> nil
    end
  end

  defp extract_frontmatter(content) do
    case Regex.run(~r/^---\s*\n(.*?)\n---/s, content) do
      [_, yaml_content] ->
        parse_simple_yaml(yaml_content)

      _ ->
        %{}
    end
  end

  defp parse_simple_yaml(yaml_content) do
    yaml_content
    |> String.split("\n")
    |> Enum.reduce(%{}, fn line, acc ->
      case String.split(line, ":", parts: 2) do
        [key, value] ->
          clean_key = String.trim(key)
          clean_value = String.trim(value) |> String.trim("\"")
          Map.put(acc, clean_key, clean_value)

        _ ->
          acc
      end
    end)
  end

  defp parse_frontmatter_tags(nil), do: []
  defp parse_frontmatter_tags(tags_string) when is_binary(tags_string) do
    # Handle both ["tag1", "tag2"] and "tag1,tag2" formats
    cond do
      String.starts_with?(tags_string, "[") ->
        Regex.scan(~r/"([^"]*)"/, tags_string)
        |> Enum.map(&List.last/1)

      String.contains?(tags_string, ",") ->
        String.split(tags_string, ",") |> Enum.map(&String.trim/1)

      true ->
        [String.trim(tags_string)]
    end
  end
  defp parse_frontmatter_tags(_), do: []

  defp parse_frontmatter_date(nil), do: DateTime.utc_now()
  defp parse_frontmatter_date(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> DateTime.new!(date, ~T[00:00:00])
      {:error, _} -> DateTime.utc_now()
    end
  end

  defp parse_datetime(nil), do: DateTime.utc_now()
  defp parse_datetime(datetime_string) when is_binary(datetime_string) do
    case DateTime.from_iso8601(datetime_string) do
      {:ok, datetime, _} -> datetime
      {:error, _} -> DateTime.utc_now()
    end
  end
  defp parse_datetime(%DateTime{} = datetime), do: datetime
  defp parse_datetime(_), do: DateTime.utc_now()

  defp load_timeline_data(timeline_file) do
    if File.exists?(timeline_file) do
      content = File.read!(timeline_file)
      %{
        exists: true,
        size: byte_size(content),
        last_modified: File.stat!(timeline_file).mtime,
        phase_count: count_phases(content),
        event_count: count_events(content)
      }
    else
      %{exists: false}
    end
  end

  defp load_evidence_data(evidence_file) do
    if File.exists?(evidence_file) do
      content = File.read!(evidence_file)
      %{
        exists: true,
        size: byte_size(content),
        last_modified: File.stat!(evidence_file).mtime,
        evidence_count: count_evidence_items(content),
        integrity_status: extract_integrity_status(content)
      }
    else
      %{exists: false}
    end
  end

  defp load_technical_data(technical_file) do
    if File.exists?(technical_file) do
      content = File.read!(technical_file)
      %{
        exists: true,
        size: byte_size(content),
        last_modified: File.stat!(technical_file).mtime,
        findings_count: count_technical_findings(content),
        tools_used: extract_tools_used(content)
      }
    else
      %{exists: false}
    end
  end

  defp count_phases(content) do
    Regex.scan(~r/### Phase \d+/i, content) |> length()
  end

  defp count_events(content) do
    Regex.scan(~r/\| \d{4}-\d{2}-\d{2}/, content) |> length()
  end

  defp count_evidence_items(content) do
    # Count rows in evidence table excluding header and empty rows
    lines = String.split(content, "\n")

    lines
    |> Enum.count(fn line ->
      String.starts_with?(String.trim(line), "|") and
        not String.contains?(line, "**ID**") and
        not String.contains?(line, "-----") and
        not String.contains?(line, "*No evidence")
    end)
  end

  defp extract_integrity_status(content) do
    cond do
      String.contains?(content, "✅ INTACT") -> "intact"
      String.contains?(content, "⚠️ COMPROMISED") -> "compromised"
      String.contains?(content, "❌ BROKEN") -> "broken"
      true -> "unknown"
    end
  end

  defp count_technical_findings(content) do
    lines = String.split(content, "\n")

    lines
    |> Enum.count(fn line ->
      String.starts_with?(String.trim(line), "|") and
        not String.contains?(line, "**Category**") and
        not String.contains?(line, "-----") and
        not String.contains?(line, "*No findings")
    end)
  end

  defp extract_tools_used(content) do
    # Extract checked items from tool lists
    checked_tools = Regex.scan(~r/- \[x\] (.+)/i, content)
                   |> Enum.map(fn [_, tool] -> String.trim(tool) end)

    length(checked_tools)
  end

  defp analyze_files_status(case_path) do
    required_files = [
      "README.md",
      "timeline.md",
      "evidence-chain.md",
      "technical-analysis.md"
    ]

    files_status = Enum.map(required_files, fn filename ->
      file_path = Path.join(case_path, filename)
      exists = File.exists?(file_path)

      status = if exists do
        stat = File.stat!(file_path)
        %{exists: true, size: stat.size, modified: stat.mtime}
      else
        %{exists: false}
      end

      {filename, status}
    end)

    %{
      files: files_status,
      completion: calculate_files_completion(files_status)
    }
  end

  defp calculate_files_completion(files_status) do
    existing_files = Enum.count(files_status, fn {_, status} -> status.exists end)
    total_files = length(files_status)

    round(existing_files / total_files * 100)
  end

  defp display_case_status(case_data, opts) do
    format = opts[:format] || "table"

    case format do
      "json" ->
        Mix.shell().info(Jason.encode!(case_data, pretty: true))

      "table" ->
        display_table_status(case_data, opts)
    end
  end

  defp display_table_status(case_data, opts) do
    Mix.shell().info("""
    🔍 INVESTIGATION CASE STATUS
    ═══════════════════════════════════════════════════════════════

    📋 CASE INFORMATION
    ───────────────────────────────────────────────────────────────
    Case ID: #{case_data.case_id}
    Title: #{case_data.title}
    Target: #{case_data.identifier}
    Type: #{String.capitalize(case_data.type)}
    Priority: #{format_priority(case_data.priority)}
    Status: #{format_status(case_data.status)}
    Classification: #{String.upcase(case_data.classification)}
    Lead Analyst: #{case_data.analyst}
    Created: #{format_datetime(case_data.created_at)}
    Updated: #{format_datetime(case_data.updated_at)}
    Tags: #{if Enum.empty?(case_data.tags), do: "none", else: Enum.join(case_data.tags, ", ")}
    Source: #{format_source(case_data.source)}
    """)

    if case_data[:confidence_level] do
      Mix.shell().info("Confidence: #{case_data.confidence_level}")
    end

    if case_data[:case_path] do
      Mix.shell().info("Path: #{case_data.case_path}")
    end

    # Show progress information
    if case_data[:progress] do
      show_progress_info(case_data.progress)
    end

    # Show file status
    if case_data[:files_status] do
      show_files_status(case_data.files_status)
    end

    # Show evidence summary if requested
    if opts[:evidence] and case_data[:evidence_data] do
      show_evidence_summary(case_data.evidence_data)
    end

    # Show timeline if requested
    if opts[:timeline] and case_data[:timeline_data] do
      show_timeline_summary(case_data.timeline_data)
    end

    # Show technical analysis if requested
    if opts[:technical] and case_data[:technical_data] do
      show_technical_summary(case_data.technical_data)
    end

    # Show verbose information
    if opts[:verbose] do
      show_verbose_details(case_data)
    end
  end

  defp show_progress_info(progress) do
    Mix.shell().info("""

    📊 PROGRESS INFORMATION
    ───────────────────────────────────────────────────────────────
    Current Phase: #{String.capitalize(progress.phase)}
    Completion: #{progress.completion}%
    Details: #{progress.details}
    """)
  end

  defp show_files_status(files_status) do
    Mix.shell().info("""

    📁 FILES STATUS (#{files_status.completion}% complete)
    ───────────────────────────────────────────────────────────────
    """)

    Enum.each(files_status.files, fn {filename, status} ->
      if status.exists do
        size_kb = Float.round(status.size / 1024, 1)
        Mix.shell().info("    ✅ #{filename} (#{size_kb} KB)")
      else
        Mix.shell().info("    ❌ #{filename} (missing)")
      end
    end)
  end

  defp show_evidence_summary(evidence_data) do
    Mix.shell().info("""

    🧾 EVIDENCE SUMMARY
    ───────────────────────────────────────────────────────────────
    Evidence Items: #{evidence_data.evidence_count}
    Chain Integrity: #{format_integrity_status(evidence_data.integrity_status)}
    Last Updated: #{format_file_time(evidence_data.last_modified)}
    """)
  end

  defp show_timeline_summary(timeline_data) do
    Mix.shell().info("""

    ⏰ TIMELINE SUMMARY
    ───────────────────────────────────────────────────────────────
    Investigation Phases: #{timeline_data.phase_count}
    Recorded Events: #{timeline_data.event_count}
    Last Updated: #{format_file_time(timeline_data.last_modified)}
    """)
  end

  defp show_technical_summary(technical_data) do
    Mix.shell().info("""

    🔧 TECHNICAL ANALYSIS SUMMARY
    ───────────────────────────────────────────────────────────────
    Technical Findings: #{technical_data.findings_count}
    Tools Completed: #{technical_data.tools_used}
    Last Updated: #{format_file_time(technical_data.last_modified)}
    """)
  end

  defp show_verbose_details(case_data) do
    Mix.shell().info("""

    🔍 VERBOSE DETAILS
    ───────────────────────────────────────────────────────────────
    """)

    if case_data.metadata && not Enum.empty?(case_data.metadata) do
      Mix.shell().info("Metadata:")

      Enum.each(case_data.metadata, fn {key, value} ->
        Mix.shell().info("    #{key}: #{inspect(value)}")
      end)
    end

    if case_data[:runs] do
      Mix.shell().info("\nEpistemic Runs:")
      Enum.each(case_data.runs, fn run ->
        Mix.shell().info("    ID: #{run.id}, Status: #{run.status}, Progress: #{run.progress["completion_pct"] || 0}%")
      end)
    end
  end

  defp show_all_cases_status(opts) do
    # Get all active cases or all cases based on options
    cases = if opts[:all] do
      fetch_all_cases()
    else
      fetch_active_cases()
    end

    if Enum.empty?(cases) do
      Mix.shell().info("📋 No investigation cases found")
      return
    end

    Mix.shell().info("""
    📊 INVESTIGATION CASES STATUS OVERVIEW
    ═══════════════════════════════════════════════════════════════
    Total Cases: #{length(cases)}
    """)

    # Group by status
    status_groups = Enum.group_by(cases, & &1.status)

    Enum.each(status_groups, fn {status, group_cases} ->
      Mix.shell().info("\n#{format_status(status)} (#{length(group_cases)} cases)")
      Mix.shell().info(String.duplicate("─", 50))

      Enum.each(group_cases, fn case_data ->
        priority_indicator = case case_data.priority do
          :critical -> "🔴"
          :high -> "🟠"
          :medium -> "🟡"
          :normal -> "🟡"
          :low -> "🟢"
          _ -> "⚫"
        end

        Mix.shell().info("    #{priority_indicator} #{case_data.case_id} - #{case_data.title}")
        Mix.shell().info("      Target: #{case_data.identifier} | Analyst: #{case_data.analyst}")

        if case_data[:progress] do
          Mix.shell().info("      Progress: #{case_data.progress.completion}% (#{case_data.progress.phase})")
        end
      end)
    end)
  end

  defp fetch_all_cases do
    if Code.ensure_loaded?(Prismatic.Investigations) do
      try do
        Investigations.list_cases()
        |> Enum.map(&convert_db_case_to_status/1)
      rescue
        _ -> fetch_cases_from_files()
      end
    else
      fetch_cases_from_files()
    end
  end

  defp fetch_active_cases do
    fetch_all_cases()
    |> Enum.filter(&(&1.status in [:pending, :active]))
  end

  defp fetch_cases_from_files do
    case_dir = ".claude/investigation-cases"

    if File.exists?(case_dir) do
      case_dir
      |> File.ls!()
      |> Enum.filter(&File.dir?(Path.join(case_dir, &1)))
      |> Enum.map(&load_case_from_directory(Path.join(case_dir, &1)))
      |> Enum.reject(&is_nil/1)
    else
      []
    end
  end

  defp show_health_report do
    Mix.shell().info("""
    🏥 INVESTIGATION SYSTEM HEALTH REPORT
    ═══════════════════════════════════════════════════════════════

    📊 DATABASE CONNECTIVITY
    ───────────────────────────────────────────────────────────────
    """)

    # Test database connection
    db_status = test_database_connection()
    Mix.shell().info("Database: #{format_health_status(db_status)}")

    # Test file system
    fs_status = test_file_system()
    Mix.shell().info("File System: #{format_health_status(fs_status)}")

    # Show investigation statistics
    show_investigation_statistics()

    # Show system resources
    show_system_resources()
  end

  defp test_database_connection do
    if Code.ensure_loaded?(Prismatic.Investigations) do
      try do
        Investigations.list_cases(limit: 1)
        :healthy
      rescue
        _ -> :unhealthy
      end
    else
      :unavailable
    end
  end

  defp test_file_system do
    case_dir = ".claude/investigation-cases"

    if File.exists?(case_dir) and File.dir?(case_dir) do
      # Test write permissions
      test_file = Path.join(case_dir, ".health_check_#{:rand.uniform(1000)}")

      try do
        File.write!(test_file, "test")
        File.rm!(test_file)
        :healthy
      rescue
        _ -> :unhealthy
      end
    else
      :unavailable
    end
  end

  defp show_investigation_statistics do
    cases = fetch_all_cases()

    status_counts = cases
                   |> Enum.group_by(& &1.status)
                   |> Enum.map(fn {status, list} -> {status, length(list)} end)

    priority_counts = cases
                     |> Enum.group_by(& &1.priority)
                     |> Enum.map(fn {priority, list} -> {priority, length(list)} end)

    Mix.shell().info("""

    📈 INVESTIGATION STATISTICS
    ───────────────────────────────────────────────────────────────
    Total Cases: #{length(cases)}

    By Status:
    #{format_stat_counts(status_counts)}

    By Priority:
    #{format_stat_counts(priority_counts)}
    """)
  end

  defp format_stat_counts(counts) do
    counts
    |> Enum.map(fn {key, count} -> "    #{key}: #{count}" end)
    |> Enum.join("\n")
  end

  defp show_system_resources do
    memory_info = :erlang.memory()
    process_count = :erlang.system_info(:process_count)
    scheduler_count = :erlang.system_info(:schedulers)

    Mix.shell().info("""

    ⚙️  SYSTEM RESOURCES
    ───────────────────────────────────────────────────────────────
    Memory Total: #{format_bytes(memory_info[:total])}
    Memory Processes: #{format_bytes(memory_info[:processes])}
    Process Count: #{process_count}
    Schedulers: #{scheduler_count}
    """)
  end

  defp show_monitoring_status do
    Mix.shell().info("""
    📡 INVESTIGATION MONITORING STATUS
    ═══════════════════════════════════════════════════════════════

    🔄 ACTIVE MONITORING
    ───────────────────────────────────────────────────────────────
    """)

    active_cases = fetch_active_cases()

    if Enum.empty?(active_cases) do
      Mix.shell().info("No active investigations require monitoring")
    else
      Enum.each(active_cases, fn case_data ->
        Mix.shell().info("✅ #{case_data.case_id} - #{case_data.title}")
        Mix.shell().info("    Status: #{format_status(case_data.status)} | Priority: #{format_priority(case_data.priority)}")

        if case_data[:progress] do
          Mix.shell().info("    Progress: #{case_data.progress.completion}%")
        end
      end)
    end

    Mix.shell().info("""

    📊 MONITORING STATISTICS
    ───────────────────────────────────────────────────────────────
    Active Cases: #{length(active_cases)}
    Monitoring Frequency: Based on priority level
    Last Health Check: #{format_timestamp()}
    """)
  end

  defp show_performance_metrics do
    Mix.shell().info("""
    ⚡ INVESTIGATION PERFORMANCE METRICS
    ═══════════════════════════════════════════════════════════════

    📊 SYSTEM PERFORMANCE
    ───────────────────────────────────────────────────────────────
    """)

    # Calculate performance metrics
    all_cases = fetch_all_cases()
    completed_cases = Enum.filter(all_cases, &(&1.status == :completed))

    avg_completion_time = calculate_average_completion_time(completed_cases)
    case_creation_rate = calculate_case_creation_rate(all_cases)

    Mix.shell().info("Total Cases: #{length(all_cases)}")
    Mix.shell().info("Completed Cases: #{length(completed_cases)}")

    if avg_completion_time do
      Mix.shell().info("Average Completion Time: #{avg_completion_time} days")
    end

    if case_creation_rate do
      Mix.shell().info("Case Creation Rate: #{case_creation_rate} cases/week")
    end

    # Show resource utilization
    memory_info = :erlang.memory()

    Mix.shell().info("""

    🔧 RESOURCE UTILIZATION
    ───────────────────────────────────────────────────────────────
    Memory Usage: #{format_bytes(memory_info[:total])}
    Process Count: #{:erlang.system_info(:process_count)}
    Uptime: #{format_uptime()}
    """)
  end

  defp calculate_average_completion_time(completed_cases) do
    if Enum.empty?(completed_cases) do
      nil
    else
      total_days = Enum.reduce(completed_cases, 0, fn case_data, acc ->
        duration_days = DateTime.diff(case_data.updated_at, case_data.created_at, :day)
        acc + max(duration_days, 0)
      end)

      Float.round(total_days / length(completed_cases), 1)
    end
  end

  defp calculate_case_creation_rate(all_cases) do
    if length(all_cases) < 2 do
      nil
    else
      sorted_cases = Enum.sort_by(all_cases, & &1.created_at, DateTime)
      oldest = List.first(sorted_cases)
      newest = List.last(sorted_cases)

      weeks_span = max(DateTime.diff(newest.created_at, oldest.created_at, :day) / 7, 1)
      Float.round(length(all_cases) / weeks_span, 1)
    end
  end

  defp suggest_similar_cases(identifier) do
    all_cases = fetch_all_cases()

    similar = all_cases
             |> Enum.filter(fn case_data ->
               String.jaro_distance(String.downcase(identifier), String.downcase(case_data.slug)) > 0.6 or
               String.jaro_distance(String.downcase(identifier), String.downcase(case_data.identifier)) > 0.6
             end)
             |> Enum.take(3)

    if not Enum.empty?(similar) do
      Mix.shell().info("\n💡 Similar cases found:")

      Enum.each(similar, fn case_data ->
        Mix.shell().info("    • #{case_data.case_id} - #{case_data.title}")
      end)

      Mix.shell().info("\nTry: mix investigation.status <case_id>")
    end
  end

  defp format_priority(:critical), do: "🔴 CRITICAL"
  defp format_priority(:high), do: "🟠 HIGH"
  defp format_priority(:medium), do: "🟡 MEDIUM"
  defp format_priority(:normal), do: "🟡 MEDIUM"
  defp format_priority(:low), do: "🟢 LOW"
  defp format_priority(priority), do: "#{priority}"

  defp format_status(:pending), do: "🔄 PENDING"
  defp format_status(:active), do: "🟢 ACTIVE"
  defp format_status(:completed), do: "✅ COMPLETE"
  defp format_status(:archived), do: "📦 ARCHIVED"
  defp format_status(status), do: "#{status}"

  defp format_source(:database), do: "Database"
  defp format_source(:file_json), do: "JSON File"
  defp format_source(:file_readme), do: "README File"
  defp format_source(source), do: "#{source}"

  defp format_health_status(:healthy), do: "✅ Healthy"
  defp format_health_status(:unhealthy), do: "❌ Unhealthy"
  defp format_health_status(:unavailable), do: "⚠️ Unavailable"

  defp format_integrity_status("intact"), do: "✅ INTACT"
  defp format_integrity_status("compromised"), do: "⚠️ COMPROMISED"
  defp format_integrity_status("broken"), do: "❌ BROKEN"
  defp format_integrity_status(_), do: "❓ UNKNOWN"

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M")
  end

  defp format_timestamp do
    Calendar.strftime(DateTime.utc_now(), "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_file_time({{year, month, day}, {hour, minute, _second}}) do
    "#{year}-#{:io_lib.format("~2..0B", [month])}-#{:io_lib.format("~2..0B", [day])} #{:io_lib.format("~2..0B", [hour])}:#{:io_lib.format("~2..0B", [minute])}"
  end

  defp format_bytes(bytes) do
    cond do
      bytes >= 1_073_741_824 -> "#{Float.round(bytes / 1_073_741_824, 2)} GB"
      bytes >= 1_048_576 -> "#{Float.round(bytes / 1_048_576, 2)} MB"
      bytes >= 1024 -> "#{Float.round(bytes / 1024, 2)} KB"
      true -> "#{bytes} B"
    end
  end

  defp format_uptime do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    uptime_seconds = div(uptime_ms, 1000)

    hours = div(uptime_seconds, 3600)
    minutes = div(rem(uptime_seconds, 3600), 60)

    "#{hours}h #{minutes}m"
  end

  defp show_usage do
    Mix.shell().info("""
    Usage: mix investigation.status [case_slug_or_id] [options]

    Examples:
      mix investigation.status asikm-com           # Status for specific case
      mix investigation.status --all               # All cases status
      mix investigation.status --monitoring        # Monitoring status
      mix investigation.status --health-report     # System health
      mix investigation.status asikm-com --verbose # Detailed information

    Options:
      --all                Show all cases (not just active)
      --verbose           Show detailed information
      --monitoring        Show monitoring system status
      --health-report     Generate system health report
      --performance       Show performance metrics
      --timeline          Show investigation timeline
      --evidence          Show evidence summary
      --technical         Show technical analysis status
      --format FORMAT     Output format (table, json)
      --watch             Continuous monitoring
      --interval SECONDS  Watch interval (default: 30)

    Case Information:
      • Case metadata and current phase
      • Progress indicators and completion
      • Evidence collection status
      • Technical analysis progress
      • Quality metrics and confidence
      • Recent activity and timeline
    """)
  end
end
