defmodule Mix.Tasks.Todo.Audit do
  @moduledoc """
  Audit TODO comments for ticket compliance.

  Scans the codebase for TODO comments and checks whether each has an
  associated ticket reference (e.g. PLAT-123, TODO(author), TICKET:, #123).

  ## Usage

      mix todo.audit                    # Text report
      mix todo.audit --format json      # JSON report
      mix todo.audit --paths lib/       # Custom paths
      mix todo.audit --no-parallel      # Sequential scan

  ## Exit Codes

      0 - All TODOs have ticket references
      1 - Some TODOs lack ticket references
  """

  use Mix.Task

  alias Prismatic.Todo.{Classifier, Reporter, Scanner}

  @shortdoc "Audit TODO ticket compliance"

  @switches [
    format: :string,
    paths: :string,
    parallel: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    scan_opts = build_scan_opts(opts)
    format = Keyword.get(opts, :format, "text")

    case Scanner.scan(scan_opts) do
      {:ok, raw_todos} ->
        todos = Classifier.classify_all(raw_todos)
        report = Reporter.report(todos, format: format)
        IO.puts(report)

        without_ticket = Enum.count(todos, &(not &1.has_ticket))

        if without_ticket > 0 do
          System.at_exit(fn _ -> :ok end)
          exit({:shutdown, 1})
        end

      {:error, reason} ->
        Mix.shell().error("TODO audit failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp build_scan_opts(opts) do
    scan_opts = []

    scan_opts =
      if paths = Map.get(opts, :paths) do
        Keyword.put(scan_opts, :paths, String.split(paths, ","))
      else
        scan_opts
      end

    scan_opts =
      if Map.get(opts, :parallel) == false do
        Keyword.put(scan_opts, :parallel, false)
      else
        scan_opts
      end

    scan_opts
  end
end
