defmodule Mix.Tasks.Doctrine.AstCheck do
  @moduledoc """
  AST-based doctrine enforcement.

  Parses Elixir source files and detects banned patterns using
  AST analysis instead of regex, eliminating false positives.

  ## Usage

      mix doctrine.ast_check                    # Check all lib files
      mix doctrine.ast_check --changed          # Check only staged files
      mix doctrine.ast_check --doctrine zero    # Check specific doctrine
      mix doctrine.ast_check --format json      # JSON output

  """

  use Mix.Task

  alias Mix.Tasks.Check.Doctrines.Ast.AstEnforcer
  alias Mix.Tasks.Check.Doctrines.Helpers

  @shortdoc "AST-based doctrine enforcement (ZERO/PERF/SEAL)"

  @impl Mix.Task
  @spec run(list()) :: :ok
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          changed: :boolean,
          doctrine: :string,
          format: :string,
          files: :string
        ]
      )

    doctrines =
      case opts[:doctrine] do
        nil -> [:zero, :perf, :seal]
        d -> d |> String.split(",") |> Enum.map(&String.to_existing_atom/1)
      end

    files =
      cond do
        opts[:files] ->
          opts[:files] |> String.split(",")

        opts[:changed] ->
          Helpers.staged_files() |> Helpers.lib_files_only()

        true ->
          Helpers.all_lib_files()
      end

    violations = AstEnforcer.check_files(files, doctrines: doctrines)

    format = opts[:format] || "text"

    case format do
      "json" ->
        IO.puts(Jason.encode!(%{violations: violations, count: length(violations)}))

      _ ->
        if violations == [] do
          doctrine_names = doctrines |> Enum.map(&to_string/1) |> Enum.join("+")

          Mix.shell().info(
            "AST doctrine check passed (#{length(files)} files, #{doctrine_names})"
          )
        else
          Enum.each(violations, fn v ->
            loc = "#{v.file}:#{v.line}"
            loc = if v[:column], do: "#{loc}:#{v.column}", else: loc

            Mix.shell().error("  #{String.upcase(to_string(v.doctrine))} #{loc}: #{v.message}")
          end)

          Mix.shell().error("\n#{length(violations)} AST doctrine violation(s) found")
          System.at_exit(fn _ -> exit({:shutdown, 1}) end)
        end
    end

    :ok
  end
end
