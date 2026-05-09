# NMND:EXEMPT - Contains TODO/FIXME/HACK/XXX pattern strings for detection (scanner tool)
# TACH:EXEMPT - Infrastructure mix task
# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: TODO scan mix task reports findings via stdout (CLI is its only UI).
#
defmodule Mix.Tasks.Todo.Scan do
  @moduledoc """
  Scan codebase for TODO, FIXME, HACK, and other markers.

  Finds and categorizes code annotations across the codebase,
  providing insights into technical debt and pending work.

  ## Usage

      mix todo.scan              # Scan all markers
      mix todo.scan --type TODO  # Only TODO markers
      mix todo.scan --author korczis  # By author
      mix todo.scan --priority high   # By priority
      mix todo.scan --json       # JSON output
      mix todo.scan --stats      # Statistics only

  ## Marker Types

  - **TODO**: Pending work items
  - **FIXME**: Known bugs to fix
  - **HACK**: Temporary workarounds
  - **XXX**: Dangerous or problematic code
  - **NOTE**: Important information
  - **OPTIMIZE**: Performance improvements needed
  - **REVIEW**: Needs code review

  ## Priority Detection

  Markers with (P1), (HIGH), (URGENT) etc. are flagged as high priority.
  """

  use Mix.Task

  @shortdoc "Scan codebase for TODO markers"

  @switches [
    type: :string,
    author: :string,
    priority: :string,
    json: :boolean,
    stats: :boolean,
    verbose: :boolean,
    limit: :integer
  ]

  @marker_types ~w(TODO FIXME HACK XXX NOTE OPTIMIZE REVIEW BUG DEPRECATED)
  @priority_markers ~w(P0 P1 P2 HIGH URGENT CRITICAL IMPORTANT)

  @doc "Scan codebase for TODO/FIXME/HACK/XXX/NOTE markers and report counts; --json for machine-readable output."
  @impl Mix.Task
  @spec run(OptionParser.argv()) :: :ok
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    unless Map.get(opts, :json) do
      IO.puts("")
      IO.puts("\e[1;35m📝 TODO SCANNER\e[0m")
      IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")
      IO.puts("")
    end

    start_time = System.monotonic_time(:millisecond)

    todos = scan_codebase(opts)
    filtered = filter_todos(todos, opts)
    grouped = group_todos(filtered)

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    stats = calculate_stats(todos, filtered)

    output = %{
      todos: filtered,
      grouped: grouped,
      stats: stats,
      duration_ms: duration,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    if Map.get(opts, :json) do
      IO.puts(Jason.encode!(output, pretty: true))
    else
      if Map.get(opts, :stats) do
        output_stats_only(output)
      else
        output_todos(output, opts)
      end
    end
  end

  defp scan_codebase(opts) do
    apps_path = Path.join(File.cwd!(), "apps")

    paths =
      if File.dir?(apps_path) do
        Path.wildcard(Path.join(apps_path, "*/lib/**/*{.ex,.exs}")) ++
          Path.wildcard(Path.join(apps_path, "*/test/**/*{.ex,.exs}"))
      else
        Path.wildcard("lib/**/*{.ex,.exs}") ++
          Path.wildcard("test/**/*{.ex,.exs}")
      end

    paths
    |> Task.async_stream(
      fn path -> scan_file(path, opts) end,
      max_concurrency: 20,
      timeout: 10_000
    )
    |> Enum.flat_map(fn
      {:ok, todos} -> todos
      _ -> []
    end)
  end

  defp scan_file(path, _opts) do
    case File.read(path) do
      {:ok, content} ->
        content
        |> String.split("\n")
        |> Enum.with_index(1)
        |> Enum.flat_map(fn {line, line_num} ->
          scan_line(line, line_num, path)
        end)

      _ ->
        []
    end
  end

  defp scan_line(line, line_num, path) do
    @marker_types
    |> Enum.flat_map(fn marker ->
      pattern = ~r/(?:#|\/\/|%)\s*(#{marker})\s*(?:\(([^)]+)\))?:?\s*(.+)/i

      case Regex.run(pattern, line) do
        [_, type, meta, text] ->
          [parse_todo(type, meta, text, line_num, path, line)]

        [_, type, text] ->
          [parse_todo(type, nil, text, line_num, path, line)]

        nil ->
          []
      end
    end)
  end

  defp parse_todo(type, meta, text, line_num, path, raw_line) do
    priority = detect_priority(meta, text)
    author = detect_author(meta, text)
    app = extract_app(path)

    %{
      type: String.upcase(type),
      text: String.trim(text),
      priority: priority,
      author: author,
      file: path,
      line: line_num,
      app: app,
      raw: String.trim(raw_line),
      meta: meta
    }
  end

  defp detect_priority(meta, text) do
    combined = "#{meta} #{text}" |> String.upcase()

    cond do
      String.contains?(combined, ["P0", "CRITICAL", "URGENT", "BLOCKER"]) -> :critical
      String.contains?(combined, ["P1", "HIGH", "IMPORTANT"]) -> :high
      String.contains?(combined, ["P2", "MEDIUM"]) -> :medium
      String.contains?(combined, ["P3", "LOW"]) -> :low
      true -> :normal
    end
  end

  defp detect_author(meta, _text) do
    if meta do
      # Try to extract author from meta like TODO(author)
      case Regex.run(~r/^([a-zA-Z_][a-zA-Z0-9_]*)$/, meta) do
        [_, author] ->
          unless author in @priority_markers do
            author
          end

        _ ->
          nil
      end
    else
      nil
    end
  end

  defp extract_app(path) do
    case Regex.run(~r{apps/([^/]+)/}, path) do
      [_, app] -> app
      _ -> "root"
    end
  end

  defp filter_todos(todos, opts) do
    todos
    |> filter_by_type(Map.get(opts, :type))
    |> filter_by_author(Map.get(opts, :author))
    |> filter_by_priority(Map.get(opts, :priority))
    |> maybe_limit(Map.get(opts, :limit))
  end

  defp filter_by_type(todos, nil), do: todos

  defp filter_by_type(todos, type) do
    type = String.upcase(type)
    Enum.filter(todos, fn t -> t.type == type end)
  end

  defp filter_by_author(todos, nil), do: todos

  defp filter_by_author(todos, author) do
    author = String.downcase(author)

    Enum.filter(todos, fn t ->
      t.author && String.downcase(t.author) == author
    end)
  end

  defp filter_by_priority(todos, nil), do: todos

  defp filter_by_priority(todos, priority) do
    # Safe priority atom conversion to prevent atom table exhaustion
    priority_atom = safe_priority_atom(priority)
    Enum.filter(todos, fn t -> t.priority == priority_atom end)
  end

  # Safe priority atom conversion using known values
  defp safe_priority_atom("low"), do: :low
  defp safe_priority_atom("normal"), do: :normal
  defp safe_priority_atom("high"), do: :high
  defp safe_priority_atom("urgent"), do: :urgent
  defp safe_priority_atom("critical"), do: :critical
  defp safe_priority_atom(_other), do: :normal

  defp maybe_limit(todos, nil), do: todos
  defp maybe_limit(todos, limit), do: Enum.take(todos, limit)

  defp group_todos(todos) do
    %{
      by_type: Enum.group_by(todos, & &1.type),
      by_priority: Enum.group_by(todos, & &1.priority),
      by_app: Enum.group_by(todos, & &1.app)
    }
  end

  defp calculate_stats(all_todos, filtered_todos) do
    by_type =
      all_todos
      |> Enum.group_by(& &1.type)
      |> Enum.map(fn {type, items} -> {type, length(items)} end)
      |> Map.new()

    by_priority =
      all_todos
      |> Enum.group_by(& &1.priority)
      |> Enum.map(fn {priority, items} -> {priority, length(items)} end)
      |> Map.new()

    by_app =
      all_todos
      |> Enum.group_by(& &1.app)
      |> Enum.map(fn {app, items} -> {app, length(items)} end)
      |> Enum.sort_by(fn {_, count} -> -count end)
      |> Enum.take(10)
      |> Map.new()

    %{
      total: length(all_todos),
      filtered: length(filtered_todos),
      by_type: by_type,
      by_priority: by_priority,
      by_app: by_app,
      critical_count: Map.get(by_priority, :critical, 0) + Map.get(by_priority, :high, 0)
    }
  end

  defp output_todos(output, opts) do
    # Group by priority for display
    critical = Enum.filter(output.todos, fn t -> t.priority in [:critical, :high] end)
    normal = Enum.filter(output.todos, fn t -> t.priority not in [:critical, :high] end)

    unless Enum.empty?(critical) do
      IO.puts("\e[1;31m🚨 HIGH PRIORITY\e[0m")
      IO.puts("")
      Enum.each(Enum.take(critical, 20), &output_todo(&1, opts))
      IO.puts("")
    end

    unless Enum.empty?(normal) do
      IO.puts("\e[1m📋 ALL ITEMS\e[0m")
      IO.puts("")

      limit = Map.get(opts, :limit, 30)
      normal_count = Enum.count(normal)

      Enum.take(normal, limit)
      |> Enum.each(&output_todo(&1, opts))

      remaining = normal_count - limit

      if remaining > 0 do
        IO.puts("")
        IO.puts("  \e[90m... and #{remaining} more (use --limit to show more)\e[0m")
      end
    end

    IO.puts("")
    output_stats(output.stats)
  end

  defp output_todo(todo, opts) do
    type_color =
      case todo.type do
        "TODO" -> "33"
        "FIXME" -> "31"
        "HACK" -> "35"
        "XXX" -> "31"
        "NOTE" -> "36"
        _ -> "37"
      end

    priority_icon =
      case todo.priority do
        :critical -> "🔴"
        :high -> "🟠"
        :medium -> "🟡"
        _ -> "⚪"
      end

    short_path = String.replace(todo.file, File.cwd!() <> "/", "")

    IO.puts("  #{priority_icon} \e[#{type_color}m#{todo.type}\e[0m #{truncate(todo.text, 60)}")

    if Map.get(opts, :verbose) do
      IO.puts("     \e[90m#{short_path}:#{todo.line}\e[0m")
    else
      IO.puts("     \e[90m#{short_path}:#{todo.line}\e[0m")
    end
  end

  defp output_stats_only(output) do
    output_stats(output.stats)
  end

  defp output_stats(stats) do
    IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")
    IO.puts("\e[1m📊 STATISTICS\e[0m")
    IO.puts("")
    IO.puts("  Total markers: #{stats.total}")

    if stats.critical_count > 0 do
      IO.puts("  \e[31mHigh priority: #{stats.critical_count}\e[0m")
    end

    IO.puts("")
    IO.puts("  \e[1mBy Type:\e[0m")

    Enum.each(stats.by_type, fn {type, count} ->
      IO.puts("    #{String.pad_trailing(type, 10)} #{count}")
    end)

    IO.puts("")
    IO.puts("  \e[1mBy Priority:\e[0m")

    Enum.each(stats.by_priority, fn {priority, count} ->
      IO.puts("    #{String.pad_trailing(to_string(priority), 10)} #{count}")
    end)

    IO.puts("")
    IO.puts("  \e[1mTop Apps:\e[0m")

    stats.by_app
    |> Enum.take(5)
    |> Enum.each(fn {app, count} ->
      IO.puts("    #{String.pad_trailing(app, 30)} #{count}")
    end)

    IO.puts("")
  end

  defp truncate(text, max_length) do
    if String.length(text) > max_length do
      String.slice(text, 0, max_length) <> "..."
    else
      text
    end
  end
end
