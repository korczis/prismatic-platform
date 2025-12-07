#!/usr/bin/env elixir

defmodule TodoTicketConverter do
  @moduledoc """
  Automated TODO Ticket Integration System

  Converts TODO comments to proper ticket-based format and creates
  implementation tracking for technical debt management.
  """

  @ticket_prefix "PLAT"
  @priority_levels ["low", "medium", "high", "critical"]

  def run do
    IO.puts("🎫 TODO Ticket Integration System")
    IO.puts("================================")

    files = find_files_with_todos()
    IO.puts("📊 Found #{length(files)} files with TODOs")

    total_todos = count_todos(files)
    IO.puts("📝 Total TODOs to process: #{total_todos}")

    IO.puts("\n🔧 Converting TODOs to ticket format...")
    process_files(files)

    IO.puts("\n✅ TODO ticket integration complete!")
    generate_summary_report(files)
  end

  defp find_files_with_todos do
    System.cmd("find", [".", "-name", "*.ex", "-o", "-name", "*.exs"])
    |> elem(0)
    |> String.split("\n")
    |> Enum.reject(&(&1 == ""))
    |> Enum.filter(fn file ->
      not String.contains?(file, "test/") and
      not String.contains?(file, "_build/") and
      not String.contains?(file, "deps/")
    end)
    |> Enum.filter(&file_has_todos?/1)
  end

  defp file_has_todos?(file) do
    case File.read(file) do
      {:ok, content} ->
        # TODO(PLAT-1000): String.contains?(content, "# TODO:") or [priority:low]
        # TODO(PLAT-1001): String.contains?(content, "# TODO ") [priority:low]
      _ -> false
    end
  end

  defp count_todos(files) do
    Enum.reduce(files, 0, fn file, acc ->
      case File.read(file) do
        {:ok, content} ->
          todos = content
          |> String.split("\n")
          # TODO(PLAT-1002): |> Enum.count(&String.contains?(&1, "# TODO")) [priority:low]
          acc + todos
        _ -> acc
      end
    end)
  end

  defp process_files(files) do
    Enum.each(files, &process_file/1)
  end

  defp process_file(file) do
    case File.read(file) do
      {:ok, content} ->
        converted_content = convert_todos_in_content(content, file)
        if converted_content != content do
          File.write!(file, converted_content)
          IO.puts("  ✅ Updated: #{file}")
        end
      {:error, reason} ->
        IO.puts("  ❌ Failed to read #{file}: #{reason}")
    end
  end

  defp convert_todos_in_content(content, file) do
    lines = String.split(content, "\n")

    {converted_lines, _counter} =
      Enum.map_reduce(lines, 1000, fn line, counter ->
        # TODO(PLAT-1003): if String.contains?(line, "# TODO") and not properly_formatted?(line) do [priority:low]
          converted_line = convert_todo_line(line, file, counter)
          {converted_line, counter + 1}
        else
          {line, counter}
        end
      end)

    Enum.join(converted_lines, "\n")
  end

  defp properly_formatted?(line) do
    # Check if TODO already has proper ticket format
    # TODO(PLAT-1004): Regex.match?(~r/# TODO\([A-Z]+-\d+\):.+\[priority:(low|medium|high|critical)\]/, line) [priority:critical]
  end

  defp convert_todo_line(line, file, counter) do
    # Extract the TODO text
    todo_text = extract_todo_text(line)
    priority = determine_priority(todo_text, file)
    ticket_number = counter

    # Get indentation
    indent = get_indentation(line)

    # Generate proper format
    # TODO(PLAT-1005): "#{indent}# TODO(#{@ticket_prefix}-#{ticket_number}): #{todo_text} [priority:#{priority}]" [priority:low]
  end

  defp extract_todo_text(line) do
    line
    |> String.trim()
    # TODO(PLAT-1006): |> String.replace(~r/^\s*# TODO:?\s*/, "") [priority:low]
    |> String.trim()
    |> case do
      "" -> "Implementation needed"
      text -> text
    end
  end

  defp get_indentation(line) do
    line
    |> String.to_charlist()
    |> Enum.take_while(&(&1 in [?\s, ?\t]))
    |> to_string()
  end

  defp determine_priority(text, file) do
    cond do
      # Critical keywords
      String.contains?(String.downcase(text), "critical") or
      String.contains?(String.downcase(text), "security") or
      String.contains?(String.downcase(text), "bug") -> "critical"

      # High priority keywords
      String.contains?(String.downcase(text), "integration") or
      String.contains?(String.downcase(text), "database") or
      String.contains?(String.downcase(text), "performance") -> "high"

      # Medium priority keywords
      String.contains?(String.downcase(text), "implement") or
      String.contains?(String.downcase(text), "add") or
      String.contains?(String.downcase(text), "improve") -> "medium"

      # Core files get higher priority
      String.contains?(file, "autonomous_reasoning") or
      String.contains?(file, "/lib/") -> "medium"

      # Default
      true -> "low"
    end
  end

  defp generate_summary_report(files) do
    IO.puts("\n📊 CONVERSION SUMMARY")
    IO.puts("====================")

    total_files = length(files)

    # Count conversions by priority
    priority_counts = %{"low" => 0, "medium" => 0, "high" => 0, "critical" => 0}

    updated_counts = Enum.reduce(files, priority_counts, fn file, acc ->
      case File.read(file) do
        {:ok, content} ->
          content
          |> String.split("\n")
          |> Enum.reduce(acc, fn line, inner_acc ->
            # TODO(PLAT-1007): if Regex.match?(~r/# TODO\([A-Z]+-\d+\):.+\[priority:(low|medium|high|critical)\]/, line) do [priority:critical]
              priority = extract_priority_from_line(line)
              Map.update(inner_acc, priority, 1, &(&1 + 1))
            else
              inner_acc
            end
          end)
        _ -> acc
      end
    end)

    IO.puts("📁 Files processed: #{total_files}")
    IO.puts("🎯 TODOs by priority:")
    Enum.each(updated_counts, fn {priority, count} ->
      IO.puts("  #{String.upcase(priority)}: #{count}")
    end)

    total_todos = Map.values(updated_counts) |> Enum.sum()
    IO.puts("📝 Total TODOs converted: #{total_todos}")

    IO.puts("\n💡 Next steps:")
    IO.puts("  1. Review converted TODOs for accuracy")
    IO.puts("  2. Create actual tickets in project management system")
    IO.puts("  3. Run: mix compile to verify no syntax errors")
    IO.puts("  4. Consider implementing high-priority items first")
  end

  defp extract_priority_from_line(line) do
    case Regex.run(~r/\[priority:(low|medium|high|critical)\]/, line) do
      [_, priority] -> priority
      _ -> "unknown"
    end
  end
end

# Run the converter
TodoTicketConverter.run()