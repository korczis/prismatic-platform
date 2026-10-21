defmodule Mix.Tasks.Feature.Report do
  @moduledoc """
  Generates a comprehensive report for a feature.

  ## Usage

      mix feature.report --slug <slug>
      mix feature.report --all --format [text|json|markdown]

  ## Report Sections

  1. **Feature Overview**: Basic information and status
  2. **Quality Metrics**: Test coverage, warnings, performance
  3. **Implementation Details**: Files, LOC, complexity
  4. **Dependencies**: What this feature depends on
  5. **Health Status**: Current operational status

  ## Examples

      mix feature.report --slug system-health-panel
      mix feature.report --all --format markdown > FEATURES.md
      mix feature.report --slug user-dashboard --format json

  ## Output Formats

  - `text` (default): Human-readable console output
  - `markdown`: Markdown format for documentation
  - `json`: Machine-readable JSON format
  """

  use Mix.Task

  alias PrismaticCore.Utils.CompileStrict

  @shortdoc "Generates feature reports"

  @switches [
    slug: :string,
    all: :boolean,
    format: :string
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    Mix.Task.run("app.start")

    format = parse_format(Map.get(opts, :format) || "text")

    if Map.get(opts, :all) do
      generate_all_reports(format)
    else
      slug = Map.get(opts, :slug) || Mix.raise("--slug option is required")
      generate_report(slug, format)
    end
  end

  defp parse_format(format_string) when is_binary(format_string) do
    format_string_lower = String.downcase(format_string)

    case format_string_lower do
      "text" -> :text
      "json" -> :json
      "html" -> :html
      "markdown" -> :markdown
      _ -> Mix.raise("Invalid format: #{format_string}. Allowed: text, json, html, markdown")
    end
  end

  defp parse_format(format_atom) when is_atom(format_atom), do: format_atom

  defp generate_report(slug, format) do
    context = build_context(slug)
    report = collect_metrics(context)

    case format do
      :text -> print_text_report(report)
      :markdown -> print_markdown_report(report)
      :json -> print_json_report(report)
      _ -> Mix.raise("Invalid format: #{format}")
    end
  end

  defp generate_all_reports(format) do
    features = discover_features()

    if Enum.empty?(features) do
      Mix.shell().info("No features found")
      exit({:shutdown, 0})
    end

    reports =
      Enum.map(features, fn slug ->
        context = build_context(slug)
        collect_metrics(context)
      end)

    case format do
      :text -> print_summary_report(reports)
      :markdown -> print_markdown_summary(reports)
      :json -> print_json_summary(reports)
      _ -> Mix.raise("Invalid format: #{format}")
    end
  end

  defp discover_features do
    "apps/prismatic_web/lib/prismatic_web/live/*_live.ex"
    |> Path.wildcard()
    |> Enum.map(fn path ->
      path
      |> Path.basename()
      |> String.replace("_live.ex", "")
      |> String.replace("_", "-")
    end)
    |> Enum.filter(fn slug -> slug not in ["error", "page"] end)
  end

  defp build_context(slug) do
    # Convert slug to module name: "system-health-panel" -> "SystemHealthPanel"
    module_name =
      slug
      |> String.split("-")
      |> Enum.map(&String.capitalize/1)
      |> Enum.join("")

    file_name = "#{String.replace(slug, "-", "_")}_live.ex"
    test_file_name = "#{String.replace(slug, "-", "_")}_live_test.exs"

    %{
      slug: slug,
      module_name: module_name,
      file_name: file_name,
      test_file_name: test_file_name,
      liveview_path: "apps/prismatic_web/lib/prismatic_web/live/#{file_name}",
      test_path: "apps/prismatic_web/test/prismatic_web/live/#{test_file_name}",
      docs_path: "docs/features/#{slug}/README.md"
    }
  end

  defp collect_metrics(context) do
    %{
      slug: context.slug,
      module_name: context.module_name,
      created: get_creation_date(context),
      files: count_files(context),
      lines_of_code: count_lines(context),
      test_count: count_tests(context),
      test_status: check_test_status(context),
      compilation_status: check_compilation_status(context),
      docs_exist: File.exists?(context.docs_path),
      todo_status: check_todo_status(context)
    }
  end

  defp get_creation_date(context) do
    if File.exists?(context.liveview_path) do
      case File.read(context.liveview_path) do
        {:ok, content} ->
          case Regex.run(~r/Created: (.+)/, content) do
            [_, date] -> String.trim(date)
            _ -> "Unknown"
          end

        _ ->
          "Unknown"
      end
    else
      "Not created"
    end
  end

  defp count_files(context) do
    exists =
      [
        context.liveview_path,
        context.test_path,
        context.docs_path
      ]
      |> Enum.count(&File.exists?/1)

    "#{exists}/3"
  end

  defp count_lines(context) do
    paths =
      [context.liveview_path, context.test_path]
      |> Enum.filter(&File.exists?/1)

    total =
      Enum.reduce(paths, 0, fn path, acc ->
        case File.read(path) do
          {:ok, content} ->
            acc + (content |> String.split("\n") |> length())

          _ ->
            acc
        end
      end)

    total
  end

  defp count_tests(context) do
    if File.exists?(context.test_path) do
      case File.read(context.test_path) do
        {:ok, content} ->
          Regex.scan(~r/test "/, content) |> length()

        _ ->
          0
      end
    else
      0
    end
  end

  defp check_test_status(context) do
    case System.cmd("mix", ["test", context.test_path], stderr_to_stdout: true, cd: File.cwd!()) do
      {output, 0} ->
        if output =~ "0 failures" do
          :pass
        else
          :fail
        end

      _ ->
        :error
    end
  end

  # The verdict comes from `mix compile.strict` (#2141). The root
  # `mix compile --force` this replaced reached no app compiler on a warm build
  # (#2070), so it printed no warning and the report said :pass.
  defp check_compilation_status(_context) do
    case CompileStrict.run(cd: File.cwd!()) do
      {:clean, _apps} -> :pass
      {:violations, %{errors: 0, warnings: warnings}} -> {:warnings, warnings}
      _error_or_unread -> :error
    end
  end

  defp check_todo_status(context) do
    todo_pattern = ".claude/todos/**/*#{context.slug}*.md"

    case Path.wildcard(todo_pattern) do
      [] ->
        :none

      todos ->
        latest = Enum.max_by(todos, &File.stat!(&1).mtime)

        case File.read(latest) do
          {:ok, content} ->
            cond do
              content =~ "Status**: 🏗️ In Progress" -> :in_progress
              content =~ "Status**: ✅ Completed" -> :completed
              true -> :unknown
            end

          _ ->
            :unknown
        end
    end
  end

  defp print_text_report(report) do
    Mix.shell().info("📊 Feature Report: #{report.slug}")
    Mix.shell().info("══════════════════════════════════════")
    Mix.shell().info("")
    Mix.shell().info("Module:          #{report.module_name}")
    Mix.shell().info("Created:         #{report.created}")
    Mix.shell().info("Files:           #{report.files}")
    Mix.shell().info("Lines of Code:   #{report.lines_of_code}")
    Mix.shell().info("Tests:           #{report.test_count}")
    Mix.shell().info("")
    Mix.shell().info("Status:")
    Mix.shell().info("  Compilation:   #{format_status(report.compilation_status)}")
    Mix.shell().info("  Tests:         #{format_status(report.test_status)}")

    Mix.shell().info(
      "  Documentation: #{if report.docs_exist, do: "✅ Exists", else: "❌ Missing"}"
    )

    Mix.shell().info("  TODO:          #{format_todo_status(report.todo_status)}")
    Mix.shell().info("")
  end

  defp print_markdown_report(report) do
    IO.puts("""
    # Feature Report: #{report.slug}

    ## Overview

    - **Module**: `#{report.module_name}`
    - **Created**: #{report.created}
    - **Files**: #{report.files}
    - **Lines of Code**: #{report.lines_of_code}
    - **Tests**: #{report.test_count}

    ## Status

    | Check | Status |
    |-------|--------|
    | Compilation | #{format_status(report.compilation_status)} |
    | Tests | #{format_status(report.test_status)} |
    | Documentation | #{if report.docs_exist, do: "✅ Exists", else: "❌ Missing"} |
    | TODO | #{format_todo_status(report.todo_status)} |
    """)
  end

  defp print_json_report(report) do
    report
    |> Map.put(:compilation_status, format_status(report.compilation_status))
    |> Map.put(:test_status, format_status(report.test_status))
    |> Map.put(:todo_status, format_todo_status(report.todo_status))
    |> Jason.encode!(pretty: true)
    |> IO.puts()
  end

  defp print_summary_report(reports) do
    Mix.shell().info("📊 All Features Report")
    Mix.shell().info("══════════════════════════════════════")
    Mix.shell().info("")

    total_loc = Enum.sum(Enum.map(reports, & &1.lines_of_code))
    total_tests = Enum.sum(Enum.map(reports, & &1.test_count))
    passing = Enum.count(reports, fn r -> r.test_status == :pass end)

    Mix.shell().info("Summary:")
    Mix.shell().info("  Total Features:  #{length(reports)}")
    Mix.shell().info("  Total LOC:       #{total_loc}")
    Mix.shell().info("  Total Tests:     #{total_tests}")
    Mix.shell().info("  Passing:         #{passing}/#{length(reports)}")
    Mix.shell().info("")
    Mix.shell().info("Features:")

    Enum.each(reports, fn report ->
      status_icon = if report.test_status == :pass, do: "✅", else: "❌"

      Mix.shell().info(
        "  #{status_icon} #{report.slug} (#{report.test_count} tests, #{report.lines_of_code} LOC)"
      )
    end)
  end

  defp print_markdown_summary(reports) do
    total_loc = Enum.sum(Enum.map(reports, & &1.lines_of_code))
    total_tests = Enum.sum(Enum.map(reports, & &1.test_count))

    IO.puts("""
    # Features Report

    ## Summary

    - **Total Features**: #{length(reports)}
    - **Total Lines of Code**: #{total_loc}
    - **Total Tests**: #{total_tests}

    ## Features

    | Feature | Tests | LOC | Status |
    |---------|-------|-----|--------|
    """)

    Enum.each(reports, fn report ->
      status = format_status(report.test_status)
      IO.puts("| #{report.slug} | #{report.test_count} | #{report.lines_of_code} | #{status} |")
    end)
  end

  defp print_json_summary(reports) do
    summary = %{
      total_features: length(reports),
      total_loc: Enum.sum(Enum.map(reports, & &1.lines_of_code)),
      total_tests: Enum.sum(Enum.map(reports, & &1.test_count)),
      features:
        Enum.map(reports, fn report ->
          Map.merge(report, %{
            compilation_status: format_status(report.compilation_status),
            test_status: format_status(report.test_status),
            todo_status: format_todo_status(report.todo_status)
          })
        end)
    }

    summary
    |> Jason.encode!(pretty: true)
    |> IO.puts()
  end

  defp format_status(:pass), do: "✅ Pass"
  defp format_status(:fail), do: "❌ Fail"
  defp format_status(:error), do: "⚠️ Error"
  defp format_status({:warnings, count}), do: "⚠️ #{count} warnings"
  defp format_status(_), do: "❓ Unknown"

  defp format_todo_status(:none), do: "📝 No TODO"
  defp format_todo_status(:in_progress), do: "🏗️ In Progress"
  defp format_todo_status(:completed), do: "✅ Completed"
  defp format_todo_status(_), do: "❓ Unknown"
end
