defmodule Mix.Tasks.Quality.ImplCoverage do
  @moduledoc """
  @impl annotation coverage analysis for behaviour callbacks.

  ## Rationale

  The @impl attribute explicitly marks functions as behaviour callbacks.
  This provides:
  1. Compile-time validation that the function correctly implements the callback
  2. Clear documentation of which functions are callbacks vs regular functions
  3. Prevention of accidental callback signature changes

  ## Detection

  Finds modules that implement behaviours (use GenServer, @behaviour, etc.)
  and checks that callback functions have @impl annotations.

  ## Usage

      mix quality.impl_coverage
      mix quality.impl_coverage --count-only
      mix quality.impl_coverage --verbose

  ## Common Behaviours

  - GenServer (init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2)
  - Supervisor (init/1)
  - Mix.Task (run/1)
  - Phoenix.LiveView (mount/3, handle_event/3, render/1)
  - Phoenix.Component (mount/1, update/2)
  - Ecto.Type (type/0, cast/1, load/1, dump/1)

  ## Pattern

      # WRONG - missing @impl
      defmodule MyGenServer do
        use GenServer

        @impl true
        def handle_call(:get, _from, state) do
          {:reply, state, state}
        end
      end

      # CORRECT - @impl marks callback
      defmodule MyGenServer do
        use GenServer

        @impl GenServer
        def handle_call(:get, _from, state) do
          {:reply, state, state}
        end
      end
  """

  use Mix.Task

  @shortdoc "Check @impl coverage for behaviour callbacks"

  @behaviour_indicators [
    "use GenServer",
    "use Supervisor",
    "use DynamicSupervisor",
    "use Agent",
    "use Task",
    "@behaviour",
    "use Mix.Task",
    "use Phoenix.LiveView",
    "use Phoenix.Component",
    "use Phoenix.LiveComponent",
    "use Ecto.Type",
    "use Broadway",
    "use GenStage"
  ]

  # GenServer callbacks with arity: init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2
  @genserver_callbacks [
    {"init", 1},
    {"handle_call", 3},
    {"handle_cast", 2},
    {"handle_info", 2},
    {"terminate", 2},
    {"code_change", 3},
    {"format_status", 1},
    {"format_status", 2}
  ]
  @supervisor_callbacks [{"init", 1}]
  @mix_task_callbacks [{"run", 1}]
  @liveview_callbacks [
    {"mount", 3},
    {"handle_event", 3},
    {"handle_info", 2},
    {"handle_params", 3},
    {"render", 1}
  ]
  @ecto_type_callbacks [
    {"type", 0},
    {"cast", 1},
    {"load", 1},
    {"dump", 1},
    {"embed_as", 1},
    {"equal?", 2}
  ]
  @broadway_callbacks [{"handle_message", 3}, {"handle_batch", 4}, {"handle_failed", 3}]
  @genstage_callbacks [
    {"init", 1},
    {"handle_demand", 2},
    {"handle_events", 3},
    {"handle_subscribe", 4},
    {"handle_cancel", 3}
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          count_only: :boolean,
          verbose: :boolean
        ],
        aliases: [c: :count_only, v: :verbose]
      )

    count_only = Keyword.get(opts, :count_only, false)
    verbose = Keyword.get(opts, :verbose, false)

    unless count_only do
      Mix.shell().info("@impl Coverage Analysis")
      Mix.shell().info("=" <> String.duplicate("=", 40))
      Mix.shell().info("")
    end

    violations = scan_for_violations()

    if count_only do
      if Enum.empty?(violations) do
        :ok
      else
        {:error, length(violations)}
      end
    else
      if Enum.empty?(violations) do
        Mix.shell().info("All behaviour callbacks have @impl annotations")
        :ok
      else
        print_violations(violations, verbose)
        {:error, length(violations)}
      end
    end
  end

  defp scan_for_violations do
    lib_files = Path.wildcard("apps/*/lib/**/*.ex")

    lib_files
    # Exclude quality check files themselves (they contain callback names as data)
    |> Enum.reject(&String.contains?(&1, "lib/mix/tasks/quality/"))
    |> Enum.flat_map(&scan_file/1)
    |> Enum.reject(&is_nil/1)
  end

  defp scan_file(file) do
    case File.read(file) do
      {:ok, content} ->
        if uses_behaviour?(content) do
          analyze_callbacks(file, content)
        else
          []
        end

      {:error, _} ->
        []
    end
  end

  defp uses_behaviour?(content) do
    Enum.any?(@behaviour_indicators, &String.contains?(content, &1))
  end

  defp analyze_callbacks(file, content) do
    lines = String.split(content, "\n")

    # Build module context: which module and its behaviours apply to each line
    module_contexts = build_module_contexts(lines)

    # Track which callbacks have @impl in any clause (globally for the file)
    impl_annotated_callbacks = find_impl_annotated_callbacks(lines)

    # Find callback definitions and check for @impl
    lines
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {line, line_num} ->
      # Get the module context for this line
      {_module_name, expected_callbacks} = get_context_for_line(module_contexts, line_num)

      check_callback_definition(
        file,
        line,
        line_num,
        lines,
        expected_callbacks,
        impl_annotated_callbacks
      )
    end)
  end

  # Build a map of line ranges to module contexts (name + behaviours/callbacks)
  defp build_module_contexts(lines) do
    lines
    |> Enum.with_index(1)
    |> Enum.reduce([], fn {line, line_num}, acc ->
      if Regex.match?(~r/^\s*defmodule\s+/, line) do
        # Extract module name
        module_name =
          case Regex.run(~r/^\s*defmodule\s+([^\s]+)/, line) do
            [_, name] -> name
            _ -> "Unknown"
          end

        [{line_num, module_name, []} | acc]
      else
        # Check if this line adds a behaviour
        case acc do
          [{start, name, behaviours} | rest] ->
            new_behaviours = detect_behaviour_from_line(line)
            [{start, name, behaviours ++ new_behaviours} | rest]

          [] ->
            acc
        end
      end
    end)
    |> Enum.reverse()
    |> build_line_ranges()
  end

  # Convert module starts to line ranges with their expected callbacks
  defp build_line_ranges(contexts) do
    # Large enough upper bound
    total_lines = 1_000_000

    contexts
    |> Enum.zip(Enum.drop(contexts, 1) ++ [{total_lines, nil, []}])
    |> Enum.map(fn {{start, name, behaviours}, {next_start, _, _}} ->
      callbacks = get_expected_callbacks(behaviours)
      {start, next_start - 1, name, callbacks}
    end)
  end

  # Get context for a specific line
  defp get_context_for_line(contexts, line_num) do
    case Enum.find(contexts, fn {start, end_line, _name, _callbacks} ->
           line_num >= start and line_num <= end_line
         end) do
      {_, _, name, callbacks} -> {name, callbacks}
      nil -> {"Unknown", []}
    end
  end

  # Detect behaviour from a single line
  defp detect_behaviour_from_line(line) do
    cond do
      String.contains?(line, "use GenServer") ->
        [:genserver]

      String.contains?(line, "use Supervisor") or String.contains?(line, "use DynamicSupervisor") ->
        [:supervisor]

      String.contains?(line, "use Mix.Task") ->
        [:mix_task]

      String.contains?(line, "use Phoenix.LiveView") or
          String.contains?(line, "use Phoenix.LiveComponent") ->
        [:liveview]

      Regex.match?(~r/@behaviour\s+Ecto\.Type/, line) ->
        [:ecto_type]

      String.contains?(line, "use Broadway") ->
        [:broadway]

      String.contains?(line, "use GenStage") ->
        [:genstage]

      true ->
        []
    end
  end

  # Find all callbacks that have @impl annotation anywhere (handles pattern matching)
  # Looks in a window of 4 lines before the def to account for @doc, @spec, etc.
  defp find_impl_annotated_callbacks(lines) do
    lines
    |> Enum.with_index()
    |> Enum.reduce(MapSet.new(), fn {line, idx}, acc ->
      # Check if this is a function definition
      case Regex.run(~r/^\s*def\s+(\w+)\s*[(\/]/, line) do
        [_, callback_name] ->
          # Look for @impl in the previous 4 lines
          prev_lines =
            lines
            |> Enum.slice(max(0, idx - 4), min(4, idx))

          if Enum.any?(prev_lines, &String.contains?(&1, "@impl")) do
            MapSet.put(acc, callback_name)
          else
            acc
          end

        nil ->
          acc
      end
    end)
  end

  defp get_expected_callbacks(behaviours) do
    behaviours
    |> Enum.flat_map(fn
      :genserver -> @genserver_callbacks
      :supervisor -> @supervisor_callbacks
      :mix_task -> @mix_task_callbacks
      :liveview -> @liveview_callbacks
      :ecto_type -> @ecto_type_callbacks
      :broadway -> @broadway_callbacks
      :genstage -> @genstage_callbacks
      _ -> []
    end)
    |> Enum.uniq()
  end

  defp check_callback_definition(
         file,
         line,
         line_num,
         all_lines,
         expected_callbacks,
         impl_annotated_callbacks
       ) do
    # Skip if we're inside a moduledoc/doc string (heuristic: look for opening """)
    if inside_documentation?(all_lines, line_num) do
      []
    else
      # Find matching callback with arity check
      callback_match = find_matching_callback(line, expected_callbacks)

      case callback_match do
        {callback_name, _arity} ->
          # Check if this callback has @impl anywhere (handles pattern matching)
          has_impl_anywhere = MapSet.member?(impl_annotated_callbacks, callback_name)

          # Also check previous 3 lines for @impl (local check)
          has_impl_locally =
            all_lines
            |> Enum.slice(max(0, line_num - 4), 3)
            |> Enum.any?(&String.contains?(&1, "@impl"))

          if has_impl_anywhere or has_impl_locally do
            []
          else
            [
              %{
                file: relative_path(file),
                line: line_num,
                callback: callback_name,
                content: String.trim(line)
              }
            ]
          end

        nil ->
          []
      end
    end
  end

  # Find a matching callback with arity check
  defp find_matching_callback(line, expected_callbacks) do
    Enum.find(expected_callbacks, fn {name, arity} ->
      # Match function definition with name and check arity
      case Regex.run(~r/^\s*def\s+#{name}\s*\((.*?)\)/, line, capture: :all_but_first) do
        [args_str] ->
          # Count actual arguments (comma-separated, but handle nested parens)
          actual_arity = count_function_args(args_str)
          actual_arity == arity

        nil ->
          # Try matching def name/arity pattern (e.g., def foo/1)
          Regex.match?(~r/^\s*def\s+#{name}\/#{arity}/, line)
      end
    end)
  end

  # Count function arguments, handling nested structures
  defp count_function_args(""), do: 0

  defp count_function_args(args_str) do
    args_str
    |> String.trim()
    |> split_args()
    |> length()
  end

  # Split args by comma, respecting nesting depth
  defp split_args(str) do
    {args, current, _depth} =
      str
      |> String.graphemes()
      |> Enum.reduce({[], "", 0}, fn char, {args, current, depth} ->
        case {char, depth} do
          {",", 0} -> {[String.trim(current) | args], "", 0}
          {"(", d} -> {args, current <> char, d + 1}
          {"[", d} -> {args, current <> char, d + 1}
          {"{", d} -> {args, current <> char, d + 1}
          {")", d} -> {args, current <> char, max(d - 1, 0)}
          {"]", d} -> {args, current <> char, max(d - 1, 0)}
          {"}", d} -> {args, current <> char, max(d - 1, 0)}
          {c, d} -> {args, current <> c, d}
        end
      end)

    final = String.trim(current)
    if final == "", do: Enum.reverse(args), else: Enum.reverse([final | args])
  end

  # Heuristic to detect if we're inside documentation (moduledoc/doc with triple quotes)
  defp inside_documentation?(lines, line_num) do
    # Count triple quote occurrences before this line
    # If odd, we're inside a multiline string (likely doc)
    lines
    |> Enum.take(line_num - 1)
    |> Enum.join("\n")
    |> count_triple_quotes()
    |> rem(2) == 1
  end

  defp count_triple_quotes(text) do
    # Count both """ occurrences
    ~r/\"\"\"/
    |> Regex.scan(text)
    |> length()
  end

  defp relative_path(full_path) do
    cwd = File.cwd!()
    String.replace_prefix(full_path, cwd <> "/", "")
  end

  defp print_violations(violations, verbose) do
    by_file =
      violations
      |> Enum.group_by(& &1.file)
      |> Enum.sort_by(fn {file, _} -> file end)

    Mix.shell().info("Missing @impl Annotations:\n")

    for {file, items} <- by_file do
      Mix.shell().info("  #{file}")

      for v <- Enum.sort_by(items, & &1.line) do
        Mix.shell().info("    Line #{v.line}: #{v.callback}/X")

        if verbose do
          Mix.shell().info("      #{String.slice(v.content, 0, 60)}")
        end
      end

      Mix.shell().info("")
    end

    total = length(violations)
    by_callback = Enum.group_by(violations, & &1.callback)

    Mix.shell().info("=" <> String.duplicate("=", 40))
    Mix.shell().info("Total: #{total} missing @impl annotations")
    Mix.shell().info("")
    Mix.shell().info("By callback:")

    by_callback
    |> Enum.sort_by(fn {_, items} -> -length(items) end)
    |> Enum.take(5)
    |> Enum.each(fn {callback, items} ->
      Mix.shell().info("  #{callback}: #{length(items)}")
    end)

    Mix.shell().info("")
    Mix.shell().info("Fix: Add @impl ModuleName before callback definition")
    Mix.shell().info("Example: @impl GenServer")
    Mix.shell().info("=" <> String.duplicate("=", 40))
  end
end
