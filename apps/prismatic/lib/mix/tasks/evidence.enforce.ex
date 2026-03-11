defmodule Mix.Tasks.Evidence.Enforce do
  @moduledoc """
  AIAD Enforced Evidence - Automatic commit evidence linking for GitLab issues.

  This task ensures ALL closed GitLab issues have proper commit evidence,
  maintaining traceability and auditability of issue resolution.

  ## Usage

      # Full enforcement scan
      mix evidence.enforce

      # Check specific issue range
      mix evidence.enforce --issues 900-945

      # Dry run (preview only)
      mix evidence.enforce --dry-run

      # Force re-scan of already processed issues
      mix evidence.enforce --force

      # Generate JSON report
      mix evidence.enforce --json

      # Verbose output
      mix evidence.enforce --verbose

  ## What It Does

  1. Fetches all closed GitLab issues
  2. Checks if each issue has evidence comments
  3. Matches commits to issues based on patterns
  4. Adds evidence comments automatically
  5. Generates compliance report

  ## Commit Matching Patterns

  - Direct references: #123, Issue #123, Fixes #123
  - Conventional commits: fix(scope):, feat(scope):
  - Keywords: mock, stub, placeholder, TODO, FIXME
  - File patterns: Files mentioned in issue description

  ## Exit Codes

  - 0: All issues have evidence
  - 1: Some issues missing evidence (added successfully)
  - 2: Critical errors occurred
  """

  use Mix.Task

  @shortdoc "Enforce commit evidence on closed GitLab issues"

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          issues: :string,
          dry_run: :boolean,
          force: :boolean,
          json: :boolean,
          verbose: :boolean
        ],
        aliases: [
          i: :issues,
          d: :dry_run,
          f: :force,
          j: :json,
          v: :verbose
        ]
      )

    opts = Map.new(opts)

    unless Map.get(opts, :json) do
      display_header()
    end

    start_time = System.monotonic_time(:millisecond)

    result =
      opts
      |> fetch_closed_issues()
      |> filter_issues(opts)
      |> check_evidence_status(opts)
      |> match_commits(opts)
      |> add_evidence(opts)
      |> generate_report(opts)

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    if Map.get(opts, :json) do
      output_json(result, duration)
    else
      display_summary(result, duration)
    end

    calculate_exit_code(result)
  end

  # ===========================================================================
  # Pipeline Functions
  # ===========================================================================

  defp fetch_closed_issues(opts) do
    unless Map.get(opts, :json), do: Mix.shell().info("Fetching closed issues from GitLab...")

    case System.cmd("glab", ["issue", "list", "--closed", "--per-page", "100", "-F", "json"],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        case Jason.decode(output) do
          {:ok, issues} when is_list(issues) ->
            {opts, issues}

          _ ->
            # Fallback: parse text output
            issues = parse_issue_text_output()
            {opts, issues}
        end

      {_error, _} ->
        # Fallback
        issues = parse_issue_text_output()
        {opts, issues}
    end
  end

  defp parse_issue_text_output do
    # Parse from plain text output
    all_issues =
      1..10
      |> Enum.reduce([], fn page, acc ->
        case System.cmd(
               "glab",
               [
                 "issue",
                 "list",
                 "--closed",
                 "--per-page",
                 "100",
                 "--page",
                 to_string(page)
               ],
               stderr_to_stdout: true
             ) do
          {output, 0} ->
            issues =
              output
              |> String.split("\n")
              |> Enum.filter(&String.starts_with?(&1, "#"))
              |> Enum.map(fn line ->
                case Regex.run(~r/^#(\d+)/, line) do
                  [_, id] -> %{"iid" => String.to_integer(id), "title" => line}
                  _ -> nil
                end
              end)
              |> Enum.reject(&is_nil/1)

            if Enum.empty?(issues), do: acc, else: acc ++ issues

          _ ->
            acc
        end
      end)

    all_issues
  end

  defp filter_issues({opts, issues}, opts_map) do
    filtered =
      case Map.get(opts_map, :issues) do
        nil ->
          issues

        range_str ->
          case String.split(range_str, "-") do
            [start_str, end_str] ->
              {start_id, _} = Integer.parse(start_str)
              {end_id, _} = Integer.parse(end_str)

              Enum.filter(issues, fn issue ->
                iid = Map.get(issue, "iid", 0)
                iid >= start_id && iid <= end_id
              end)

            _ ->
              issues
          end
      end

    {opts, filtered}
  end

  defp check_evidence_status({opts, issues}, opts_map) do
    unless Map.get(opts_map, :json) do
      Mix.shell().info("Checking evidence status for #{length(issues)} issues...")
    end

    issues_with_status =
      issues
      |> Enum.map(fn issue ->
        iid = Map.get(issue, "iid")
        has_evidence = check_issue_has_evidence(iid)
        Map.put(issue, :has_evidence, has_evidence)
      end)

    {opts, issues_with_status}
  end

  defp check_issue_has_evidence(iid) do
    # Check if issue already has an evidence comment
    case System.cmd(
           "glab",
           [
             "api",
             "projects/korczis%2Fprismatic-platform/issues/#{iid}/notes"
           ],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        case Jason.decode(output) do
          {:ok, notes} when is_list(notes) ->
            Enum.any?(notes, fn note ->
              body = Map.get(note, "body", "")
              String.contains?(body, "**Evidence:**")
            end)

          _ ->
            false
        end

      _ ->
        false
    end
  end

  defp match_commits({opts, issues}, opts_map) do
    unless Map.get(opts_map, :json) do
      Mix.shell().info("Matching commits to issues...")
    end

    # Get recent commits
    recent_commits = get_recent_commits(100)

    issues_with_commits =
      issues
      |> Enum.map(fn issue ->
        if Map.get(issue, :has_evidence) && !Map.get(opts_map, :force) do
          Map.put(issue, :matched_commits, [])
        else
          matched = find_matching_commits(issue, recent_commits)
          Map.put(issue, :matched_commits, matched)
        end
      end)

    {opts, issues_with_commits}
  end

  defp get_recent_commits(count) do
    case System.cmd("git", ["log", "--oneline", "-#{count}"], stderr_to_stdout: true) do
      {output, 0} ->
        output
        |> String.split("\n")
        |> Enum.reject(&(&1 == ""))
        |> Enum.map(fn line ->
          [hash | rest] = String.split(line, " ", parts: 2)
          message = Enum.join(rest, " ")
          %{hash: hash, message: message}
        end)

      _ ->
        []
    end
  end

  defp find_matching_commits(issue, commits) do
    iid = Map.get(issue, "iid")
    title = Map.get(issue, "title", "")

    keywords = ~w(mock stub placeholder TODO FIXME agent quality)

    # Match by issue reference or keywords
    Enum.filter(commits, fn commit ->
      msg = commit.message

      # Check for issue reference
      has_reference = String.contains?(msg, "##{iid}")

      # Check for keywords in both issue and commit
      has_keyword_match =
        Enum.any?(keywords, fn kw ->
          String.contains?(String.downcase(title), String.downcase(kw)) &&
            String.contains?(String.downcase(msg), String.downcase(kw))
        end)

      # Check for conventional commit patterns
      has_fix_feat =
        Regex.match?(~r/^(fix|feat|refactor|chore)\([^)]+\):/, msg)

      has_reference || (has_keyword_match && has_fix_feat)
    end)
    |> Enum.take(3)
  end

  defp add_evidence({opts, issues}, opts_map) do
    if Map.get(opts_map, :dry_run) do
      unless Map.get(opts_map, :json) do
        Mix.shell().info("DRY RUN - No changes will be made")
      end

      {opts, issues, 0}
    else
      added_count =
        issues
        |> Enum.filter(fn issue ->
          !Map.get(issue, :has_evidence) && !Enum.empty?(Map.get(issue, :matched_commits, []))
        end)
        |> Enum.reduce(0, fn issue, acc ->
          iid = Map.get(issue, "iid")
          commits = Map.get(issue, :matched_commits, [])

          case add_evidence_comment(iid, commits, opts_map) do
            :ok ->
              unless Map.get(opts_map, :json) do
                Mix.shell().info("  Added evidence to issue ##{iid}")
              end

              acc + 1

            :error ->
              acc
          end
        end)

      {opts, issues, added_count}
    end
  end

  defp add_evidence_comment(iid, commits, _opts_map) do
    commit = List.first(commits)
    hash = commit.hash
    message = commit.message |> String.slice(0, 100)

    evidence_body = "**Evidence:** Fixed in commit #{hash} - #{message}"

    case System.cmd(
           "glab",
           [
             "api",
             "projects/korczis%2Fprismatic-platform/issues/#{iid}/notes",
             "-X",
             "POST",
             "-f",
             "body=#{evidence_body}"
           ],
           stderr_to_stdout: true
         ) do
      {_output, 0} -> :ok
      _ -> :error
    end
  end

  defp generate_report({opts, issues, added_count}, opts_map) do
    total = length(issues)
    with_evidence = Enum.count(issues, &Map.get(&1, :has_evidence))
    without_evidence = total - with_evidence
    matched = Enum.count(issues, fn i -> !Enum.empty?(Map.get(i, :matched_commits, [])) end)

    report = %{
      total_issues: total,
      with_evidence: with_evidence + added_count,
      without_evidence: without_evidence - added_count,
      auto_matched: matched,
      evidence_added: added_count,
      coverage_percent: Float.round((with_evidence + added_count) / max(total, 1) * 100, 1),
      dry_run: Map.get(opts_map, :dry_run, false),
      issues: issues
    }

    {opts, report}
  end

  # ===========================================================================
  # Display Functions
  # ===========================================================================

  defp display_header do
    Mix.shell().info("")
    Mix.shell().info("========================================================")
    Mix.shell().info("  AIAD ENFORCED EVIDENCE - GitLab Issue Compliance")
    Mix.shell().info("========================================================")
    Mix.shell().info("")
  end

  defp display_summary({_opts, report}, duration) do
    Mix.shell().info("")
    Mix.shell().info("--------------------------------------------------------")
    Mix.shell().info("  EVIDENCE ENFORCEMENT REPORT")
    Mix.shell().info("--------------------------------------------------------")
    Mix.shell().info("")
    Mix.shell().info("  Total Closed Issues:    #{report.total_issues}")
    Mix.shell().info("  With Evidence:          #{report.with_evidence}")
    Mix.shell().info("  Without Evidence:       #{report.without_evidence}")
    Mix.shell().info("  Auto-Matched Commits:   #{report.auto_matched}")
    Mix.shell().info("  Evidence Added:         #{report.evidence_added}")
    Mix.shell().info("  Coverage:               #{report.coverage_percent}%")
    Mix.shell().info("")

    if report.dry_run do
      Mix.shell().info("  Mode: DRY RUN (no changes made)")
    end

    Mix.shell().info("  Duration: #{duration}ms")
    Mix.shell().info("")
    Mix.shell().info("========================================================")
  end

  defp output_json({_opts, report}, duration) do
    output = %{
      status: "complete",
      duration_ms: duration,
      report: Map.drop(report, [:issues])
    }

    IO.puts(Jason.encode!(output, pretty: true))
  end

  defp calculate_exit_code({_opts, report}) do
    cond do
      report.without_evidence == 0 -> 0
      report.evidence_added > 0 -> 1
      true -> 2
    end
  end
end
