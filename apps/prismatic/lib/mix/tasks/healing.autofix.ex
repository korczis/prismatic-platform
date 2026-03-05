defmodule Mix.Tasks.Healing.Autofix do
  @moduledoc """
  Automatically fix runtime warnings stored in the warning aggregator.

  ## Usage

      # Fix all warnings
      mix healing.autofix

      # Show suggestions only (dry-run)
      mix healing.autofix --dry-run

      # Show stored fix intentions
      mix healing.autofix --intentions

      # Clear stored fix intentions
      mix healing.autofix --clear

  ## Examples

      $ mix healing.autofix
      [AutoFixer] Batch fix complete: 5 fixed, 12 skipped, 0 errors

      $ mix healing.autofix --dry-run
      Found 17 warnings
      Fixable: 5, Requires review: 12

      $ mix healing.autofix --intentions
      Stored fix intentions:
      - add_function: UnknownModule.get_real_metrics/0
      - add_module: MissingModule
  """

  use Mix.Task
  require Logger

  @shortdoc "Auto-fix runtime warnings"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          dry_run: :boolean,
          intentions: :boolean,
          clear: :boolean,
          verbose: :boolean
        ],
        aliases: [d: :dry_run, i: :intentions, c: :clear, v: :verbose]
      )

    # Ensure application is started
    Mix.Task.run("app.start", ["--no-start"])
    Application.ensure_all_started(:prismatic)

    cond do
      Keyword.get(opts, :intentions) ->
        show_intentions()

      Keyword.get(opts, :clear) ->
        clear_intentions()

      Keyword.get(opts, :dry_run) ->
        dry_run(opts)

      true ->
        run_autofix(opts)
    end
  end

  defp run_autofix(opts) do
    verbose = Keyword.get(opts, :verbose, false)

    IO.puts(
      "\n#{IO.ANSI.cyan()}═══════════════════════════════════════════════════════════════#{IO.ANSI.reset()}"
    )

    IO.puts("#{IO.ANSI.magenta()}HEALING AUTO-FIXER#{IO.ANSI.reset()}")

    IO.puts(
      "#{IO.ANSI.cyan()}═══════════════════════════════════════════════════════════════#{IO.ANSI.reset()}\n"
    )

    case Process.whereis(Prismatic.Healing.WarningAggregator) do
      nil ->
        IO.puts("#{IO.ANSI.yellow()}Warning: WarningAggregator not running.#{IO.ANSI.reset()}")
        IO.puts("Start with: mix phx.server")
        :ok

      _pid ->
        IO.puts("#{IO.ANSI.blue()}Running auto-fix on stored warnings...#{IO.ANSI.reset()}\n")

        results = Prismatic.Healing.AutoFixer.fix_all_warnings()

        IO.puts("#{IO.ANSI.green()}RESULTS:#{IO.ANSI.reset()}")
        IO.puts("  Fixed:   #{IO.ANSI.green()}#{results.fixed}#{IO.ANSI.reset()}")
        IO.puts("  Skipped: #{IO.ANSI.yellow()}#{results.skipped}#{IO.ANSI.reset()}")
        IO.puts("  Errors:  #{IO.ANSI.red()}#{results.errors}#{IO.ANSI.reset()}")

        if verbose do
          show_intentions()
        end
    end
  end

  defp dry_run(_opts) do
    IO.puts(
      "\n#{IO.ANSI.cyan()}═══════════════════════════════════════════════════════════════#{IO.ANSI.reset()}"
    )

    IO.puts("#{IO.ANSI.magenta()}HEALING AUTO-FIXER (DRY RUN)#{IO.ANSI.reset()}")

    IO.puts(
      "#{IO.ANSI.cyan()}═══════════════════════════════════════════════════════════════#{IO.ANSI.reset()}\n"
    )

    case Process.whereis(Prismatic.Healing.WarningAggregator) do
      nil ->
        IO.puts("#{IO.ANSI.yellow()}Warning: WarningAggregator not running.#{IO.ANSI.reset()}")
        :ok

      _pid ->
        warnings = Prismatic.Healing.WarningAggregator.get_warnings(limit: 100)
        IO.puts("Found #{length(warnings)} warnings\n")

        {fixable, manual} =
          Enum.reduce(warnings, {0, 0}, fn warning, {fix, man} ->
            case Prismatic.Healing.AutoFixer.suggest_fixes(warning) do
              {:ok, suggestions} ->
                auto_fixable =
                  Enum.any?(suggestions, fn s -> Map.get(s, :auto_fixable, false) end)

                if auto_fixable, do: {fix + 1, man}, else: {fix, man + 1}

              _ ->
                {fix, man + 1}
            end
          end)

        IO.puts("#{IO.ANSI.green()}Auto-fixable:#{IO.ANSI.reset()}     #{fixable}")
        IO.puts("#{IO.ANSI.yellow()}Requires review:#{IO.ANSI.reset()}  #{manual}")

        IO.puts("\n#{IO.ANSI.blue()}Sample warnings:#{IO.ANSI.reset()}")

        warnings
        |> Enum.take(5)
        |> Enum.each(fn w ->
          msg = String.slice(to_string(Map.get(w, :message, "")), 0, 80)
          cat = Map.get(w, :category, :unknown)
          IO.puts("  [#{cat}] #{msg}...")
        end)
    end
  end

  defp show_intentions do
    IO.puts("\n#{IO.ANSI.cyan()}Stored fix intentions:#{IO.ANSI.reset()}\n")

    intentions = Prismatic.Healing.AutoFixer.get_fix_intentions()

    if Enum.empty?(intentions) do
      IO.puts("  (none)")
    else
      Enum.each(intentions, fn intention ->
        type = Map.get(intention, :type, :unknown)
        details = Map.get(intention, :details, %{})
        status = Map.get(intention, :status, :unknown)

        IO.puts(
          "  - #{IO.ANSI.yellow()}#{type}#{IO.ANSI.reset()}: #{inspect(details)} [#{status}]"
        )
      end)
    end

    IO.puts("")
  end

  defp clear_intentions do
    Prismatic.Healing.AutoFixer.clear_fix_intentions()
    IO.puts("#{IO.ANSI.green()}Fix intentions cleared.#{IO.ANSI.reset()}")
  end
end
