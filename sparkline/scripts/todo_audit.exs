#!/usr/bin/env elixir
# Script to audit and categorize all TODOs in the codebase

defmodule TodoAuditor do
  @moduledoc """
  Finds and categorizes all TODO comments in the codebase
  """

  @critical_keywords ~w(security auth payment billing data password token critical production)
  @categories %{
    critical: "MUST fix before production",
    important: "Should fix for stability",
    enhancement: "Feature improvements",
    optimization: "Performance improvements",
    documentation: "Documentation updates",
    refactor: "Code refactoring",
    defer: "Can be deferred post-launch"
  }

  def run do
    IO.puts("\n🔍 Sparkline TODO Audit Report")
    IO.puts("=" |> String.duplicate(80))

    todos = find_todos()
    categorized = categorize_todos(todos)

    print_summary(categorized)
    generate_report(categorized)

    IO.puts("\n✅ Audit complete! Report saved to: todo_audit_report.md")
  end

  defp find_todos do
    Path.wildcard("lib/**/*.{ex,exs}")
    |> Enum.flat_map(&scan_file/1)
    |> Enum.sort_by(& &1.priority)
  end

  defp scan_file(file_path) do
    File.read!(file_path)
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.filter(fn {line, _} -> String.contains?(line, ["TODO", "FIXME", "HACK"]) end)
    |> Enum.map(fn {line, line_num} ->
      %{
        file: file_path |> Path.relative_to_cwd(),
        line: line_num,
        content: extract_todo_content(line),
        type: detect_todo_type(line),
        category: categorize_by_content(line),
        priority: calculate_priority(file_path, line)
      }
    end)
  end

  defp extract_todo_content(line) do
    line
    |> String.trim()
    |> String.replace(~r/^.*?(TODO|FIXME|HACK):?\s*/, "")
    |> String.trim()
  end

  defp detect_todo_type(line) do
    cond do
      String.contains?(line, "FIXME") -> :fixme
      String.contains?(line, "HACK") -> :hack
      String.contains?(line, "TODO") -> :todo
      true -> :unknown
    end
  end

  defp categorize_by_content(line) do
    downcased = String.downcase(line)

    cond do
      Enum.any?(@critical_keywords, &String.contains?(downcased, &1)) -> :critical
      String.contains?(downcased, "test") -> :important
      String.contains?(downcased, "performance") -> :optimization
      String.contains?(downcased, "refactor") -> :refactor
      String.contains?(downcased, "doc") -> :documentation
      String.contains?(downcased, "improve") -> :enhancement
      true -> :defer
    end
  end

  defp calculate_priority(file_path, line) do
    downcased_line = String.downcase(line)

    base = case categorize_by_content(line) do
      :critical -> 1
      :important -> 2
      :optimization -> 3
      :enhancement -> 4
      :refactor -> 5
      :documentation -> 6
      _ -> 7
    end

    # Adjust priority based on file location
    cond do
      String.contains?(file_path, "controller") -> base - 0.5
      String.contains?(file_path, "auth") -> base - 0.3
      String.contains?(file_path, "billing") -> base - 0.3
      String.contains?(file_path, "test") -> base + 1
      true -> base
    end
  end

  defp categorize_todos(todos) do
    Enum.group_by(todos, & &1.category)
  end

  defp print_summary(categorized) do
    IO.puts("\n📊 Summary by Category:")
    IO.puts("-" |> String.duplicate(80))

    @categories
    |> Enum.each(fn {category, description} ->
      todos = Map.get(categorized, category, [])
      count = length(todos)

      emoji = case category do
        :critical -> "🚨"
        :important -> "⚠️"
        :enhancement -> "✨"
        :optimization -> "⚡"
        :documentation -> "📝"
        :refactor -> "🔧"
        _ -> "📌"
      end

      IO.puts("#{emoji} #{String.upcase(to_string(category))}: #{count} items - #{description}")

      if category in [:critical, :important] && count > 0 do
        todos
        |> Enum.take(3)
        |> Enum.each(fn todo ->
          IO.puts("   → #{todo.file}:#{todo.line}")
          IO.puts("     #{String.slice(todo.content, 0, 60)}...")
        end)
      end
    end)
  end

  defp generate_report(categorized) do
    content = """
    # TODO Audit Report
    Generated: #{DateTime.utc_now() |> DateTime.to_string()}

    ## Summary
    Total TODOs found: #{categorized |> Map.values() |> List.flatten() |> length()}

    ## Critical Issues (Must fix before production)
    #{format_category_todos(Map.get(categorized, :critical, []))}

    ## Important Issues (Should fix for stability)
    #{format_category_todos(Map.get(categorized, :important, []))}

    ## Enhancements (Feature improvements)
    #{format_category_todos(Map.get(categorized, :enhancement, []))}

    ## Optimizations (Performance improvements)
    #{format_category_todos(Map.get(categorized, :optimization, []))}

    ## Refactoring (Code quality)
    #{format_category_todos(Map.get(categorized, :refactor, []))}

    ## Documentation (Docs updates)
    #{format_category_todos(Map.get(categorized, :documentation, []))}

    ## Deferred (Can wait until post-launch)
    #{format_category_todos(Map.get(categorized, :defer, []))}

    ## Action Plan

    ### Phase 1 (Before Code Freeze)
    - [ ] Fix all CRITICAL issues
    - [ ] Fix all IMPORTANT issues
    - [ ] Document deferred items

    ### Phase 2 (During Hardening)
    - [ ] Address optimization TODOs
    - [ ] Complete documentation TODOs

    ### Phase 3 (Post-Launch)
    - [ ] Plan enhancement implementations
    - [ ] Schedule refactoring work
    """

    File.write!("todo_audit_report.md", content)
  end

  defp format_category_todos([]), do: "*No items in this category*\n"
  defp format_category_todos(todos) do
    todos
    |> Enum.map(fn todo ->
      "- [ ] **#{todo.file}:#{todo.line}** (#{todo.type})\n  ```\n  #{todo.content}\n  ```"
    end)
    |> Enum.join("\n")
  end
end

# Run the audit
TodoAuditor.run()