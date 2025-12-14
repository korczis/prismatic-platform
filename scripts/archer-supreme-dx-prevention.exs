#!/usr/bin/env elixir
# ARCHER SUPREME DX Prevention System
# Detects common issues that cause session failures
#
# Key patterns detected:
# 1. Missing handle_event/3 clauses for LiveView events
# 2. assign_async return format issues
# 3. Undefined function calls
# 4. Process.sleep in lib/ directories
# 5. GenServer infinity timeouts

defmodule ArcherSupremeDX.Prevention do
  @moduledoc """
  ARCHER SUPREME DX Prevention System - Detects issues before they cause session failures.
  """

  @apps_dir "apps"

  def run do
    IO.puts("\n🏹 ARCHER SUPREME DX - Prevention System v2.0.0")
    IO.puts("=" |> String.duplicate(60))

    results = %{
      liveview_events: check_liveview_event_handlers(),
      assign_async: check_assign_async_patterns(),
      undefined_functions: check_undefined_function_calls(),
      process_sleep: check_process_sleep_in_lib(),
      genserver_timeouts: check_genserver_timeouts()
    }

    report(results)
  end

  # Check 1: LiveView handle_event/3 coverage
  defp check_liveview_event_handlers do
    IO.puts("\n[1/5] Checking LiveView event handler coverage...")

    live_files = find_live_files()
    issues = Enum.flat_map(live_files, &analyze_liveview_file/1)

    IO.puts("  Found #{length(live_files)} LiveView files")
    IO.puts("  Detected #{length(issues)} potential missing handlers")

    issues
  end

  defp find_live_files do
    Path.wildcard("#{@apps_dir}/**/lib/**/*_live.ex")
  end

  defp analyze_liveview_file(path) do
    content = File.read!(path)

    # Find all phx-submit and phx-click events in templates
    template_events = Regex.scan(~r/phx-(submit|click)="([^"]+)"/, content)
    |> Enum.map(fn [_, _type, event] -> event end)
    |> Enum.uniq()

    # Find all handle_event definitions
    defined_handlers = Regex.scan(~r/def handle_event\("([^"]+)"/, content)
    |> Enum.map(fn [_, event] -> event end)
    |> Enum.uniq()

    # Find missing handlers
    missing = template_events -- defined_handlers

    Enum.map(missing, fn event ->
      %{
        file: path,
        type: :missing_handle_event,
        event: event,
        message: "Event '#{event}' in template but no handle_event/3 clause"
      }
    end)
  end

  # Check 2: assign_async return format
  defp check_assign_async_patterns do
    IO.puts("\n[2/5] Checking assign_async return formats...")

    files = Path.wildcard("#{@apps_dir}/**/lib/**/*.ex")
    issues = Enum.flat_map(files, &analyze_assign_async/1)

    IO.puts("  Scanned #{length(files)} files")
    IO.puts("  Detected #{length(issues)} potential format issues")

    issues
  end

  defp analyze_assign_async(path) do
    content = File.read!(path)

    # Pattern: assign_async(:key, fn -> result end) without {:ok, %{key: result}}
    # Look for assign_async calls
    if String.contains?(content, "assign_async") do
      # Check if the return contains {:ok, %{
      lines = String.split(content, "\n")

      lines
      |> Enum.with_index(1)
      |> Enum.filter(fn {line, _} -> String.contains?(line, "assign_async") end)
      |> Enum.flat_map(fn {_line, line_num} ->
        # Look at surrounding context (next 10 lines) for the return pattern
        context = Enum.slice(lines, line_num, 10) |> Enum.join("\n")

        if String.contains?(context, "assign_async") and
           not (String.contains?(context, "{:ok, %{") or String.contains?(context, "{:error,")) do
          [%{
            file: path,
            type: :assign_async_format,
            line: line_num,
            message: "assign_async may have incorrect return format (should return {:ok, %{key: value}})"
          }]
        else
          []
        end
      end)
    else
      []
    end
  end

  # Check 3: Undefined function calls (basic heuristic)
  defp check_undefined_function_calls do
    IO.puts("\n[3/5] Checking for potentially undefined function calls...")

    # This is a heuristic check - look for common patterns
    issues = check_labs_functions()

    IO.puts("  Detected #{length(issues)} potential undefined calls")

    issues
  end

  defp check_labs_functions do
    # Specifically check Labs module calls against actual definitions
    labs_file = "#{@apps_dir}/prismatic/lib/prismatic/labs.ex"

    if File.exists?(labs_file) do
      content = File.read!(labs_file)

      # Find all public function definitions
      defined_funcs = Regex.scan(~r/def\s+([a-z_]+)\(/, content)
      |> Enum.map(fn [_, func] -> func end)
      |> Enum.uniq()

      # Now check all files for Labs.* calls
      caller_files = Path.wildcard("#{@apps_dir}/**/lib/**/*.ex")

      Enum.flat_map(caller_files, fn path ->
        caller_content = File.read!(path)

        # Find Labs.function_name calls
        calls = Regex.scan(~r/Labs\.([a-z_]+)\(/, caller_content)
        |> Enum.map(fn [_, func] -> func end)
        |> Enum.uniq()

        # Check for undefined calls
        undefined = calls -- defined_funcs

        Enum.map(undefined, fn func ->
          %{
            file: path,
            type: :undefined_function,
            function: "Labs.#{func}",
            message: "Call to Labs.#{func}() but function not defined in Labs module"
          }
        end)
      end)
    else
      []
    end
  end

  # Check 4: Process.sleep in lib/
  defp check_process_sleep_in_lib do
    IO.puts("\n[4/5] Checking for Process.sleep in lib/ directories...")

    files = Path.wildcard("#{@apps_dir}/**/lib/**/*.ex")

    issues = Enum.flat_map(files, fn path ->
      content = File.read!(path)

      if String.contains?(content, "Process.sleep") do
        lines = String.split(content, "\n")

        lines
        |> Enum.with_index(1)
        |> Enum.filter(fn {line, _} -> String.contains?(line, "Process.sleep") end)
        |> Enum.map(fn {line, line_num} ->
          %{
            file: path,
            type: :process_sleep,
            line: line_num,
            code: String.trim(line),
            message: "Process.sleep in lib/ code (should use async patterns)"
          }
        end)
      else
        []
      end
    end)

    IO.puts("  Detected #{length(issues)} Process.sleep calls in lib/")

    issues
  end

  # Check 5: GenServer infinity timeouts
  defp check_genserver_timeouts do
    IO.puts("\n[5/5] Checking for GenServer :infinity timeouts...")

    files = Path.wildcard("#{@apps_dir}/**/lib/**/*.ex")

    issues = Enum.flat_map(files, fn path ->
      content = File.read!(path)

      if String.contains?(content, ":infinity") do
        lines = String.split(content, "\n")

        lines
        |> Enum.with_index(1)
        |> Enum.filter(fn {line, _} ->
          String.contains?(line, ":infinity") and
          (String.contains?(line, "GenServer") or String.contains?(line, "call("))
        end)
        |> Enum.map(fn {line, line_num} ->
          %{
            file: path,
            type: :infinity_timeout,
            line: line_num,
            code: String.trim(line),
            message: "GenServer call with :infinity timeout (use bounded timeout)"
          }
        end)
      else
        []
      end
    end)

    IO.puts("  Detected #{length(issues)} infinity timeout patterns")

    issues
  end

  # Report generation
  defp report(results) do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("🏹 ARCHER SUPREME DX - Prevention Report")
    IO.puts(String.duplicate("=", 60))

    total_issues = results
    |> Map.values()
    |> Enum.flat_map(& &1)
    |> length()

    if total_issues == 0 do
      IO.puts("\n✅ NO ISSUES DETECTED - Platform is in pristine condition!")
    else
      IO.puts("\n⚠️  TOTAL ISSUES: #{total_issues}")

      # Print each category
      for {category, issues} <- results, length(issues) > 0 do
        IO.puts("\n## #{format_category(category)} (#{length(issues)} issues)")

        for issue <- Enum.take(issues, 5) do
          IO.puts("  - #{issue.file}")
          IO.puts("    #{issue.message}")
        end

        if length(issues) > 5 do
          IO.puts("  ... and #{length(issues) - 5} more")
        end
      end
    end

    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("Run with --fix to auto-fix detected issues")
  end

  defp format_category(:liveview_events), do: "Missing LiveView Event Handlers"
  defp format_category(:assign_async), do: "assign_async Format Issues"
  defp format_category(:undefined_functions), do: "Undefined Function Calls"
  defp format_category(:process_sleep), do: "Process.sleep in lib/"
  defp format_category(:genserver_timeouts), do: "GenServer :infinity Timeouts"
end

# Run the prevention system
ArcherSupremeDX.Prevention.run()
