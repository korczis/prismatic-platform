defmodule Mix.Tasks.Mycelium do
  @moduledoc """
  Mycelial toolchain discovery and coordination.

  The mycelium command provides unified discovery across all development tools:
  Mix tasks, Justfile recipes, shell scripts, git hooks, and AIAD agents.

  ## Usage

      mix mycelium              # Show status
      mix mycelium.discover     # Discover all tools
      mix mycelium.tasks        # List Mix tasks by category
      mix mycelium.network      # Show mycelial network topology

  ## Mycelial Network

  The toolchain follows a mycelial architecture where all tools know about
  each other and can coordinate seamlessly:

      Justfile <-> Mix Tasks <-> Git Hooks <-> Scripts <-> AIAD

  """

  use Mix.Task

  @shortdoc "Show mycelial toolchain status"

  @impl Mix.Task
  @spec run(list()) :: :ok
  def run(_args) do
    mix_count = count_mix_tasks()
    just_count = count_just_recipes()
    script_count = count_scripts()
    hook_count = count_hooks()
    agent_count = count_agents()

    Mix.shell().info("""
    #{IO.ANSI.cyan()}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━#{IO.ANSI.reset()}
    #{IO.ANSI.magenta()}PRISMATIC MYCELIAL TOOLCHAIN STATUS#{IO.ANSI.reset()}
    #{IO.ANSI.cyan()}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━#{IO.ANSI.reset()}

    #{IO.ANSI.blue()}Tool Inventory:#{IO.ANSI.reset()}
       Mix Tasks:     #{mix_count} custom tasks
       Just Recipes:  #{just_count} available
       Shell Scripts: #{script_count} available
       Git Hooks:     #{hook_count} configured
       AIAD Agents:   #{agent_count} defined

    #{IO.ANSI.blue()}Mycelial Connections:#{IO.ANSI.reset()}
       Justfile <-> Mix Tasks <-> Git Hooks <-> Scripts <-> AIAD

    #{IO.ANSI.blue()}Quick Commands:#{IO.ANSI.reset()}
       mix mycelium.discover    Discover all tools
       mix mycelium.tasks       List Mix tasks by category
       just status              Justfile status
       just discover            Full ecosystem discovery

    #{IO.ANSI.green()}Mycelial network active#{IO.ANSI.reset()}
    """)
  end

  @spec count_mix_tasks() :: non_neg_integer()
  defp count_mix_tasks do
    paths = ["lib/mix/tasks", "apps/*/lib/mix/tasks"]
    dirs = Enum.flat_map(paths, &Path.wildcard/1)
    files = Enum.flat_map(dirs, fn dir -> Path.wildcard(Path.join(dir, "**/*.ex")) end)
    Enum.count(files)
  end

  @spec count_just_recipes() :: non_neg_integer()
  defp count_just_recipes do
    case System.cmd("just", ["--summary"], stderr_to_stdout: true) do
      {output, 0} -> Enum.count(String.split(output))
      _ -> 0
    end
  rescue
    _ -> 0
  end

  @spec count_scripts() :: non_neg_integer()
  defp count_scripts do
    Enum.count(Path.wildcard("scripts/**/*.sh"))
  end

  @spec count_hooks() :: non_neg_integer()
  defp count_hooks do
    hooks = Path.wildcard(".githooks/*")
    non_md = Enum.reject(hooks, &String.ends_with?(&1, ".md"))
    Enum.count(non_md)
  end

  @spec count_agents() :: non_neg_integer()
  defp count_agents do
    Path.wildcard(".aiad/agents/**/*.agent.md")
    |> Enum.reject(&String.contains?(&1, "/backups/"))
    |> Enum.count()
  end
end

defmodule Mix.Tasks.Mycelium.Discover do
  @moduledoc """
  Discover all available tools in the mycelial ecosystem.

  ## Usage

      mix mycelium.discover           # Full discovery
      mix mycelium.discover --mix     # Only Mix tasks
      mix mycelium.discover --just    # Only Just recipes
      mix mycelium.discover --scripts # Only scripts
      mix mycelium.discover --hooks   # Only git hooks
      mix mycelium.discover --aiad    # Only AIAD agents

  """

  use Mix.Task

  @shortdoc "Discover all tools in the mycelial ecosystem"

  @impl Mix.Task
  @spec run(list()) :: :ok
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          mix: :boolean,
          just: :boolean,
          scripts: :boolean,
          hooks: :boolean,
          aiad: :boolean
        ]
      )

    show_all = Enum.empty?(opts)

    if show_all or Keyword.get(opts, :mix, false), do: discover_mix_tasks()
    if show_all or Keyword.get(opts, :just, false), do: discover_just_recipes()
    if show_all or Keyword.get(opts, :scripts, false), do: discover_scripts()
    if show_all or Keyword.get(opts, :hooks, false), do: discover_hooks()
    if show_all or Keyword.get(opts, :aiad, false), do: discover_aiad()

    :ok
  end

  @spec discover_mix_tasks() :: :ok
  defp discover_mix_tasks do
    Mix.shell().info("""

    #{IO.ANSI.blue()}MIX TASKS (Custom Platform Tasks):#{IO.ANSI.reset()}
    #{IO.ANSI.cyan()}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━#{IO.ANSI.reset()}
    """)

    categories = %{
      "quality" => "Quality & Analysis",
      "archer" => "ARCHER SUPREME",
      "aiad" => "AIAD Integration",
      "mcp" => "MCP Servers",
      "prismatic" => "Prismatic Core",
      "blackboard" => "Blackboard",
      "kernel" => "Kernel Management",
      "upgrade" => "Hot Upgrades",
      "bench" => "Benchmarking",
      "agents" => "Agent Management",
      "osint" => "OSINT Operations",
      "production" => "Production",
      "docs" => "Documentation",
      "storage" => "Storage"
    }

    tasks = get_custom_mix_tasks()

    Enum.each(categories, fn {prefix, name} ->
      matching = Enum.filter(tasks, &String.starts_with?(&1, "mix #{prefix}"))

      if Enum.any?(matching) do
        matching_count = Enum.count(matching)
        Mix.shell().info("#{IO.ANSI.yellow()}#{name}:#{IO.ANSI.reset()}")
        display_tasks = Enum.take(matching, 5)
        Enum.each(display_tasks, fn task -> Mix.shell().info("  #{task}") end)

        if matching_count > 5 do
          Mix.shell().info("  ... and #{matching_count - 5} more")
        end

        Mix.shell().info("")
      end
    end)

    :ok
  end

  @spec get_custom_mix_tasks() :: list(String.t())
  defp get_custom_mix_tasks do
    case System.cmd("mix", ["help"], stderr_to_stdout: true) do
      {output, 0} ->
        lines = String.split(output, "\n")
        mix_lines = Enum.filter(lines, &String.starts_with?(&1, "mix "))
        Enum.filter(mix_lines, &matches_platform_prefix?/1)

      _ ->
        []
    end
  rescue
    _ -> []
  end

  @spec matches_platform_prefix?(String.t()) :: boolean()
  defp matches_platform_prefix?(line) do
    prefixes =
      ~w(quality archer aiad mcp prismatic blackboard kernel upgrade bench agents osint production docs storage)

    Enum.any?(prefixes, &String.contains?(line, &1))
  end

  @spec discover_just_recipes() :: :ok
  defp discover_just_recipes do
    Mix.shell().info("""

    #{IO.ANSI.blue()}JUST RECIPES:#{IO.ANSI.reset()}
    #{IO.ANSI.cyan()}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━#{IO.ANSI.reset()}
    """)

    case System.cmd("just", ["--list", "--unsorted"], stderr_to_stdout: true) do
      {output, 0} -> Mix.shell().info(output)
      _ -> Mix.shell().info("  (Just not available)")
    end

    :ok
  rescue
    _ ->
      Mix.shell().info("  (Just not available)")
      :ok
  end

  @spec discover_scripts() :: :ok
  defp discover_scripts do
    Mix.shell().info("""

    #{IO.ANSI.blue()}SHELL SCRIPTS:#{IO.ANSI.reset()}
    #{IO.ANSI.cyan()}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━#{IO.ANSI.reset()}
    """)

    categories = [
      {"scripts/dev", "Development"},
      {"scripts/deploy", "Deployment"},
      {"scripts/ci", "CI/CD"},
      {"scripts/deployment", "Deployment Strategies"}
    ]

    Enum.each(categories, fn {path, name} ->
      scripts = Path.wildcard("#{path}/**/*.sh")

      if Enum.any?(scripts) do
        Mix.shell().info(
          "#{IO.ANSI.yellow()}#{name}:#{IO.ANSI.reset()} #{Enum.count(scripts)} scripts"
        )
      end
    end)

    root_scripts = Path.wildcard("scripts/*.sh")

    Mix.shell().info(
      "#{IO.ANSI.yellow()}Root:#{IO.ANSI.reset()} #{Enum.count(root_scripts)} scripts"
    )

    :ok
  end

  @spec discover_hooks() :: :ok
  defp discover_hooks do
    Mix.shell().info("""

    #{IO.ANSI.blue()}GIT HOOKS:#{IO.ANSI.reset()}
    #{IO.ANSI.cyan()}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━#{IO.ANSI.reset()}
    """)

    all_hooks = Path.wildcard(".githooks/*")
    hooks = Enum.reject(all_hooks, &String.ends_with?(&1, ".md"))
    hook_names = Enum.map(hooks, &Path.basename/1)

    Enum.each(hook_names, fn hook ->
      installed? = File.exists?(".git/hooks/#{hook}")
      status = if installed?, do: "YES", else: "NO"
      Mix.shell().info("  #{status} #{hook}")
    end)

    :ok
  end

  @spec discover_aiad() :: :ok
  defp discover_aiad do
    Mix.shell().info("""

    #{IO.ANSI.blue()}AIAD AGENTS:#{IO.ANSI.reset()}
    #{IO.ANSI.cyan()}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━#{IO.ANSI.reset()}
    """)

    agents =
      Path.wildcard(".aiad/agents/**/*.agent.md")
      |> Enum.reject(&String.contains?(&1, "/backups/"))

    agents_count = Enum.count(agents)
    Mix.shell().info("  Total agents: #{agents_count}")

    display_agents = Enum.take(agents, 5)

    Enum.each(display_agents, fn agent ->
      basename = Path.basename(agent)
      name = String.replace(basename, ".agent.md", "")
      Mix.shell().info("  - #{name}")
    end)

    if agents_count > 5 do
      Mix.shell().info("  ... and #{agents_count - 5} more")
    end

    :ok
  end
end

defmodule Mix.Tasks.Mycelium.Tasks do
  @moduledoc """
  List all Mix tasks organized by category.

  ## Usage

      mix mycelium.tasks              # All categories
      mix mycelium.tasks quality      # Only quality tasks
      mix mycelium.tasks archer       # Only ARCHER tasks
      mix mycelium.tasks --count      # Just count tasks

  """

  use Mix.Task

  @shortdoc "List Mix tasks by category"

  @categories %{
    "quality" => "Quality & Analysis",
    "archer" => "ARCHER SUPREME",
    "aiad" => "AIAD Integration",
    "mcp" => "MCP Servers",
    "prismatic" => "Prismatic Core",
    "blackboard" => "Blackboard",
    "kernel" => "Kernel Management",
    "upgrade" => "Hot Upgrades",
    "bench" => "Benchmarking",
    "agents" => "Agent Management",
    "osint" => "OSINT Operations",
    "production" => "Production",
    "docs" => "Documentation",
    "storage" => "Storage",
    "feature" => "Feature Management",
    "routes" => "Route Management",
    "hygiene" => "Code Hygiene",
    "systematic" => "Systematic Operations",
    "orchestration" => "Orchestration"
  }

  @impl Mix.Task
  @spec run(list()) :: :ok
  def run(args) do
    {opts, positional, _} = OptionParser.parse(args, switches: [count: :boolean])

    filter = List.first(positional)

    Mix.shell().info("""

    #{IO.ANSI.magenta()}MIX TASK REGISTRY#{IO.ANSI.reset()}
    #{IO.ANSI.cyan()}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━#{IO.ANSI.reset()}
    """)

    tasks = collect_all_tasks()
    count_only = Keyword.get(opts, :count, false)

    categories_to_show =
      if filter do
        filtered = Enum.filter(@categories, fn {key, _} -> String.contains?(key, filter) end)
        Map.new(filtered)
      else
        @categories
      end

    total = display_categories(categories_to_show, tasks, count_only)

    Mix.shell().info("""
    #{IO.ANSI.cyan()}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━#{IO.ANSI.reset()}
    #{IO.ANSI.green()}Total: #{total} custom Mix tasks#{IO.ANSI.reset()}
    """)

    :ok
  end

  @spec display_categories(map(), list(String.t()), boolean()) :: non_neg_integer()
  defp display_categories(categories, tasks, count_only) do
    Enum.reduce(categories, 0, fn {prefix, name}, acc ->
      matching = Enum.filter(tasks, &String.contains?(&1, prefix))

      if Enum.any?(matching) do
        matching_count = Enum.count(matching)

        Mix.shell().info("#{IO.ANSI.yellow()}#{name}#{IO.ANSI.reset()} (#{matching_count} tasks)")

        unless count_only do
          sorted = Enum.sort(matching)

          Enum.each(sorted, fn task ->
            Mix.shell().info("  #{IO.ANSI.green()}-#{IO.ANSI.reset()} #{task}")
          end)

          Mix.shell().info("")
        end

        acc + matching_count
      else
        acc
      end
    end)
  end

  @spec collect_all_tasks() :: list(String.t())
  defp collect_all_tasks do
    paths = ["lib/mix/tasks/**/*.ex", "apps/*/lib/mix/tasks/**/*.ex"]
    files = Enum.flat_map(paths, &Path.wildcard/1)

    tasks =
      Enum.map(files, fn path ->
        basename = Path.basename(path, ".ex")
        String.replace(basename, "_", ".")
      end)

    tasks
    |> Enum.uniq()
    |> Enum.sort()
  end
end

defmodule Mix.Tasks.Mycelium.Network do
  @moduledoc """
  Display the mycelial network topology.

  Shows how all tools in the ecosystem are interconnected.

  ## Usage

      mix mycelium.network

  """

  use Mix.Task

  @shortdoc "Show mycelial network topology"

  @impl Mix.Task
  @spec run(list()) :: :ok
  def run(_args) do
    Mix.shell().info("""
    #{IO.ANSI.magenta()}MYCELIAL NETWORK TOPOLOGY#{IO.ANSI.reset()}

                        +-------------+
                        |  Justfile   |  <- Central Hub
                        +------+------+
              +----------------+----------------+
              |                |                |
        +-----+-----+   +------+------+   +-----+-----+
        | Mix Tasks |   |  Git Hooks  |   |  Scripts  |
        |  (~100+)  |   |    (6)      |   |  (~100+)  |
        +-----+-----+   +------+------+   +-----+-----+
              |                |                |
              +----------------+----------------+
                        +------+------+
                        |    AIAD     |
                        |  (200+ agt) |
                        +-------------+

    #{IO.ANSI.cyan()}Connections:#{IO.ANSI.reset()}
      #{IO.ANSI.yellow()}-#{IO.ANSI.reset()} Justfile orchestrates all tools via recipes
      #{IO.ANSI.yellow()}-#{IO.ANSI.reset()} Mix tasks provide Elixir functionality
      #{IO.ANSI.yellow()}-#{IO.ANSI.reset()} Git hooks enforce quality gates on commits
      #{IO.ANSI.yellow()}-#{IO.ANSI.reset()} Scripts handle complex automation
      #{IO.ANSI.yellow()}-#{IO.ANSI.reset()} AIAD provides AI agent behaviors

    #{IO.ANSI.cyan()}Entry Points:#{IO.ANSI.reset()}
      #{IO.ANSI.green()}just#{IO.ANSI.reset()}     - Primary entry point (recommended)
      #{IO.ANSI.green()}mix#{IO.ANSI.reset()}      - Elixir-specific tasks
      #{IO.ANSI.green()}.aiad#{IO.ANSI.reset()}    - AI agent definitions

    #{IO.ANSI.cyan()}Quick Commands:#{IO.ANSI.reset()}
      just status          Show toolchain status
      just discover        Discover all tools
      mix mycelium         Show Mix-side status
      mix mycelium.tasks   List all Mix tasks
    """)
  end
end
