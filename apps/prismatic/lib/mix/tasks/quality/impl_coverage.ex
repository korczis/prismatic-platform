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

  @genserver_callbacks ~w(init handle_call handle_cast handle_info terminate code_change format_status)
  @supervisor_callbacks ~w(init)
  @mix_task_callbacks ~w(run)
  @liveview_callbacks ~w(mount handle_event handle_info handle_params render)
  @ecto_type_callbacks ~w(type cast load dump embed_as equal?)
  @broadway_callbacks ~w(handle_message handle_batch handle_failed)
  @genstage_callbacks ~w(init handle_demand handle_events handle_subscribe handle_cancel)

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
    behaviours = detect_behaviours(content)
    expected_callbacks = get_expected_callbacks(behaviours)

    # Find callback definitions and check for @impl
    lines
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {line, line_num} ->
      check_callback_definition(file, line, line_num, lines, expected_callbacks)
    end)
  end

  defp detect_behaviours(content) do
    behaviours = []

    behaviours =
      if String.contains?(content, "use GenServer"),
        do: [:genserver | behaviours],
        else: behaviours

    behaviours =
      if String.contains?(content, "use Supervisor") or
           String.contains?(content, "use DynamicSupervisor"),
         do: [:supervisor | behaviours],
         else: behaviours

    behaviours =
      if String.contains?(content, "use Mix.Task"), do: [:mix_task | behaviours], else: behaviours

    behaviours =
      if String.contains?(content, "use Phoenix.LiveView") or
           String.contains?(content, "use Phoenix.LiveComponent"),
         do: [:liveview | behaviours],
         else: behaviours

    behaviours =
      if Regex.match?(~r/@behaviour\s+Ecto\.Type/, content),
        do: [:ecto_type | behaviours],
        else: behaviours

    behaviours =
      if String.contains?(content, "use Broadway"), do: [:broadway | behaviours], else: behaviours

    behaviours =
      if String.contains?(content, "use GenStage"), do: [:genstage | behaviours], else: behaviours

    behaviours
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

  defp check_callback_definition(file, line, line_num, all_lines, expected_callbacks) do
    # Check if this is a callback definition
    _trimmed = String.trim(line)

    callback_name =
      Enum.find(expected_callbacks, fn cb ->
        Regex.match?(~r/^\s*def\s+#{cb}\s*[(\/]/, line)
      end)

    if callback_name do
      # Look for @impl in previous 3 lines
      has_impl =
        all_lines
        |> Enum.slice(max(0, line_num - 4), 3)
        |> Enum.any?(&String.contains?(&1, "@impl"))

      if has_impl do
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
    else
      []
    end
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
