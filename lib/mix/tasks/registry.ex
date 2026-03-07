defmodule Mix.Tasks.Registry do
  @moduledoc """
  Central registry for all mix tasks with auto-discovery.

  Provides a unified view of all available mix tasks across the umbrella,
  with search, documentation validation, and health checking.

  ## Usage

      # List all custom mix tasks
      mix registry

      # Search for tasks by keyword
      mix registry --search quality

      # Check documentation health (missing @moduledoc/@shortdoc)
      mix registry --health

      # Output as JSON
      mix registry --json

      # List tasks for a specific namespace
      mix registry --namespace aiad
  """

  use Mix.Task

  @shortdoc "Central registry for all mix tasks"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _args, _invalid} =
      OptionParser.parse(args,
        strict: [
          search: :string,
          health: :boolean,
          json: :boolean,
          namespace: :string
        ],
        aliases: [s: :search, h: :health, j: :json, n: :namespace]
      )

    tasks = discover_tasks()
    search = Keyword.get(opts, :search)
    namespace = Keyword.get(opts, :namespace)

    filtered =
      tasks
      |> maybe_filter_search(search)
      |> maybe_filter_namespace(namespace)

    if Keyword.get(opts, :health, false) do
      output_health(filtered, opts)
    else
      output_list(filtered, opts)
    end
  end

  defp discover_tasks do
    # Discover from lib/mix/tasks/ and apps/*/lib/mix/tasks/
    task_dirs = [
      "lib/mix/tasks",
      "apps/*/lib/mix/tasks"
    ]

    task_dirs
    |> Enum.flat_map(fn dir ->
      Path.join(dir, "**/*.ex") |> Path.wildcard()
    end)
    |> Enum.map(&analyze_task_file/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(& &1.task_name)
  end

  defp analyze_task_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        task_module = extract_module_name(content)
        task_name = module_to_task_name(task_module)
        has_moduledoc = Regex.match?(~r/@moduledoc\s+"""/, content)
        has_shortdoc = Regex.match?(~r/@shortdoc\s+"/, content)
        shortdoc_text = extract_shortdoc(content)
        line_count = content |> String.split("\n") |> length()

        if task_module do
          %{
            task_name: task_name,
            module: task_module,
            file: file_path,
            has_moduledoc: has_moduledoc,
            has_shortdoc: has_shortdoc,
            shortdoc: shortdoc_text,
            lines: line_count
          }
        else
          nil
        end

      {:error, _} ->
        nil
    end
  end

  defp extract_module_name(content) do
    case Regex.run(~r/defmodule\s+(Mix\.Tasks\.\S+)\s+do/, content) do
      [_, module] -> module
      _ -> nil
    end
  end

  defp module_to_task_name(nil), do: "unknown"

  defp module_to_task_name(module) do
    module
    |> String.replace("Mix.Tasks.", "")
    |> String.split(".")
    |> Enum.map(&Macro.underscore/1)
    |> Enum.join(".")
  end

  defp extract_shortdoc(content) do
    case Regex.run(~r/@shortdoc\s+"([^"]+)"/, content) do
      [_, doc] -> doc
      _ -> nil
    end
  end

  defp maybe_filter_search(tasks, nil), do: tasks

  defp maybe_filter_search(tasks, search) do
    search_lower = String.downcase(search)

    Enum.filter(tasks, fn task ->
      String.contains?(String.downcase(task.task_name), search_lower) or
        String.contains?(String.downcase(task.shortdoc || ""), search_lower) or
        String.contains?(String.downcase(task.module || ""), search_lower)
    end)
  end

  defp maybe_filter_namespace(tasks, nil), do: tasks

  defp maybe_filter_namespace(tasks, namespace) do
    ns_lower = String.downcase(namespace)
    Enum.filter(tasks, &String.starts_with?(String.downcase(&1.task_name), ns_lower))
  end

  defp output_list(tasks, opts) do
    if Keyword.get(opts, :json, false) do
      IO.puts(Jason.encode!(tasks))
    else
      Mix.shell().info("\n=== Mix Task Registry (#{length(tasks)} tasks) ===\n")

      # Group by namespace
      groups =
        tasks
        |> Enum.group_by(fn task ->
          case String.split(task.task_name, ".") do
            [ns | _] -> ns
            _ -> "other"
          end
        end)
        |> Enum.sort_by(fn {ns, _} -> ns end)

      for {namespace, group_tasks} <- groups do
        Mix.shell().info("  [#{namespace}] (#{length(group_tasks)} tasks)")

        for task <- group_tasks do
          desc = task.shortdoc || "(no description)"
          Mix.shell().info("    mix #{task.task_name} - #{desc}")
        end

        Mix.shell().info("")
      end
    end
  end

  defp output_health(tasks, opts) do
    missing_moduledoc = Enum.reject(tasks, & &1.has_moduledoc)
    missing_shortdoc = Enum.reject(tasks, & &1.has_shortdoc)

    health = %{
      total: length(tasks),
      with_moduledoc: length(tasks) - length(missing_moduledoc),
      with_shortdoc: length(tasks) - length(missing_shortdoc),
      missing_moduledoc: Enum.map(missing_moduledoc, & &1.task_name),
      missing_shortdoc: Enum.map(missing_shortdoc, & &1.task_name),
      coverage_pct: if(tasks != [], do: Float.round((length(tasks) - length(missing_moduledoc)) / length(tasks) * 100, 1), else: 100.0)
    }

    if Keyword.get(opts, :json, false) do
      IO.puts(Jason.encode!(health))
    else
      Mix.shell().info("\n=== Mix Task Health Report ===\n")
      Mix.shell().info("  Total Tasks:        #{health.total}")
      Mix.shell().info("  With @moduledoc:    #{health.with_moduledoc}/#{health.total}")
      Mix.shell().info("  With @shortdoc:     #{health.with_shortdoc}/#{health.total}")
      Mix.shell().info("  Documentation:      #{health.coverage_pct}%")

      if missing_moduledoc != [] do
        Mix.shell().info("\n  Missing @moduledoc:")

        Enum.each(Enum.take(missing_moduledoc, 10), fn task ->
          Mix.shell().info("    - mix #{task.task_name} (#{task.file})")
        end)

        if length(missing_moduledoc) > 10 do
          Mix.shell().info("    ... and #{length(missing_moduledoc) - 10} more")
        end
      end

      if missing_shortdoc != [] do
        Mix.shell().info("\n  Missing @shortdoc:")

        Enum.each(Enum.take(missing_shortdoc, 10), fn task ->
          Mix.shell().info("    - mix #{task.task_name}")
        end)

        if length(missing_shortdoc) > 10 do
          Mix.shell().info("    ... and #{length(missing_shortdoc) - 10} more")
        end
      end

      Mix.shell().info("")
    end
  end
end
