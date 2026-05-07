defmodule Mix.Tasks.Aiad.Incidents do
  @moduledoc """
  Manage AIAD SIX SIGMA PSYCHO MODE incidents.

  ## Commands

      mix aiad.incidents                  # List recent incidents
      mix aiad.incidents list             # List incidents with options
      mix aiad.incidents show <id>        # Show incident details
      mix aiad.incidents stats            # Show incident statistics
      mix aiad.incidents summary          # Generate CI summary
      mix aiad.incidents clean            # Clean old incidents

  ## Options

      --limit N       Limit number of incidents (default: 20)
      --type TYPE     Filter by type (gate_failure, bypass_attempt, etc.)
      --severity SEV  Filter by severity (critical, high, medium, low)
      --since DAYS    Show incidents from last N days
      --format FMT    Output format (table, json, markdown)
      --output FILE   Write output to file

  ## Examples

      # List last 10 incidents
      mix aiad.incidents list --limit 10

      # Show critical bypass attempts
      mix aiad.incidents list --type bypass_attempt --severity critical

      # Generate CI summary
      mix aiad.incidents summary --output .aiad/reports/incidents-summary.txt

      # Clean incidents older than 30 days
      mix aiad.incidents clean --older-than 30

  """
  use Mix.Task

  alias Prismatic.AIAD.SixSigma.IncidentTracker

  @shortdoc "Manage AIAD SIX SIGMA incidents"

  @impl Mix.Task
  def run(args) do
    {opts, args, _} =
      OptionParser.parse(args,
        strict: [
          limit: :integer,
          type: :string,
          severity: :string,
          since: :integer,
          format: :string,
          output: :string,
          older_than: :integer,
          help: :boolean
        ],
        aliases: [
          l: :limit,
          t: :type,
          s: :severity,
          f: :format,
          o: :output,
          h: :help
        ]
      )

    if Map.get(opts, :help) do
      Mix.shell().info(@moduledoc)
    else
      command = List.first(args) || "list"
      remaining_args = Enum.drop(args, 1)
      run_command(command, remaining_args, opts)
    end
  end

  defp run_command("list", _args, opts) do
    list_opts = build_list_opts(opts)

    case IncidentTracker.list_incidents(list_opts) do
      {:ok, incidents} ->
        format = opts[:format] || "table"
        output = format_incidents(incidents, format)
        output_result(output, Map.get(opts, :output))

      {:error, reason} ->
        Mix.shell().error("Failed to list incidents: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp run_command("show", args, opts) do
    case args do
      [incident_id] ->
        case IncidentTracker.get_incident(incident_id) do
          {:ok, incident} ->
            format = opts[:format] || "json"
            output = format_incident_details(incident, format)
            output_result(output, Map.get(opts, :output))

          {:error, :not_found} ->
            Mix.shell().error("Incident not found: #{incident_id}")
            exit({:shutdown, 1})

          {:error, reason} ->
            Mix.shell().error("Failed to get incident: #{inspect(reason)}")
            exit({:shutdown, 1})
        end

      _ ->
        Mix.shell().error("Usage: mix aiad.incidents show <incident_id>")
        exit({:shutdown, 1})
    end
  end

  defp run_command("stats", _args, opts) do
    case IncidentTracker.get_statistics() do
      {:ok, stats} ->
        output = format_statistics(stats, opts[:format] || "table")
        output_result(output, Map.get(opts, :output))

      {:error, reason} ->
        Mix.shell().error("Failed to get statistics: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp run_command("summary", _args, opts) do
    case IncidentTracker.generate_ci_summary() do
      {:ok, summary} ->
        output_result(summary, Map.get(opts, :output))

      {:error, reason} ->
        Mix.shell().error("Failed to generate summary: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp run_command("clean", _args, opts) do
    older_than = Map.get(opts, :older_than, 30)

    Mix.shell().info("Cleaning incidents older than #{older_than} days...")

    cutoff =
      DateTime.utc_now()
      |> DateTime.add(-older_than * 24 * 3600, :second)

    case IncidentTracker.list_incidents(limit: 10_000) do
      {:ok, incidents} ->
        old_incidents =
          Enum.filter(incidents, fn i ->
            case DateTime.from_iso8601(i.timestamp) do
              {:ok, ts, _} -> DateTime.compare(ts, cutoff) == :lt
              _ -> false
            end
          end)

        count = length(old_incidents)

        if count > 0 do
          Enum.each(old_incidents, fn i ->
            IncidentTracker.delete_incident(i.id)
          end)

          Mix.shell().info("Deleted #{count} old incidents.")
        else
          Mix.shell().info("No incidents older than #{older_than} days found.")
        end

      {:error, reason} ->
        Mix.shell().error("Failed to list incidents: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp run_command(unknown, _args, _opts) do
    Mix.shell().error("Unknown command: #{unknown}")
    Mix.shell().info("Run 'mix aiad.incidents --help' for usage information.")
    exit({:shutdown, 1})
  end

  # ===========================================================================
  # Option Building
  # ===========================================================================

  defp build_list_opts(opts) do
    list_opts = [limit: Map.get(opts, :limit, 20)]

    list_opts =
      if Map.get(opts, :type) do
        type = String.to_existing_atom(Map.get(opts, :type))
        Keyword.put(list_opts, :type, type)
      else
        list_opts
      end

    list_opts =
      if Map.get(opts, :severity) do
        severity = String.to_existing_atom(Map.get(opts, :severity))
        Keyword.put(list_opts, :severity, severity)
      else
        list_opts
      end

    if Map.get(opts, :since) do
      since =
        DateTime.utc_now()
        |> DateTime.add(-Map.get(opts, :since) * 24 * 3600, :second)

      Keyword.put(list_opts, :since, since)
    else
      list_opts
    end
  end

  # ===========================================================================
  # Formatting
  # ===========================================================================

  defp format_incidents(incidents, "table") do
    header = """
    ============================================================
    AIAD SIX SIGMA INCIDENTS
    ============================================================
    Total: #{length(incidents)}

    """

    rows =
      incidents
      |> Enum.map(fn i ->
        id_short = String.slice(i.id, 0, 20)
        type = String.pad_trailing(to_string(i.type), 18)
        severity = severity_badge(i.severity)
        msg = String.slice(i.violation.message || "", 0, 40)
        "  #{severity} #{id_short}  #{type}  #{msg}"
      end)
      |> Enum.join("\n")

    header <> rows <> "\n"
  end

  defp format_incidents(incidents, "json") do
    Jason.encode!(incidents, pretty: true)
  end

  defp format_incidents(incidents, "markdown") do
    header = """
    # AIAD SIX SIGMA Incidents

    **Total**: #{length(incidents)}

    | ID | Type | Severity | Message |
    |----|------|----------|---------|
    """

    rows =
      incidents
      |> Enum.map(fn i ->
        id_short = String.slice(i.id, 0, 15)
        msg = String.slice(i.violation.message || "", 0, 50)
        "| #{id_short} | #{i.type} | #{i.severity} | #{msg} |"
      end)
      |> Enum.join("\n")

    header <> rows <> "\n"
  end

  defp format_incidents(incidents, _), do: format_incidents(incidents, "table")

  defp format_incident_details(incident, "json") do
    Jason.encode!(incident, pretty: true)
  end

  defp format_incident_details(incident, _format) do
    """
    ============================================================
    INCIDENT DETAILS
    ============================================================

    ID:        #{incident.id}
    Type:      #{incident.type}
    Severity:  #{incident.severity}
    Timestamp: #{incident.timestamp}
    Mode:      #{incident.mode}

    VIOLATION
    ---------
    Message: #{incident.violation.message}
    #{format_violations_list(incident.violation.violations || [])}

    ENVIRONMENT
    -----------
    User:     #{incident.environment.user}
    Hostname: #{incident.environment.hostname}
    Branch:   #{incident.environment.git_branch}
    Commit:   #{incident.environment.git_commit}
    Elixir:   #{incident.environment.elixir_version}

    REMEDIATION
    -----------
    Priority: #{incident.remediation.priority}
    Action:   #{incident.remediation.suggested_action}
    Docs:     #{incident.remediation.documentation_link}

    ============================================================
    """
  end

  defp format_violations_list([]), do: "  (no violations)"

  defp format_violations_list(violations) do
    violations
    |> Enum.take(10)
    |> Enum.map(fn v ->
      case v do
        %{file: file, line: line, message: msg} -> "  - #{file}:#{line}: #{msg}"
        %{file: file, message: msg} -> "  - #{file}: #{msg}"
        %{message: msg} -> "  - #{msg}"
        _ -> "  - #{inspect(v)}"
      end
    end)
    |> Enum.join("\n")
  end

  defp format_statistics(stats, "json") do
    Jason.encode!(stats, pretty: true)
  end

  defp format_statistics(stats, _format) do
    by_type =
      stats.by_type
      |> Enum.map(fn {k, v} -> "  #{k}: #{v}" end)
      |> Enum.join("\n")

    by_severity =
      stats.by_severity
      |> Enum.map(fn {k, v} -> "  #{k}: #{v}" end)
      |> Enum.join("\n")

    """
    ============================================================
    INCIDENT STATISTICS
    ============================================================

    Total Incidents: #{stats.total}
    Last 24 hours:   #{stats.last_24h}
    Last 7 days:     #{stats.last_7d}

    BY TYPE
    -------
    #{by_type}

    BY SEVERITY
    -----------
    #{by_severity}

    Generated: #{stats.generated_at}
    ============================================================
    """
  end

  defp severity_badge(:critical), do: "[CRIT]"
  defp severity_badge("critical"), do: "[CRIT]"
  defp severity_badge(:high), do: "[HIGH]"
  defp severity_badge("high"), do: "[HIGH]"
  defp severity_badge(:medium), do: "[MED ]"
  defp severity_badge("medium"), do: "[MED ]"
  defp severity_badge(:low), do: "[LOW ]"
  defp severity_badge("low"), do: "[LOW ]"
  defp severity_badge(_), do: "[??? ]"

  # ===========================================================================
  # Output
  # ===========================================================================

  defp output_result(content, nil) do
    Mix.shell().info(content)
  end

  defp output_result(content, file_path) do
    dir = Path.dirname(file_path)
    File.mkdir_p!(dir)

    case File.write(file_path, content) do
      :ok ->
        Mix.shell().info("Output written to: #{file_path}")

      {:error, reason} ->
        Mix.shell().error("Failed to write output: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end
end
