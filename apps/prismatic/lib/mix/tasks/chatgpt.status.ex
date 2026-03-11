defmodule Mix.Tasks.Chatgpt.Status do
  @shortdoc "Show ChatGPT sync status and history"
  @moduledoc """
  Shows the current ChatGPT synchronization status and history.

  ## Usage

      mix chatgpt.status           # Show current status
      mix chatgpt.status --history # Show sync history
      mix chatgpt.status --json    # Output as JSON

  ## Options

    * `--history` - Show sync history (last 10 syncs)
    * `--json` - Output as JSON
    * `--verbose` - Show detailed information

  ## Output

  Shows:
  - Current assistant ID
  - Last sync timestamp
  - Sync method used
  - Archive details
  - S3 presigned URL (if available)
  """

  use Mix.Task

  @requirements ["app.start"]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          history: :boolean,
          json: :boolean,
          verbose: :boolean,
          help: :boolean
        ],
        aliases: [
          h: :history,
          j: :json,
          v: :verbose
        ]
      )

    if Map.get(opts, :help) do
      Mix.shell().info(@moduledoc)
    else
      show_status(opts)
    end
  end

  defp show_status(opts) do
    status = gather_status()

    if Map.get(opts, :json) do
      Mix.shell().info(Jason.encode!(status, pretty: true))
    else
      print_status(status, opts)
    end
  end

  defp gather_status do
    %{
      assistant_id: read_file(".chatgpt-assistant-id"),
      s3_url: read_file(".chatgpt-s3-url"),
      last_sync: get_last_sync(),
      history: get_sync_history(),
      git_commit: get_git_commit(),
      git_branch: get_git_branch()
    }
  end

  defp print_status(status, opts) do
    Mix.shell().info("""

    #{IO.ANSI.blue()}═══ ChatGPT Sync Status ═══#{IO.ANSI.reset()}

    #{IO.ANSI.cyan()}Assistant ID:#{IO.ANSI.reset()} #{status.assistant_id || "Not configured"}
    #{IO.ANSI.cyan()}S3 URL:#{IO.ANSI.reset()}       #{if status.s3_url, do: "Available (see .chatgpt-s3-url)", else: "Not available"}
    #{IO.ANSI.cyan()}Last Sync:#{IO.ANSI.reset()}    #{format_last_sync(status.last_sync)}
    #{IO.ANSI.cyan()}Git Commit:#{IO.ANSI.reset()}   #{status.git_commit}
    #{IO.ANSI.cyan()}Git Branch:#{IO.ANSI.reset()}   #{status.git_branch}
    """)

    if Map.get(opts, :history) && status.history do
      print_history(status.history)
    end

    if Map.get(opts, :verbose) && status.s3_url do
      Mix.shell().info("""

      #{IO.ANSI.cyan()}S3 Presigned URL:#{IO.ANSI.reset()}
      #{status.s3_url}
      """)
    end
  end

  defp print_history(history) do
    Mix.shell().info("\n#{IO.ANSI.cyan()}Recent Syncs:#{IO.ANSI.reset()}")

    history
    |> Enum.take(10)
    |> Enum.each(fn entry ->
      Mix.shell().info(
        "  #{IO.ANSI.green()}•#{IO.ANSI.reset()} #{entry.timestamp} - #{entry.method} (#{entry.commit})"
      )
    end)
  end

  defp format_last_sync(nil), do: "Never"

  defp format_last_sync(sync) do
    "#{sync.timestamp} via #{sync.method}"
  end

  defp get_last_sync do
    case get_sync_history() do
      [last | _] -> last
      [] -> nil
    end
  end

  defp get_sync_history do
    metrics_file = Path.join([File.cwd!(), ".claude", "metrics", "chatgpt-sync.jsonl"])

    if File.exists?(metrics_file) do
      metrics_file
      |> File.read!()
      |> String.split("\n", trim: true)
      |> Enum.map(&Jason.decode!/1)
      |> Enum.map(fn m ->
        %{
          timestamp: m["timestamp"],
          method: m["method"],
          commit: m["commit"],
          assistant_id: m["assistant_id"]
        }
      end)
      |> Enum.reverse()
    else
      []
    end
  rescue
    _ -> []
  end

  defp read_file(filename) do
    path = Path.join(File.cwd!(), filename)

    if File.exists?(path) do
      path
      |> File.read!()
      |> String.trim()
    else
      nil
    end
  rescue
    _ -> nil
  end

  defp get_git_commit do
    case System.cmd("git", ["rev-parse", "--short", "HEAD"], stderr_to_stdout: true) do
      {commit, 0} -> String.trim(commit)
      _ -> "unknown"
    end
  end

  defp get_git_branch do
    case System.cmd("git", ["rev-parse", "--abbrev-ref", "HEAD"], stderr_to_stdout: true) do
      {branch, 0} -> String.trim(branch)
      _ -> "unknown"
    end
  end
end
