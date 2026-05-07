defmodule Mix.Tasks.Prismatic.Osint.Bootstrap do
  @moduledoc """
  Bootstrap OSINT tools for the Prismatic platform.

  This task installs external OSINT tools to `bin/external/` for use
  with the Weak Signal Engine.

  ## Usage

      # Install all tools
      mix prismatic.osint.bootstrap

      # Install specific category
      mix prismatic.osint.bootstrap --category infrastructure

      # Install specific tools
      mix prismatic.osint.bootstrap --tools httpx,nuclei,subfinder

      # Check status without installing
      mix prismatic.osint.bootstrap --status

      # Dry run
      mix prismatic.osint.bootstrap --dry-run

      # Clean cache
      mix prismatic.osint.bootstrap --clean

      # Verbose output
      mix prismatic.osint.bootstrap --verbose

  ## Categories

  - `core_reality` - HTTP probes, DNS, WHOIS
  - `infrastructure` - Subdomains, ports, vulnerabilities
  - `identity` - Username search, GitHub CLI
  - `artifacts` - Metadata extraction
  - `noisy_collectors` - Full OSINT frameworks
  - `glue` - JSON/YAML processing, grep

  ## After Installation

      # Enable PATH with direnv
      direnv allow

      # Verify installation
      command -v httpx
  """

  use Mix.Task

  alias PrismaticOsintCore.Bootstrap.{Catalog, Engine, Platform}

  @shortdoc "Bootstrap OSINT tools for the Prismatic platform"

  @switches [
    category: :string,
    tools: :string,
    status: :boolean,
    dry_run: :boolean,
    clean: :boolean,
    verbose: :boolean,
    parallel: :boolean,
    help: :boolean
  ]

  @aliases [
    c: :category,
    t: :tools,
    s: :status,
    n: :dry_run,
    v: :verbose,
    h: :help
  ]

  @impl Mix.Task
  def run(args) do
    # Start required apps
    Application.ensure_all_started(:logger)

    {opts, _, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    cond do
      Map.get(opts, :help) ->
        show_help()

      Map.get(opts, :status) ->
        show_status()

      Map.get(opts, :clean) ->
        clean_cache()

      true ->
        run_bootstrap(opts)
    end
  end

  defp run_bootstrap(opts) do
    print_header()

    # Build options for engine
    engine_opts =
      opts
      |> maybe_add_category()
      |> maybe_add_tools()
      |> Keyword.put(:dry_run, Map.get(opts, :dry_run, false))
      |> Keyword.put(:verbose, Map.get(opts, :verbose, false))
      |> Keyword.put(:parallel, Map.get(opts, :parallel, false))

    {:ok, summary} = Engine.bootstrap(engine_opts)

    print_summary(summary, Map.get(opts, :dry_run, false))

    if summary.manual_required > 0 do
      print_manual_hints()
    end

    print_next_steps()
  end

  defp maybe_add_category(opts) do
    case Keyword.get(opts, :category) do
      nil ->
        opts

      cat when cat in ["osint", "investigation", "monitoring", "analysis", "collection"] ->
        Keyword.put(opts, :category, String.to_existing_atom(cat))

      invalid_cat ->
        raise ArgumentError,
              "Invalid category: #{invalid_cat}. Allowed: osint, investigation, monitoring, analysis, collection"
    end
  end

  defp maybe_add_tools(opts) do
    case Keyword.get(opts, :tools) do
      nil ->
        opts

      tools_str ->
        tools = String.split(tools_str, ",") |> Enum.map(&String.trim/1)
        Keyword.put(opts, :tools, tools)
    end
  end

  defp show_status do
    print_header()

    {:ok, results} = Engine.status()

    # Group by status
    grouped = Enum.group_by(results, &Map.get(&1, :status))

    Mix.shell().info("")
    Mix.shell().info("📊 TOOL STATUS")
    Mix.shell().info(String.duplicate("-", 60))

    # Print installed
    if installed = Map.get(grouped, :installed) do
      Mix.shell().info("")
      Mix.shell().info("#{IO.ANSI.green()}✅ Installed (#{length(installed)})#{IO.ANSI.reset()}")

      Enum.each(installed, fn r ->
        Mix.shell().info("   #{r.tool}")
      end)
    end

    # Print available in PATH
    if skipped = Map.get(grouped, :skipped) do
      Mix.shell().info("")
      Mix.shell().info("#{IO.ANSI.blue()}📍 In PATH (#{length(skipped)})#{IO.ANSI.reset()}")

      Enum.each(skipped, fn r ->
        Mix.shell().info("   #{r.tool}")
      end)
    end

    # Print manual required
    if manual = Map.get(grouped, :manual_required) do
      Mix.shell().info("")

      Mix.shell().info(
        "#{IO.ANSI.yellow()}📦 Manual Install (#{length(manual)})#{IO.ANSI.reset()}"
      )

      Enum.each(manual, fn r ->
        Mix.shell().info("   #{r.tool}")
      end)
    end

    # Print unavailable
    if unavailable = Map.get(grouped, :unavailable) do
      Mix.shell().info("")

      Mix.shell().info(
        "#{IO.ANSI.red()}❌ Not Installed (#{length(unavailable)})#{IO.ANSI.reset()}"
      )

      Enum.each(unavailable, fn r ->
        Mix.shell().info("   #{r.tool}")
      end)
    end

    Mix.shell().info("")
    Mix.shell().info(String.duplicate("=", 60))

    # Summary counts
    total = length(results)
    installed_count = length(Map.get(grouped, :installed, []))
    available_count = installed_count + length(Map.get(grouped, :skipped, []))

    Mix.shell().info(
      "Total: #{total} | Available: #{available_count} | Missing: #{total - available_count}"
    )

    Mix.shell().info("")
  end

  defp clean_cache do
    Mix.shell().info("Cleaning cache...")
    Engine.clean_cache()
    Mix.shell().info("#{IO.ANSI.green()}Cache cleaned#{IO.ANSI.reset()}")
  end

  defp print_header do
    Mix.shell().info("")
    Mix.shell().info(String.duplicate("=", 60))
    Mix.shell().info("PRISMATIC OSINT TOOLS BOOTSTRAP")
    Mix.shell().info(String.duplicate("=", 60))
    Mix.shell().info("")

    {os, arch} = Platform.detect()
    Mix.shell().info("Platform: #{os}/#{arch}")
    Mix.shell().info("Install directory: #{Platform.bin_dir()}")

    summary = Catalog.summary()

    Mix.shell().info(
      "Catalog: #{summary.total} tools (#{summary.auto_installable} auto, #{summary.manual_required} manual)"
    )

    Mix.shell().info("")
  end

  defp print_summary(summary, dry_run) do
    Mix.shell().info("")
    Mix.shell().info(String.duplicate("=", 60))
    Mix.shell().info(if dry_run, do: "DRY RUN SUMMARY", else: "BOOTSTRAP COMPLETE")
    Mix.shell().info(String.duplicate("=", 60))
    Mix.shell().info("")

    Mix.shell().info("#{IO.ANSI.green()}Installed:#{IO.ANSI.reset()} #{summary.installed}")
    Mix.shell().info("#{IO.ANSI.blue()}Skipped:#{IO.ANSI.reset()} #{summary.skipped}")
    Mix.shell().info("#{IO.ANSI.yellow()}Manual:#{IO.ANSI.reset()} #{summary.manual_required}")
    Mix.shell().info("#{IO.ANSI.red()}Failed:#{IO.ANSI.reset()} #{summary.failed}")
    Mix.shell().info("")
    Mix.shell().info("Duration: #{summary.total_duration_ms}ms")

    # Show failed tools
    failed = Enum.filter(summary.results, &(Map.get(&1, :status) == :failed))

    case failed do
      [] ->
        :ok

      _ ->
        Mix.shell().info("")
        Mix.shell().info("#{IO.ANSI.red()}Failed tools:#{IO.ANSI.reset()}")

        Enum.each(failed, fn r ->
          Mix.shell().info("  - #{r.tool}: #{r.message}")
        end)
    end
  end

  defp print_manual_hints do
    Mix.shell().info("")
    Mix.shell().info("#{IO.ANSI.yellow()}Manual installation hints:#{IO.ANSI.reset()}")
    Mix.shell().info("")
    Mix.shell().info("  # Python tools")

    Mix.shell().info(
      "  pip install theHarvester sherlock-project maigret holehe spiderfoot recon-ng"
    )

    Mix.shell().info("")
    Mix.shell().info("  # System tools (macOS)")
    Mix.shell().info("  brew install nmap exiftool poppler")
    Mix.shell().info("")
    Mix.shell().info("  # System tools (Linux)")
    Mix.shell().info("  apt install nmap libimage-exiftool-perl poppler-utils")
  end

  defp print_next_steps do
    Mix.shell().info("")
    Mix.shell().info("#{IO.ANSI.cyan()}Next steps:#{IO.ANSI.reset()}")
    Mix.shell().info("  1. Run 'direnv allow' to add bin/external to PATH")
    Mix.shell().info("  2. Verify with: command -v httpx")
    Mix.shell().info("  3. Run 'mix prismatic.osint.bootstrap --status' to check status")
    Mix.shell().info("")
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end
end
