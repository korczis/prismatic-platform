defmodule Mix.Tasks.Todo.Analyze do
  @moduledoc """
  Advanced TODO analysis for sustained excellence framework.

  Categorizes TODOs by feature opportunity and quality impact
  to enable TODO-to-Feature development pipeline.

  ## Usage

      mix todo.analyze
      mix todo.analyze --format json
      mix todo.analyze --priority high
      mix todo.analyze --export roadmap.md

  ## Categories

  - Quality Enhancement: TODOs that improve platform quality
  - Performance: TODOs related to performance optimization
  - Documentation: TODOs for better documentation
  - Testing: TODOs for improved test coverage
  - Refactoring: TODOs for code structure improvements
  - Features: TODOs that represent new capabilities

  ## Sustained Excellence Integration

  Part of ARCHER SUPREME framework to convert technical debt
  into feature development opportunities.
  """

  use Mix.Task

  @shortdoc "Analyze TODOs for feature development opportunities"

  @switches [
    format: :string,
    priority: :string,
    export: :string,
    verbose: :boolean,
    stats: :boolean
  ]

  def run(args) do
    {opts, _} = OptionParser.parse!(args, switches: @switches)

    format = Keyword.get(opts, :format, "table")
    priority = Keyword.get(opts, :priority, "all")
    export_file = Keyword.get(opts, :export)
    verbose = Keyword.get(opts, :verbose, false)
    stats = Keyword.get(opts, :stats, true)

    Mix.shell().info("🔍 ARCHER SUPREME TODO Analysis")
    Mix.shell().info("=" |> String.duplicate(50))

    # Scan for TODOs
    todos = scan_todos()
    categorized = categorize_todos(todos)
    prioritized = prioritize_todos(categorized)

    # Filter by priority if specified
    filtered = filter_by_priority(prioritized, priority)

    # Display results
    case format do
      "json" -> display_json(filtered)
      "markdown" -> display_markdown(filtered)
      "roadmap" -> display_roadmap(filtered)
      _ -> display_table(filtered, verbose)
    end

    # Show statistics
    if stats, do: display_statistics(prioritized)

    # Export if requested
    if export_file, do: export_results(filtered, export_file, format)

    Mix.shell().info("")
    Mix.shell().info("✅ TODO analysis complete")
  end

  defp scan_todos do
    Mix.shell().info("📂 Scanning codebase for TODOs...")

    # Find all Elixir files
    {file_list, 0} = System.cmd("find", ["apps", "-name", "*.ex", "-o", "-name", "*.exs"])

    files = String.split(file_list, "\n", trim: true)

    # Search for TODOs in each file
    todos = Enum.flat_map(files, fn file ->
      scan_file_todos(file)
    end)

    Mix.shell().info("📊 Found #{length(todos)} TODOs across #{length(files)} files")
    todos
  end

  defp scan_file_todos(file) do
    try do
      content = File.read!(file)
      lines = String.split(content, "\n")

      lines
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {line, line_num} ->
        case extract_todo(line) do
          nil -> []
          todo_text ->
            [%{
              file: file,
              line: line_num,
              text: String.trim(todo_text),
              context: get_context(lines, line_num),
              raw_line: String.trim(line)
            }]
        end
      end)
    rescue
      _ -> []  # Skip files that can't be read
    end
  end

  defp extract_todo(line) do
    cond do
      # Standard TODO comments
      String.contains?(line, "TODO") ->
        case Regex.run(~r/TODO[:\(]?\s*(.+)/, line) do
          [_, todo] -> todo
          nil -> nil
        end

      # FIXME comments
      String.contains?(line, "FIXME") ->
        case Regex.run(~r/FIXME[:\(]?\s*(.+)/, line) do
          [_, todo] -> "FIXME: #{todo}"
          nil -> nil
        end

      # XXX comments
      String.contains?(line, "XXX") ->
        case Regex.run(~r/XXX[:\(]?\s*(.+)/, line) do
          [_, todo] -> "XXX: #{todo}"
          nil -> nil
        end

      true -> nil
    end
  end

  defp get_context(lines, line_num) do
    # Get surrounding context (2 lines before, 2 lines after)
    start_idx = max(0, line_num - 3)
    end_idx = min(length(lines) - 1, line_num + 1)

    lines
    |> Enum.slice(start_idx, end_idx - start_idx + 1)
    |> Enum.join("\n")
  end

  defp categorize_todos(todos) do
    Mix.shell().info("📊 Categorizing TODOs by feature opportunity...")

    Enum.map(todos, fn todo ->
      category = determine_category(todo)
      feature_opportunity = determine_feature_opportunity(todo, category)
      quality_impact = determine_quality_impact(todo, category)

      Map.merge(todo, %{
        category: category,
        feature_opportunity: feature_opportunity,
        quality_impact: quality_impact
      })
    end)
  end

  defp determine_category(todo) do
    text = String.downcase(todo.text)
    file = String.downcase(todo.file)

    cond do
      # Testing category
      String.contains?(text, "test") or String.contains?(file, "test") ->
        :testing

      # Performance category
      Enum.any?(["performance", "optimize", "speed", "cache", "slow"], &String.contains?(text, &1)) ->
        :performance

      # Documentation category
      Enum.any?(["doc", "comment", "explain", "document"], &String.contains?(text, &1)) ->
        :documentation

      # Quality/Refactoring category
      Enum.any?(["refactor", "clean", "improve", "quality", "structure"], &String.contains?(text, &1)) ->
        :refactoring

      # Error handling category
      Enum.any?(["error", "exception", "handle", "validation"], &String.contains?(text, &1)) ->
        :error_handling

      # Configuration/Setup category
      Enum.any?(["config", "setup", "configure", "environment"], &String.contains?(text, &1)) ->
        :configuration

      # Security category
      Enum.any?(["security", "auth", "permission", "safe"], &String.contains?(text, &1)) ->
        :security

      # Feature category (new functionality)
      Enum.any?(["add", "implement", "feature", "support", "enable"], &String.contains?(text, &1)) ->
        :feature

      # Default to refactoring
      true ->
        :refactoring
    end
  end

  defp determine_feature_opportunity(todo, category) do
    case category do
      :testing ->
        "Enhanced Testing Framework - Better test coverage and reliability"

      :performance ->
        "Performance Optimization Suite - Faster platform operations"

      :documentation ->
        "Documentation Enhancement - Better developer experience"

      :refactoring ->
        "Code Quality Improvement - Better maintainability"

      :error_handling ->
        "Robust Error Handling - Better platform reliability"

      :configuration ->
        "Configuration Management - Better platform flexibility"

      :security ->
        "Security Enhancement - Better platform safety"

      :feature ->
        "New Platform Capability - Extended functionality"

      _ ->
        "Platform Enhancement - General improvement"
    end
  end

  defp determine_quality_impact(todo, category) do
    case category do
      :testing -> :high        # Testing directly improves quality metrics
      :performance -> :medium  # Performance indirectly affects quality
      :documentation -> :low   # Documentation important but not scored
      :refactoring -> :high    # Refactoring directly improves code quality
      :error_handling -> :high # Error handling improves reliability
      :configuration -> :low   # Config changes usually don't affect quality
      :security -> :medium     # Security important but indirect quality impact
      :feature -> :medium      # New features can help or hurt quality
      _ -> :low
    end
  end

  defp prioritize_todos(categorized) do
    Mix.shell().info("🎯 Prioritizing by quality impact...")

    # Sort by quality impact, then by category importance
    Enum.sort(categorized, fn a, b ->
      impact_score(a.quality_impact) > impact_score(b.quality_impact) or
      (impact_score(a.quality_impact) == impact_score(b.quality_impact) and
       category_priority(a.category) > category_priority(b.category))
    end)
  end

  defp impact_score(:high), do: 3
  defp impact_score(:medium), do: 2
  defp impact_score(:low), do: 1

  defp category_priority(:testing), do: 5
  defp category_priority(:refactoring), do: 4
  defp category_priority(:error_handling), do: 3
  defp category_priority(:performance), do: 2
  defp category_priority(:security), do: 2
  defp category_priority(:feature), do: 1
  defp category_priority(:documentation), do: 1
  defp category_priority(:configuration), do: 0
  defp category_priority(_), do: 0

  defp filter_by_priority(todos, "all"), do: todos
  defp filter_by_priority(todos, "high"), do: Enum.filter(todos, &(&1.quality_impact == :high))
  defp filter_by_priority(todos, "medium"), do: Enum.filter(todos, &(&1.quality_impact == :medium))
  defp filter_by_priority(todos, "low"), do: Enum.filter(todos, &(&1.quality_impact == :low))

  defp display_table(todos, verbose) do
    Mix.shell().info("")
    Mix.shell().info("📋 TODO Feature Opportunities")
    Mix.shell().info("-" |> String.duplicate(80))

    # Group by category
    grouped = Enum.group_by(todos, & &1.category)

    Enum.each(grouped, fn {category, category_todos} ->
      Mix.shell().info("")
      Mix.shell().info("#{category_icon(category)} #{String.upcase(to_string(category))} (#{length(category_todos)} items)")
      Mix.shell().info("-" |> String.duplicate(40))

      Enum.take(category_todos, 5)  # Show top 5 per category
      |> Enum.each(fn todo ->
        impact = impact_icon(todo.quality_impact)
        file_short = Path.relative_to(todo.file, "apps")

        Mix.shell().info("  #{impact} #{file_short}:#{todo.line}")
        Mix.shell().info("     #{String.slice(todo.text, 0, 70)}...")

        if verbose do
          Mix.shell().info("     Feature: #{todo.feature_opportunity}")
        end

        Mix.shell().info("")
      end)

      if length(category_todos) > 5 do
        Mix.shell().info("     ... and #{length(category_todos) - 5} more")
        Mix.shell().info("")
      end
    end)
  end

  defp display_statistics(todos) do
    Mix.shell().info("")
    Mix.shell().info("📊 TODO Statistics")
    Mix.shell().info("-" |> String.duplicate(30))

    # Category breakdown
    category_counts = Enum.frequencies_by(todos, & &1.category)

    Mix.shell().info("By Category:")
    Enum.each(category_counts, fn {category, count} ->
      percentage = round(count / length(todos) * 100)
      Mix.shell().info("  #{category_icon(category)} #{String.pad_trailing(to_string(category), 15)} #{count} (#{percentage}%)")
    end)

    Mix.shell().info("")

    # Quality impact breakdown
    impact_counts = Enum.frequencies_by(todos, & &1.quality_impact)

    Mix.shell().info("By Quality Impact:")
    Enum.each(impact_counts, fn {impact, count} ->
      percentage = round(count / length(todos) * 100)
      Mix.shell().info("  #{impact_icon(impact)} #{String.pad_trailing(to_string(impact), 10)} #{count} (#{percentage}%)")
    end)

    Mix.shell().info("")
    Mix.shell().info("🎯 High Impact TODOs: #{Map.get(impact_counts, :high, 0)} (immediate feature opportunities)")
    Mix.shell().info("⚡ Quick Wins Available: #{Map.get(category_counts, :documentation, 0) + Map.get(category_counts, :configuration, 0)}")
  end

  defp display_roadmap(todos) do
    Mix.shell().info("")
    Mix.shell().info("🗺️  TODO-to-Feature Development Roadmap")
    Mix.shell().info("=" |> String.duplicate(50))

    # Group by category and prioritize
    grouped = Enum.group_by(todos, & &1.category)

    priority_order = [:testing, :refactoring, :error_handling, :performance,
                     :security, :feature, :documentation, :configuration]

    Enum.each(priority_order, fn category ->
      category_todos = Map.get(grouped, category, [])

      if category_todos != [] do
        high_impact = Enum.filter(category_todos, &(&1.quality_impact == :high))

        Mix.shell().info("")
        Mix.shell().info("## #{category_icon(category)} #{String.upcase(to_string(category))} FEATURES")
        Mix.shell().info("")
        Mix.shell().info("**Feature Opportunity**: #{hd(category_todos).feature_opportunity}")
        Mix.shell().info("**Total TODOs**: #{length(category_todos)}")
        Mix.shell().info("**High Impact**: #{length(high_impact)}")
        Mix.shell().info("**Estimated Quality Improvement**: #{estimate_quality_improvement(category_todos)}")
        Mix.shell().info("")

        if high_impact != [] do
          Mix.shell().info("**Priority Items:**")
          Enum.take(high_impact, 3)
          |> Enum.each(fn todo ->
            file_short = Path.relative_to(todo.file, "apps")
            Mix.shell().info("- `#{file_short}:#{todo.line}` - #{String.slice(todo.text, 0, 50)}...")
          end)
          Mix.shell().info("")
        end
      end
    end)

    Mix.shell().info("")
    Mix.shell().info("---")
    Mix.shell().info("*Generated by ARCHER SUPREME Sustained Excellence Framework*")
  end

  defp estimate_quality_improvement(todos) do
    high_count = Enum.count(todos, &(&1.quality_impact == :high))
    medium_count = Enum.count(todos, &(&1.quality_impact == :medium))

    # Rough estimation of quality point improvement
    improvement = high_count * 3 + medium_count * 1

    cond do
      improvement >= 20 -> "Major (+10-15 quality points)"
      improvement >= 10 -> "Moderate (+5-10 quality points)"
      improvement >= 5 -> "Minor (+2-5 quality points)"
      true -> "Minimal (+1-2 quality points)"
    end
  end

  defp export_results(todos, file, format) do
    Mix.shell().info("💾 Exporting to #{file}...")

    content = case format do
      "json" -> Jason.encode!(todos, pretty: true)
      "markdown" -> generate_markdown_export(todos)
      "roadmap" -> generate_roadmap_export(todos)
      _ -> generate_csv_export(todos)
    end

    File.write!(file, content)
    Mix.shell().info("✅ Exported #{length(todos)} TODOs to #{file}")
  end

  defp generate_markdown_export(todos) do
    """
    # TODO(PLAT-1000): Analysis Report [priority:medium]

    Generated: #{DateTime.utc_now()}
    Total TODOs: #{length(todos)}

    ## Summary by Category

    #{todos |> Enum.group_by(& &1.category) |> Enum.map(fn {cat, items} ->
      "- **#{cat}**: #{length(items)} items"
    end) |> Enum.join("\n")}

    ## Detailed Breakdown

    #{Enum.map(todos, fn todo ->
      """
      ### #{Path.relative_to(todo.file, "apps")}:#{todo.line}

      **Category**: #{todo.category}
      **Quality Impact**: #{todo.quality_impact}
      **Feature Opportunity**: #{todo.feature_opportunity}

      **TODO**: #{todo.text}

      ```elixir
      #{todo.raw_line}
      ```
      """
    end) |> Enum.join("\n")}
    """
  end

  # Helper functions for display formatting
  defp category_icon(:testing), do: "🧪"
  defp category_icon(:performance), do: "⚡"
  defp category_icon(:documentation), do: "📚"
  defp category_icon(:refactoring), do: "🔧"
  defp category_icon(:error_handling), do: "🛡️"
  defp category_icon(:configuration), do: "⚙️"
  defp category_icon(:security), do: "🔒"
  defp category_icon(:feature), do: "✨"
  defp category_icon(_), do: "📝"

  defp impact_icon(:high), do: "🔥"
  defp impact_icon(:medium), do: "⚡"
  defp impact_icon(:low), do: "📌"

  defp generate_roadmap_export(todos) do
    """
    # TODO-to-Feature Development Roadmap

    Generated: #{DateTime.utc_now()}
    Total TODOs: #{length(todos)}

    ## Executive Summary

    This roadmap converts #{length(todos)} technical debt items into structured feature development opportunities following ARCHER SUPREME framework.

    #{todos |> Enum.group_by(& &1.category) |> Enum.map(fn {category, items} ->
      high_impact = Enum.count(items, &(&1.quality_impact == :high))
      """
      ### #{category_icon(category)} #{String.upcase(to_string(category))} INITIATIVE

      **Feature Opportunity**: #{hd(items).feature_opportunity}
      **Total Items**: #{length(items)}
      **High Impact Items**: #{high_impact}
      **Estimated Quality Improvement**: #{estimate_quality_improvement(items)}

      **Priority Implementation Plan**:
      #{items |> Enum.filter(&(&1.quality_impact == :high)) |> Enum.take(5) |> Enum.with_index(1) |> Enum.map(fn {todo, idx} ->
        file_short = Path.relative_to(todo.file, "apps")
        "#{idx}. `#{file_short}:#{todo.line}` - #{String.slice(todo.text, 0, 60)}..."
      end) |> Enum.join("\n")}

      **Business Value**: Addresses #{length(items)} technical debt items with immediate quality impact.
      **Implementation Timeline**: #{estimate_timeline(items)}

      ---
      """
    end) |> Enum.join("\n")}

    ## Implementation Guidelines

    1. **Quality-First Approach**: Focus on high-impact items first
    2. **Sustained Excellence**: Convert each TODO into a feature opportunity
    3. **ARCHER SUPREME Compliance**: Follow NO MERCY, NO DOUBTS doctrine
    4. **Testing Required**: 100% test coverage for all implementations
    5. **Documentation**: Complete feature documentation required

    ---
    *Generated by ARCHER SUPREME Sustained Excellence Framework v2.0*
    """
  end

  defp generate_csv_export(todos) do
    header = "File,Line,Category,Priority,Impact,Description,Feature Opportunity"

    rows = Enum.map(todos, fn todo ->
      file_short = Path.relative_to(todo.file, "apps")
      escaped_text = String.replace(todo.text, "\"", "\"\"")
      escaped_opportunity = String.replace(todo.feature_opportunity, "\"", "\"\"")

      "\"#{file_short}\",#{todo.line},\"#{todo.category}\",#{category_priority(todo.category)},\"#{todo.quality_impact}\",\"#{escaped_text}\",\"#{escaped_opportunity}\""
    end)

    [header | rows] |> Enum.join("\n")
  end

  defp display_json(todos) do
    output = %{
      generated_at: DateTime.utc_now(),
      platform: "Prismatic Platform",
      framework: "ARCHER SUPREME",
      total_todos: length(todos),
      categories: todos |> Enum.group_by(& &1.category) |> Enum.map(fn {cat, items} ->
        %{
          name: cat,
          count: length(items),
          feature_opportunity: hd(items).feature_opportunity,
          high_impact_count: Enum.count(items, &(&1.quality_impact == :high)),
          quality_improvement: estimate_quality_improvement(items)
        }
      end),
      todos: Enum.map(todos, fn todo ->
        %{
          file: Path.relative_to(todo.file, "apps"),
          line: todo.line,
          text: todo.text,
          category: todo.category,
          quality_impact: todo.quality_impact,
          feature_opportunity: todo.feature_opportunity,
          priority_score: category_priority(todo.category) + impact_score(todo.quality_impact)
        }
      end)
    }

    Mix.shell().info(Jason.encode!(output, pretty: true))
  end

  defp display_markdown(todos) do
    output = generate_markdown_export(todos)
    Mix.shell().info(output)
  end

  defp estimate_timeline(todos) do
    high_count = Enum.count(todos, &(&1.quality_impact == :high))
    medium_count = Enum.count(todos, &(&1.quality_impact == :medium))
    total_effort = high_count * 3 + medium_count * 2 + (length(todos) - high_count - medium_count)

    cond do
      total_effort <= 5 -> "1-2 sprints"
      total_effort <= 15 -> "3-5 sprints"
      total_effort <= 30 -> "6-10 sprints"
      true -> "Epic initiative (10+ sprints)"
    end
  end
end
