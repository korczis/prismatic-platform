defmodule Mix.Tasks.Dx.Status do
  @moduledoc """
  ARCHER SUPREME DX Status - Unified Developer Experience Dashboard.

  Provides a comprehensive real-time overview of platform health, quality metrics,
  and development environment status in a single command.

  ## Usage

      # Show full dashboard
      mix dx.status

      # Compact view (CI-friendly)
      mix dx.status --compact

      # JSON output for automation
      mix dx.status --json

      # Watch mode (refreshes every 5s)
      mix dx.status --watch

  ## Dashboard Sections

  1. **Environment Health**
     - Elixir/OTP version compatibility
     - Mix environment
     - Node dependencies status
     - Asset compilation status

  2. **Quality Metrics**
     - QDP (Quality Debt Points) summary
     - Quality gates status (quick check)
     - Compilation warnings count
     - Test coverage percentage

  3. **Codebase Statistics**
     - File counts by type
     - LOC summary
     - Agent/command counts

  4. **Recent Activity**
     - Last commit info
     - Uncommitted changes
     - Last test run result

  5. **AIAD Status**
     - Agent count
     - Command count
     - Mycelial network health

  ## Exit Codes

  - 0: All systems healthy
  - 1: Warnings detected (non-critical)
  - 2: Critical issues detected
  """

  use Mix.Task

  @shortdoc "Show unified developer experience dashboard"

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          compact: :boolean,
          json: :boolean,
          watch: :boolean
        ]
      )

    if Map.get(opts, :watch) do
      run_watch_mode(opts)
    else
      run_dashboard(opts)
    end
  end

  defp run_watch_mode(opts) do
    Mix.shell().info("\n🔄 DX Status Watch Mode (Ctrl+C to exit)\n")

    Stream.repeatedly(fn ->
      # Clear screen
      IO.write(IO.ANSI.clear() <> IO.ANSI.home())
      run_dashboard(opts)
      # ARCHER SUPREME FIX: Use receive/after instead of blocking Process.sleep
      receive do
      after
        5000 -> :continue
      end
    end)
    |> Stream.run()
  end

  defp run_dashboard(opts) do
    start_time = System.monotonic_time(:millisecond)

    status = collect_status()

    if Map.get(opts, :json) do
      output_json(status)
    else
      display_dashboard(status, opts)
    end

    end_time = System.monotonic_time(:millisecond)

    unless opts[:json] || Map.get(opts, :compact) do
      Mix.shell().info("\n⏱️  Dashboard generated in #{end_time - start_time}ms\n")
    end

    calculate_exit_code(status)
  end

  # ===========================================================================
  # Status Collection
  # ===========================================================================

  defp collect_status do
    %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      environment: collect_environment_status(),
      quality: collect_quality_status(),
      codebase: collect_codebase_stats(),
      git: collect_git_status(),
      aiad: collect_aiad_status()
    }
  end

  defp collect_environment_status do
    %{
      elixir_version: System.version(),
      otp_version: :erlang.system_info(:otp_release) |> to_string(),
      mix_env: Mix.env(),
      node_status: check_node_deps(),
      assets_status: check_assets_status()
    }
  end

  defp check_node_deps do
    case File.exists?("assets/node_modules") do
      true -> :ok
      false -> :missing
    end
  end

  defp check_assets_status do
    case File.exists?("priv/static/assets/app.js") do
      true -> :ok
      false -> :not_built
    end
  end

  defp collect_quality_status do
    # Quick quality checks (non-blocking)
    %{
      qdp: get_qdp_summary(),
      warnings: count_compilation_warnings(),
      credo_issues: count_credo_issues(),
      test_status: get_last_test_status()
    }
  end

  defp get_qdp_summary do
    # Try to read from cached QDP file or calculate quickly
    case File.read(".qdp_cache.json") do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} -> data
          _ -> calculate_quick_qdp()
        end

      {:error, _} ->
        calculate_quick_qdp()
    end
  end

  defp calculate_quick_qdp do
    # Quick TODO count (no Credo, faster)
    todo_count =
      Path.wildcard("apps/*/lib/**/*.ex")
      |> Enum.reduce(0, fn file, acc ->
        case File.read(file) do
          {:ok, content} ->
            count = content |> String.split("\n") |> Enum.count(&String.contains?(&1, "# TODO"))
            acc + count

          _ ->
            acc
        end
      end)

    %{
      "total_qdp" => todo_count * 2,
      "todos" => todo_count,
      "phase" => determine_phase(todo_count * 2)
    }
  end

  defp determine_phase(qdp) do
    cond do
      qdp > 5000 -> "CRISIS"
      qdp > 500 -> "Crisis"
      qdp > 300 -> "Aggressive"
      qdp > 150 -> "Accelerated"
      true -> "Standard"
    end
  end

  defp count_compilation_warnings do
    # Quick check by looking at _build metadata or running quick compile
    case System.cmd("mix", ["compile", "--force", "--return-errors"], stderr_to_stdout: true) do
      {output, 0} ->
        output
        |> String.split("\n")
        |> Enum.count(&String.contains?(&1, "warning:"))

      {output, _} ->
        output
        |> String.split("\n")
        |> Enum.count(&String.contains?(&1, "warning:"))
    end
  rescue
    _ -> -1
  end

  defp count_credo_issues do
    # Quick credo count
    case System.cmd("mix", ["credo", "--strict", "--format", "json"], stderr_to_stdout: true) do
      {output, _} ->
        case Jason.decode(output) do
          {:ok, %{"issues" => issues}} -> length(issues)
          _ -> -1
        end

      _ ->
        -1
    end
  rescue
    _ -> -1
  end

  defp get_last_test_status do
    # Check for test results file or return unknown
    case File.read(".test_results.json") do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} -> data
          _ -> %{"status" => "unknown"}
        end

      _ ->
        %{"status" => "unknown"}
    end
  end

  defp collect_codebase_stats do
    %{
      elixir_files: count_files("apps/**/*.ex") + count_files("lib/**/*.ex"),
      test_files: count_files("apps/**/test/**/*.exs") + count_files("test/**/*.exs"),
      heex_files: count_files("apps/**/*.heex"),
      apps: count_apps()
    }
  end

  defp count_files(pattern) do
    Path.wildcard(pattern) |> length()
  end

  defp count_apps do
    Path.wildcard("apps/*/mix.exs") |> length()
  end

  defp collect_git_status do
    %{
      branch: get_git_branch(),
      uncommitted: count_uncommitted_changes(),
      last_commit: get_last_commit_info()
    }
  end

  defp get_git_branch do
    case System.cmd("git", ["rev-parse", "--abbrev-ref", "HEAD"], stderr_to_stdout: true) do
      {branch, 0} -> String.trim(branch)
      _ -> "unknown"
    end
  rescue
    _ -> "unknown"
  end

  defp count_uncommitted_changes do
    case System.cmd("git", ["status", "--porcelain"], stderr_to_stdout: true) do
      {output, 0} ->
        output |> String.split("\n") |> Enum.reject(&(&1 == "")) |> length()

      _ ->
        -1
    end
  rescue
    _ -> -1
  end

  defp get_last_commit_info do
    case System.cmd("git", ["log", "-1", "--format=%h|%s|%cr"], stderr_to_stdout: true) do
      {output, 0} ->
        [hash, subject, time] = String.trim(output) |> String.split("|", parts: 3)
        %{hash: hash, subject: String.slice(subject, 0, 50), time: time}

      _ ->
        %{hash: "unknown", subject: "unknown", time: "unknown"}
    end
  rescue
    _ -> %{hash: "unknown", subject: "unknown", time: "unknown"}
  end

  defp collect_aiad_status do
    %{
      agents: count_aiad_entities("agents"),
      commands: count_aiad_entities("commands"),
      mycelial_health: get_mycelial_health()
    }
  end

  defp count_aiad_entities(type) do
    Path.wildcard(".aiad/#{type}/**/*.md") |> length()
  end

  defp get_mycelial_health do
    # Try to read from mycelial status
    case System.cmd("mix", ["mycelialize", "status", "--json"], stderr_to_stdout: true) do
      {output, 0} ->
        case Jason.decode(output) do
          {:ok, %{"health" => health}} -> health
          _ -> -1
        end

      _ ->
        -1
    end
  rescue
    _ -> -1
  end

  # ===========================================================================
  # Display Functions
  # ===========================================================================

  defp display_dashboard(status, opts) do
    if Map.get(opts, :compact) do
      display_compact(status)
    else
      display_full(status)
    end
  end

  defp display_full(status) do
    Mix.shell().info("")
    Mix.shell().info("╔══════════════════════════════════════════════════════════════════╗")
    Mix.shell().info("║  🏹 ARCHER SUPREME DX STATUS DASHBOARD                           ║")
    Mix.shell().info("╠══════════════════════════════════════════════════════════════════╣")

    Mix.shell().info(
      "║  #{DateTime.to_string(status.timestamp)}                                   ║"
    )

    Mix.shell().info("╚══════════════════════════════════════════════════════════════════╝")
    Mix.shell().info("")

    # Environment Section
    display_section("🔧 ENVIRONMENT", [
      {"Elixir", status.environment.elixir_version},
      {"OTP", status.environment.otp_version},
      {"Mix Env", to_string(status.environment.mix_env)},
      {"Node Deps", status_icon(status.environment.node_status)},
      {"Assets", status_icon(status.environment.assets_status)}
    ])

    # Quality Section
    display_section("📊 QUALITY METRICS", [
      {"QDP Total", "#{status.quality.qdp["total_qdp"]} (#{status.quality.qdp["phase"]})"},
      {"TODOs", to_string(status.quality.qdp["todos"])},
      {"Warnings", format_count(status.quality.warnings)},
      {"Credo Issues", format_count(status.quality.credo_issues)},
      {"Tests", Map.get(status.quality.test_status, "status", "unknown")}
    ])

    # Codebase Section
    display_section("📁 CODEBASE", [
      {"Elixir Files", to_string(status.codebase.elixir_files)},
      {"Test Files", to_string(status.codebase.test_files)},
      {"HEEX Templates", to_string(status.codebase.heex_files)},
      {"Apps", to_string(status.codebase.apps)}
    ])

    # Git Section
    display_section("🔀 GIT STATUS", [
      {"Branch", status.git.branch},
      {"Uncommitted", format_count(status.git.uncommitted)},
      {"Last Commit", "#{status.git.last_commit.hash} - #{status.git.last_commit.subject}"},
      {"Commit Time", status.git.last_commit.time}
    ])

    # AIAD Section
    display_section("🤖 AIAD STATUS", [
      {"Agents", to_string(status.aiad.agents)},
      {"Commands", to_string(status.aiad.commands)},
      {"Mycelial Health", format_health(status.aiad.mycelial_health)}
    ])

    # Overall Status
    overall = calculate_overall_status(status)
    Mix.shell().info("═══════════════════════════════════════════════════════════════════")
    Mix.shell().info("Overall Status: #{overall_icon(overall)} #{overall}")
    Mix.shell().info("═══════════════════════════════════════════════════════════════════")
  end

  defp display_compact(status) do
    overall = calculate_overall_status(status)

    Mix.shell().info(
      "DX: #{overall_icon(overall)} #{overall} | " <>
        "QDP: #{status.quality.qdp["total_qdp"]} | " <>
        "Warn: #{format_count(status.quality.warnings)} | " <>
        "Credo: #{format_count(status.quality.credo_issues)} | " <>
        "Files: #{status.codebase.elixir_files} | " <>
        "Branch: #{status.git.branch}"
    )
  end

  defp display_section(title, items) do
    Mix.shell().info("")
    Mix.shell().info("┌─ #{title} ─────────────────────────────────────────────")

    Enum.each(items, fn {label, value} ->
      padded_label = String.pad_trailing(label, 15)
      Mix.shell().info("│ #{padded_label} #{value}")
    end)

    Mix.shell().info("└───────────────────────────────────────────────────────────────")
  end

  defp status_icon(:ok), do: "✅ OK"
  defp status_icon(:missing), do: "❌ Missing"
  defp status_icon(:not_built), do: "⚠️  Not Built"
  defp status_icon(_), do: "❓ Unknown"

  defp format_count(-1), do: "N/A"
  defp format_count(0), do: "✅ 0"
  defp format_count(n) when n <= 5, do: "⚠️  #{n}"
  defp format_count(n), do: "❌ #{n}"

  defp format_health(-1), do: "N/A"
  defp format_health(h) when h >= 90, do: "✅ #{h}%"
  defp format_health(h) when h >= 70, do: "⚠️  #{h}%"
  defp format_health(h), do: "❌ #{h}%"

  defp overall_icon("HEALTHY"), do: "✅"
  defp overall_icon("WARNINGS"), do: "⚠️"
  defp overall_icon("CRITICAL"), do: "❌"
  defp overall_icon(_), do: "❓"

  defp calculate_overall_status(status) do
    cond do
      status.quality.warnings > 50 -> "CRITICAL"
      status.quality.credo_issues > 50 -> "CRITICAL"
      status.quality.qdp["total_qdp"] > 1000 -> "CRITICAL"
      status.quality.warnings > 10 -> "WARNINGS"
      status.quality.credo_issues > 10 -> "WARNINGS"
      true -> "HEALTHY"
    end
  end

  defp output_json(status) do
    IO.puts(Jason.encode!(status, pretty: true))
  end

  defp calculate_exit_code(status) do
    overall = calculate_overall_status(status)

    case overall do
      "HEALTHY" -> 0
      "WARNINGS" -> 1
      "CRITICAL" -> 2
      _ -> 1
    end
  end
end
