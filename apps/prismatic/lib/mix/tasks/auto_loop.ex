defmodule Mix.Tasks.AutoLoop do
  @moduledoc """
  Run one iteration of the autonomous improvement loop.

  Ingests real system signals, classifies them, generates fixes using
  local LLM, reviews with a second provider, and verifies results.

  ## Usage

      mix auto_loop                    # Run one iteration
      mix auto_loop --dry-run          # Generate patches without applying
      mix auto_loop --max-issues 3     # Process up to 3 issues
      mix auto_loop --executor ollama  # Use Ollama for fix generation
      mix auto_loop --reviewer anthropic # Use Claude for review
      mix auto_loop --stats            # Show loop statistics only
  """

  @shortdoc "Run the autonomous improvement loop"

  use Mix.Task

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          dry_run: :boolean,
          max_issues: :integer,
          executor: :string,
          reviewer: :string,
          stats: :boolean,
          min_severity: :string
        ],
        aliases: [d: :dry_run, n: :max_issues, s: :stats]
      )

    if opts[:stats] do
      show_stats()
    else
      run_loop(opts)
    end
  end

  defp run_loop(opts) do
    loop_opts = [
      dry_run: Keyword.get(opts, :dry_run, false),
      max_issues: Keyword.get(opts, :max_issues, 1),
      executor_provider: parse_provider(Keyword.get(opts, :executor, "ollama")),
      reviewer_provider: parse_provider(Keyword.get(opts, :reviewer, "anthropic")),
      min_severity: parse_severity(Keyword.get(opts, :min_severity, "medium"))
    ]

    Mix.shell().info("Auto-Loop: Starting iteration...")
    Mix.shell().info("  Executor: #{loop_opts[:executor_provider]}")
    Mix.shell().info("  Reviewer: #{loop_opts[:reviewer_provider]}")
    Mix.shell().info("  Dry run:  #{loop_opts[:dry_run]}")
    Mix.shell().info("")

    case Prismatic.AutoLoop.run_once(loop_opts) do
      {:ok, result} ->
        Mix.shell().info("Auto-Loop: Completed in #{result.duration_ms}ms")
        Mix.shell().info("  Signals ingested: #{result.signals_ingested}")
        Mix.shell().info("  Issues created:   #{result.issues_created}")
        Mix.shell().info("  Patches generated: #{result.patches_generated}")
        Mix.shell().info("  Patches approved:  #{result.patches_approved}")
        Mix.shell().info("  Patches verified:  #{result.patches_verified}")
        Mix.shell().info("  Patterns learned:  #{result.patterns_learned}")

        if result.trace != [] do
          Mix.shell().info("")
          Mix.shell().info("  Trace:")

          Enum.each(result.trace, fn entry ->
            status = if entry.status == :ok, do: "OK", else: "FAIL: #{inspect(entry[:reason])}"
            Mix.shell().info("    #{entry.issue}: #{status}")
          end)
        end

      {:error, reason} ->
        Mix.shell().error("Auto-Loop: Failed — #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp show_stats do
    stats = Prismatic.AutoLoop.stats()

    Mix.shell().info("Auto-Loop Statistics")
    Mix.shell().info("  Total runs:     #{stats.runs}")
    Mix.shell().info("  Successes:      #{stats.successes}")
    Mix.shell().info("  Failures:       #{stats.failures}")
    Mix.shell().info("  Patterns known: #{stats.patterns_count}")

    if stats.patterns != [] do
      Mix.shell().info("")
      Mix.shell().info("  Learned Patterns:")

      Enum.each(stats.patterns, fn p ->
        Mix.shell().info(
          "    #{p.pattern_type} (seen #{p.times_seen}x, confidence: #{p.confidence})"
        )
      end)
    end
  end

  defp parse_provider("ollama"), do: :ollama
  defp parse_provider("llm_cpp"), do: :llm_cpp
  defp parse_provider("lm_studio"), do: :lm_studio
  defp parse_provider("anthropic"), do: :anthropic
  defp parse_provider("openai"), do: :openai
  defp parse_provider("claude"), do: :anthropic
  defp parse_provider(other), do: String.to_existing_atom(other)

  defp parse_severity("low"), do: :low
  defp parse_severity("medium"), do: :medium
  defp parse_severity("high"), do: :high
  defp parse_severity("critical"), do: :critical
  defp parse_severity(_), do: :medium
end
