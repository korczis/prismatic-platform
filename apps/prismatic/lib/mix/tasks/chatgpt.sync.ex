defmodule Mix.Tasks.Chatgpt.Sync do
  @shortdoc "Sync Prismatic Platform to ChatGPT ecosystem"
  @moduledoc """
  Syncs the Prismatic Platform source archive to ChatGPT ecosystem.

  ## Usage

      # Auto-detect best method
      mix chatgpt.sync

      # Force specific method
      mix chatgpt.sync --method assistants
      mix chatgpt.sync --method s3
      mix chatgpt.sync --method all

      # Use existing archive
      mix chatgpt.sync --archive prismatic-platform-full-20260121.zip

      # Update existing assistant
      mix chatgpt.sync --assistant-id asst_abc123

      # With notifications
      mix chatgpt.sync --notify

      # Dry run
      mix chatgpt.sync --dry-run

  ## Options

    * `--method` - Force specific method: assistants, s3, all (default: auto)
    * `--archive` - Use existing archive instead of creating new
    * `--assistant-id` - Update existing assistant
    * `--project-name` - ChatGPT project name (default: prismatic)
    * `--notify` - Send notifications on completion
    * `--dry-run` - Show what would be done without executing
    * `--verbose` - Verbose output

  ## Environment Variables

    * `OPENAI_API_KEY` - Required for Assistants API
    * `SLACK_WEBHOOK_URL` - Optional Slack notifications
    * `AWS_S3_BUCKET` - Optional S3 bucket for backup
    * `PRISMATIC_ASSISTANT_ID` - Default assistant to update

  ## Methods

  ### Assistants API (Primary)
  Creates or updates an OpenAI Assistant with the project archive.
  Fully automated, provides API access to the codebase context.

  ### S3 Backup
  Uploads archive to S3 for backup and manual retrieval.
  Generates presigned URL valid for 7 days.

  ## Examples

      # Quick sync with defaults
      mix chatgpt.sync

      # Full sync with all methods and notifications
      mix chatgpt.sync --method all --notify

      # Update existing assistant
      PRISMATIC_ASSISTANT_ID=asst_abc123 mix chatgpt.sync
  """

  use Mix.Task

  @requirements ["app.start"]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          method: :string,
          archive: :string,
          assistant_id: :string,
          project_name: :string,
          notify: :boolean,
          dry_run: :boolean,
          verbose: :boolean,
          help: :boolean
        ],
        aliases: [
          m: :method,
          a: :archive,
          n: :notify,
          v: :verbose,
          h: :help
        ]
      )

    if Map.get(opts, :help) do
      Mix.shell().info(@moduledoc)
    else
      run_sync(opts)
    end
  end

  defp run_sync(opts) do
    method = Keyword.get(opts, :method, "auto")
    archive = Keyword.get(opts, :archive)
    assistant_id = Keyword.get(opts, :assistant_id, System.get_env("PRISMATIC_ASSISTANT_ID"))
    project_name = Keyword.get(opts, :project_name, "prismatic")
    notify = Keyword.get(opts, :notify, false)
    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("""

    #{IO.ANSI.blue()}═══ ChatGPT Project Sync ═══#{IO.ANSI.reset()}

    Method:   #{IO.ANSI.cyan()}#{method}#{IO.ANSI.reset()}
    Project:  #{IO.ANSI.cyan()}#{project_name}#{IO.ANSI.reset()}
    #{if assistant_id, do: "Assistant: #{IO.ANSI.cyan()}#{assistant_id}#{IO.ANSI.reset()}\n", else: ""}#{if dry_run, do: "Mode:     #{IO.ANSI.yellow()}DRY RUN#{IO.ANSI.reset()}\n", else: ""}
    """)

    # Build script arguments
    script_args =
      build_script_args(opts, archive, assistant_id, project_name, notify, dry_run, verbose)

    # Run the shell script
    script_path = Path.join([File.cwd!(), "scripts", "chatgpt-project-sync.sh"])

    if File.exists?(script_path) do
      {_output, exit_code} = System.cmd("bash", [script_path | script_args], into: IO.stream())

      if exit_code == 0 do
        Mix.shell().info("\n#{IO.ANSI.green()}✓ Sync completed successfully#{IO.ANSI.reset()}")

        # Record metrics
        record_sync_metrics(method, archive, assistant_id)

        :ok
      else
        Mix.shell().error("\n#{IO.ANSI.red()}✗ Sync failed#{IO.ANSI.reset()}")
        Mix.raise("ChatGPT sync failed with exit code #{exit_code}")
      end
    else
      Mix.shell().error("Script not found: #{script_path}")
      Mix.raise("chatgpt-project-sync.sh not found")
    end
  end

  defp build_script_args(opts, archive, assistant_id, project_name, notify, dry_run, verbose) do
    args = []

    args = if archive, do: args ++ ["--archive", archive], else: args
    args = if Map.get(opts, :method), do: args ++ ["--method", Map.get(opts, :method)], else: args
    args = if assistant_id, do: args ++ ["--assistant-id", assistant_id], else: args
    args = args ++ ["--project-name", project_name]
    args = if notify, do: args ++ ["--notify"], else: args
    args = if dry_run, do: args ++ ["--dry-run"], else: args
    args = if verbose, do: args ++ ["--verbose"], else: args

    args
  end

  defp record_sync_metrics(method, archive, assistant_id) do
    metrics = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      method: method,
      archive: archive,
      assistant_id: assistant_id,
      commit: get_git_commit(),
      branch: get_git_branch()
    }

    # Save to metrics file
    metrics_file = Path.join([File.cwd!(), ".claude", "metrics", "chatgpt-sync.jsonl"])
    File.mkdir_p!(Path.dirname(metrics_file))

    metrics_json = Jason.encode!(metrics)
    File.write!(metrics_file, metrics_json <> "\n", [:append])

    Mix.shell().info("Metrics recorded to #{metrics_file}")
  rescue
    _ -> :ok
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
