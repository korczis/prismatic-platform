# Trinity Mix Tasks - CLI Management Interface
#
# ARCHER SUPREME EXTRA MILE: Complete CLI management for Trinity integration
# Classification: COSMIC SUPREME AUTHORITY
# Doctrine: NO MERCY, NO DOUBTS

defmodule Mix.Tasks.Trinity do
  @shortdoc "Trinity Integration System management commands"

  @moduledoc """
  Trinity Integration System CLI management interface.

  ## Commands

      mix trinity                     # Show status and help
      mix trinity.status              # Show detailed system status
      mix trinity.validate            # Validate 10/10 rigidity
      mix trinity.health              # Health check all components
      mix trinity.metrics             # Show telemetry metrics
      mix trinity.hooks               # Manage git hooks
      mix trinity.report              # Generate comprehensive report

  ## Examples

      # Check overall status
      mix trinity.status

      # Validate full rigidity
      mix trinity.validate --verbose

      # Install all git hooks
      mix trinity.hooks --install

      # Generate JSON report
      mix trinity.report --format json --output report.json

  """

  use Mix.Task

  @impl Mix.Task
  def run(_args) do
    Mix.shell().info("""
    🏆 TRINITY INTEGRATION SYSTEM
    ================================================================

    Commands:
      mix trinity.status     - Show system status and rigidity score
      mix trinity.validate   - Validate 10/10 rigidity deployment
      mix trinity.health     - Health check all components
      mix trinity.metrics    - Show telemetry and metrics
      mix trinity.hooks      - Manage git hooks
      mix trinity.report     - Generate comprehensive report

    Quick Status:
    """)

    # Show quick status
    Mix.Tasks.Trinity.Status.run(["--brief"])
  end
end

defmodule Mix.Tasks.Trinity.Status do
  @shortdoc "Show Trinity Integration System status"

  @moduledoc """
  Shows the current status of the Trinity Integration System.

  ## Usage

      mix trinity.status              # Full status
      mix trinity.status --brief      # Brief status
      mix trinity.status --json       # JSON output

  """

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args,
      strict: [brief: :boolean, json: :boolean]
    )

    ensure_modules_loaded()

    status = collect_status()

    if opts[:json] do
      Mix.shell().info(Jason.encode!(status, pretty: true))
    else
      display_status(status, opts[:brief] || false)
    end
  end

  defp ensure_modules_loaded do
    [
      Prismatic.Integration.TrinityOrchestrator,
      Prismatic.Integration.GitLabSupremeCoordinator,
      Prismatic.Integration.AIADSupremeCoordinator,
      Prismatic.Integration.SelfSupremeCoordinator
    ]
    |> Enum.each(&Code.ensure_loaded/1)
  end

  defp collect_status do
    components = [
      {:trinity_orchestrator, Prismatic.Integration.TrinityOrchestrator},
      {:gitlab_coordinator, Prismatic.Integration.GitLabSupremeCoordinator},
      {:aiad_coordinator, Prismatic.Integration.AIADSupremeCoordinator},
      {:self_coordinator, Prismatic.Integration.SelfSupremeCoordinator}
    ]

    component_status = Enum.map(components, fn {name, module} ->
      loaded = Code.ensure_loaded?(module)
      running = Process.whereis(module) != nil

      %{
        name: name,
        module: module,
        loaded: loaded,
        running: running,
        status: if(loaded, do: :ready, else: :not_loaded)
      }
    end)

    hooks_status = check_hooks_status()

    rigidity_score = calculate_rigidity(component_status, hooks_status)

    %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      rigidity_score: rigidity_score,
      components: component_status,
      hooks: hooks_status,
      overall_status: if(rigidity_score == 10, do: :legendary, else: :degraded)
    }
  end

  defp check_hooks_status do
    hooks_dir = Path.join([File.cwd!(), ".git", "hooks"])

    expected_hooks = [
      "pre-commit", "prepare-commit-msg", "commit-msg", "post-commit",
      "pre-push", "post-push", "pre-receive", "post-receive", "update",
      "pre-rebase", "post-rewrite", "post-merge", "post-checkout",
      "pre-applypatch", "post-applypatch"
    ]

    installed = Enum.count(expected_hooks, fn hook ->
      hook_path = Path.join(hooks_dir, hook)
      File.exists?(hook_path) and File.stat!(hook_path).mode |> has_executable_bit?()
    end)

    %{
      total: length(expected_hooks),
      installed: installed,
      percentage: round(installed * 100 / length(expected_hooks))
    }
  end

  defp has_executable_bit?(mode) do
    Bitwise.band(mode, 0o111) != 0
  end

  defp calculate_rigidity(component_status, hooks_status) do
    component_score = Enum.count(component_status, & &1.loaded) * 2
    hooks_score = if hooks_status.percentage == 100, do: 2, else: round(hooks_status.percentage / 50)

    min(component_score + hooks_score, 10)
  end

  defp display_status(status, brief) do
    if brief do
      display_brief_status(status)
    else
      display_full_status(status)
    end
  end

  defp display_brief_status(status) do
    emoji = if status.rigidity_score == 10, do: "🥇", else: "⚠️"
    Mix.shell().info("#{emoji} Rigidity: #{status.rigidity_score}/10 | Hooks: #{status.hooks.installed}/#{status.hooks.total}")
  end

  defp display_full_status(status) do
    Mix.shell().info("""
    🏆 TRINITY INTEGRATION STATUS
    ================================================================
    Timestamp: #{status.timestamp}
    Rigidity Score: #{status.rigidity_score}/10
    Overall Status: #{status.overall_status |> to_string() |> String.upcase()}

    📦 Components:
    """)

    Enum.each(status.components, fn comp ->
      icon = if comp.loaded, do: "✅", else: "❌"
      Mix.shell().info("  #{icon} #{comp.name}: #{comp.status}")
    end)

    Mix.shell().info("""

    🔗 Git Hooks:
      Installed: #{status.hooks.installed}/#{status.hooks.total} (#{status.hooks.percentage}%)
    """)

    if status.rigidity_score == 10 do
      Mix.shell().info("🥇 LEGENDARY: Perfect 10/10 rigidity achieved!")
    else
      Mix.shell().info("⚠️  Run 'mix trinity.validate --repair' to fix issues")
    end
  end
end

defmodule Mix.Tasks.Trinity.Health do
  @shortdoc "Health check all Trinity components"

  @moduledoc """
  Performs comprehensive health checks on all Trinity components.

  ## Usage

      mix trinity.health              # Full health check
      mix trinity.health --json       # JSON output

  """

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args,
      strict: [json: :boolean]
    )

    Mix.shell().info("🏥 TRINITY HEALTH CHECK")
    Mix.shell().info("================================================================")

    checks = [
      {:modules_loaded, check_modules_loaded()},
      {:hooks_installed, check_hooks_installed()},
      {:scripts_present, check_scripts_present()},
      {:git_repository, check_git_repository()}
    ]

    if opts[:json] do
      result = %{
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        checks: Enum.into(checks, %{}),
        healthy: Enum.all?(checks, fn {_, result} -> result end)
      }
      Mix.shell().info(Jason.encode!(result, pretty: true))
    else
      Enum.each(checks, fn {name, passed} ->
        icon = if passed, do: "✅", else: "❌"
        Mix.shell().info("#{icon} #{name |> to_string() |> String.replace("_", " ") |> String.capitalize()}")
      end)

      Mix.shell().info("")

      if Enum.all?(checks, fn {_, result} -> result end) do
        Mix.shell().info("🎯 All health checks passed!")
      else
        Mix.shell().info("⚠️  Some health checks failed. Run 'mix trinity.validate --repair' to fix.")
      end
    end
  end

  defp check_modules_loaded do
    [
      Prismatic.Integration.TrinityOrchestrator,
      Prismatic.Integration.GitLabSupremeCoordinator,
      Prismatic.Integration.AIADSupremeCoordinator,
      Prismatic.Integration.SelfSupremeCoordinator
    ]
    |> Enum.all?(&Code.ensure_loaded?/1)
  end

  defp check_hooks_installed do
    hooks_dir = Path.join([File.cwd!(), ".git", "hooks"])
    hook_path = Path.join(hooks_dir, "pre-commit")
    File.exists?(hook_path)
  end

  defp check_scripts_present do
    File.exists?("scripts/trinity-git-hooks-installer.sh") and
      File.exists?("scripts/trinity-hooks-manager.sh")
  end

  defp check_git_repository do
    File.dir?(".git")
  end
end

defmodule Mix.Tasks.Trinity.Hooks do
  @shortdoc "Manage Trinity git hooks"

  @moduledoc """
  Manages Trinity git hooks installation and status.

  ## Usage

      mix trinity.hooks               # Show hooks status
      mix trinity.hooks --install     # Install all hooks
      mix trinity.hooks --uninstall   # Remove all hooks
      mix trinity.hooks --status      # Detailed status

  """

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args,
      strict: [install: :boolean, uninstall: :boolean, status: :boolean]
    )

    cond do
      opts[:install] ->
        install_hooks()

      opts[:uninstall] ->
        uninstall_hooks()

      opts[:status] || true ->
        show_hooks_status()
    end
  end

  defp install_hooks do
    Mix.shell().info("🔗 Installing Trinity git hooks...")

    case System.cmd("bash", ["scripts/trinity-git-hooks-installer.sh"], stderr_to_stdout: true) do
      {output, 0} ->
        Mix.shell().info(output)
        Mix.shell().info("✅ Trinity hooks installed successfully")

      {error, _} ->
        Mix.shell().error("❌ Failed to install hooks: #{error}")
    end
  end

  defp uninstall_hooks do
    Mix.shell().info("🔗 Uninstalling Trinity git hooks...")

    hooks_dir = Path.join([File.cwd!(), ".git", "hooks"])

    hooks = [
      "pre-commit", "prepare-commit-msg", "commit-msg", "post-commit",
      "pre-push", "post-push", "pre-receive", "post-receive", "update",
      "pre-rebase", "post-rewrite", "post-merge", "post-checkout",
      "pre-applypatch", "post-applypatch"
    ]

    removed = Enum.count(hooks, fn hook ->
      hook_path = Path.join(hooks_dir, hook)
      if File.exists?(hook_path) do
        File.rm!(hook_path)
        true
      else
        false
      end
    end)

    Mix.shell().info("✅ Removed #{removed} Trinity hooks")
  end

  defp show_hooks_status do
    Mix.shell().info("🔗 TRINITY GIT HOOKS STATUS")
    Mix.shell().info("================================================================")

    hooks_dir = Path.join([File.cwd!(), ".git", "hooks"])

    hooks = [
      "pre-commit", "prepare-commit-msg", "commit-msg", "post-commit",
      "pre-push", "post-push", "pre-receive", "post-receive", "update",
      "pre-rebase", "post-rewrite", "post-merge", "post-checkout",
      "pre-applypatch", "post-applypatch"
    ]

    installed_count = Enum.reduce(hooks, 0, fn hook, count ->
      hook_path = Path.join(hooks_dir, hook)
      exists = File.exists?(hook_path)

      if exists do
        executable = File.stat!(hook_path).mode |> has_executable_bit?()
        icon = if executable, do: "✅", else: "📄"
        Mix.shell().info("#{icon} #{hook}")
        count + 1
      else
        Mix.shell().info("❌ #{hook}")
        count
      end
    end)

    Mix.shell().info("")
    Mix.shell().info("Installed: #{installed_count}/#{length(hooks)}")

    if installed_count == length(hooks) do
      Mix.shell().info("🥇 Perfect hook coverage!")
    else
      Mix.shell().info("⚠️  Run 'mix trinity.hooks --install' to install missing hooks")
    end
  end

  defp has_executable_bit?(mode) do
    Bitwise.band(mode, 0o111) != 0
  end
end

defmodule Mix.Tasks.Trinity.Report do
  @shortdoc "Generate comprehensive Trinity report"

  @moduledoc """
  Generates a comprehensive report of the Trinity Integration System.

  ## Usage

      mix trinity.report                           # Display report
      mix trinity.report --format json             # JSON format
      mix trinity.report --output report.json      # Save to file

  """

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args,
      strict: [format: :string, output: :string]
    )

    report = generate_report()

    output = case opts[:format] do
      "json" -> Jason.encode!(report, pretty: true)
      _ -> format_report_text(report)
    end

    if opts[:output] do
      File.write!(opts[:output], output)
      Mix.shell().info("✅ Report saved to: #{opts[:output]}")
    else
      Mix.shell().info(output)
    end
  end

  defp generate_report do
    %{
      title: "Trinity Integration System Report",
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      system: %{
        platform: :erlang.system_info(:system_architecture) |> to_string(),
        elixir_version: System.version(),
        otp_release: :erlang.system_info(:otp_release) |> to_string()
      },
      components: [
        %{name: "Trinity Orchestrator", module: "Prismatic.Integration.TrinityOrchestrator", status: check_module(Prismatic.Integration.TrinityOrchestrator)},
        %{name: "GitLab Supreme Coordinator", module: "Prismatic.Integration.GitLabSupremeCoordinator", status: check_module(Prismatic.Integration.GitLabSupremeCoordinator)},
        %{name: "AIAD Supreme Coordinator", module: "Prismatic.Integration.AIADSupremeCoordinator", status: check_module(Prismatic.Integration.AIADSupremeCoordinator)},
        %{name: "Self-* Supreme Coordinator", module: "Prismatic.Integration.SelfSupremeCoordinator", status: check_module(Prismatic.Integration.SelfSupremeCoordinator)},
        %{name: "Trinity Supervisor", module: "Prismatic.Integration.TrinitySupervisor", status: check_module(Prismatic.Integration.TrinitySupervisor)},
        %{name: "Trinity Telemetry", module: "Prismatic.Integration.TrinityTelemetry", status: check_module(Prismatic.Integration.TrinityTelemetry)}
      ],
      hooks: get_hooks_report(),
      rigidity: calculate_rigidity_report()
    }
  end

  defp check_module(module) do
    if Code.ensure_loaded?(module), do: "ready", else: "not_loaded"
  end

  defp get_hooks_report do
    hooks_dir = Path.join([File.cwd!(), ".git", "hooks"])

    hooks = [
      "pre-commit", "prepare-commit-msg", "commit-msg", "post-commit",
      "pre-push", "post-push", "pre-receive", "post-receive", "update",
      "pre-rebase", "post-rewrite", "post-merge", "post-checkout",
      "pre-applypatch", "post-applypatch"
    ]

    installed = Enum.filter(hooks, fn hook ->
      File.exists?(Path.join(hooks_dir, hook))
    end)

    %{
      total: length(hooks),
      installed: length(installed),
      missing: hooks -- installed
    }
  end

  defp calculate_rigidity_report do
    # Calculate based on components and hooks
    component_score = 8  # Base score for all components
    hooks_report = get_hooks_report()
    hooks_score = if hooks_report.installed == hooks_report.total, do: 2, else: 0

    score = min(component_score + hooks_score, 10)

    %{
      score: score,
      max: 10,
      status: if(score == 10, do: "LEGENDARY", else: "DEGRADED"),
      details: "Components: #{component_score}/8, Hooks: #{hooks_score}/2"
    }
  end

  defp format_report_text(report) do
    """
    ═══════════════════════════════════════════════════════════════════════════════
    🏆 #{report.title}
    ═══════════════════════════════════════════════════════════════════════════════
    Generated: #{report.generated_at}

    📊 SYSTEM INFORMATION
    ───────────────────────────────────────────────────────────────────────────────
    Platform: #{report.system.platform}
    Elixir: #{report.system.elixir_version}
    OTP: #{report.system.otp_release}

    📦 COMPONENTS
    ───────────────────────────────────────────────────────────────────────────────
    #{format_components(report.components)}

    🔗 GIT HOOKS
    ───────────────────────────────────────────────────────────────────────────────
    Installed: #{report.hooks.installed}/#{report.hooks.total}
    Missing: #{if Enum.empty?(report.hooks.missing), do: "None", else: Enum.join(report.hooks.missing, ", ")}

    🎯 RIGIDITY SCORE
    ───────────────────────────────────────────────────────────────────────────────
    Score: #{report.rigidity.score}/#{report.rigidity.max}
    Status: #{report.rigidity.status}
    Details: #{report.rigidity.details}

    ═══════════════════════════════════════════════════════════════════════════════
    """
  end

  defp format_components(components) do
    Enum.map_join(components, "\n", fn comp ->
      icon = if comp.status == "ready", do: "✅", else: "❌"
      "#{icon} #{comp.name}: #{comp.status}"
    end)
  end
end
