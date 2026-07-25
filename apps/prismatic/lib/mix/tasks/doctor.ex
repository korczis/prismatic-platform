defmodule Mix.Tasks.Prismatic.Doctor do
  @moduledoc """
  Comprehensive platform diagnostics and health check.

  Performs deep analysis of the platform configuration, dependencies,
  services, and overall health to identify issues and misconfigurations.

  ## Usage

      mix doctor              # Full diagnostic
      mix doctor --quick      # Quick checks only
      mix doctor --fix        # Attempt auto-fixes
      mix doctor --json       # JSON output

  ## Diagnostic Categories

  1. **Environment**: Elixir/OTP versions, system resources
  2. **Dependencies**: Compilation, conflicts, security
  3. **Configuration**: Config files, environment variables
  4. **Services**: Database, Redis, Meilisearch connectivity
  5. **Files**: Permissions, disk space, temp files
  6. **Platform**: AIAD, MCP, quality gates

  ## Exit Codes

  - 0: All checks passed
  - 1: Warnings present
  - 2: Critical issues found
  """

  use Mix.Task

  @shortdoc "Comprehensive platform diagnostics"

  @switches [
    quick: :boolean,
    fix: :boolean,
    json: :boolean,
    verbose: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    # OptionParser returns a Keyword list; convert once so the existing
    # Map.get(opts, ...) accessors below operate on the expected shape.
    # Without this conversion the task crashed with BadMapError on every invocation.
    opts = args |> OptionParser.parse(switches: @switches) |> elem(0) |> Map.new()

    unless Map.get(opts, :json) do
      IO.puts("")
      IO.puts("\e[1;35m🩺 PLATFORM DOCTOR\e[0m")
      IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")
      IO.puts("")
    end

    start_time = System.monotonic_time(:millisecond)

    checks =
      if Map.get(opts, :quick) do
        [
          {"Elixir Version", &check_elixir_version/1},
          {"Dependencies", &check_deps_compiled/1},
          {"Configuration", &check_config_files/1},
          {"Disk Space", &check_disk_space/1}
        ]
      else
        [
          {"Elixir Version", &check_elixir_version/1},
          {"OTP Version", &check_otp_version/1},
          {"System Resources", &check_system_resources/1},
          {"Dependencies", &check_deps_compiled/1},
          {"Dep Conflicts", &check_dep_conflicts/1},
          {"Configuration", &check_config_files/1},
          {"Environment Vars", &check_env_vars/1},
          {"Database", &check_database/1},
          {"Redis", &check_redis/1},
          {"Meilisearch", &check_meilisearch/1},
          {"Disk Space", &check_disk_space/1},
          {"Temp Files", &check_temp_files/1},
          {"AIAD Index", &check_aiad_index/1},
          {"Quality Gates", &check_quality_gates/1},
          {"Git Status", &check_git_status/1}
        ]
      end

    results =
      Enum.map(checks, fn {name, check_fn} ->
        unless Map.get(opts, :json) do
          IO.write("  Checking #{name}...")
        end

        result = check_fn.(opts)

        unless Map.get(opts, :json) do
          {icon, _color} = status_display(result)
          IO.puts(" #{icon}")
        end

        {name, result}
      end)

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    output = %{
      checks: Map.new(results),
      summary: summarize_checks(results),
      duration_ms: duration,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    if Map.get(opts, :json) do
      IO.puts(Jason.encode!(output, pretty: true))
    else
      output_summary(output, opts)
    end

    if Map.get(opts, :fix) do
      attempt_fixes(results, opts)
    end

    determine_exit_code(results)
  end

  # Environment checks
  defp check_elixir_version(_opts) do
    version = System.version()
    {major, minor, _patch} = parse_version(version)

    cond do
      major >= 1 && minor >= 15 ->
        {:ok, %{version: version, status: "supported"}}

      major >= 1 && minor >= 12 ->
        {:warn, %{version: version, status: "outdated", message: "Consider upgrading to 1.15+"}}

      true ->
        {:error, %{version: version, status: "unsupported", message: "Elixir 1.12+ required"}}
    end
  end

  defp check_otp_version(_opts) do
    otp_release = :erlang.system_info(:otp_release) |> to_string()
    otp_version = String.to_integer(otp_release)

    cond do
      otp_version >= 25 ->
        {:ok, %{version: otp_release, status: "supported"}}

      otp_version >= 23 ->
        {:warn, %{version: otp_release, status: "outdated", message: "Consider OTP 25+"}}

      true ->
        {:error, %{version: otp_release, status: "unsupported", message: "OTP 23+ required"}}
    end
  end

  defp check_system_resources(_opts) do
    schedulers = System.schedulers_online()
    # Erlang VM memory starts small and grows dynamically - not a useful startup metric
    vm_memory_mb = div(:erlang.memory(:total), 1_048_576)

    # Focus on schedulers as the primary constraint (reflects CPU cores)
    cond do
      schedulers >= 4 ->
        {:ok, %{schedulers: schedulers, vm_memory_mb: vm_memory_mb, status: "adequate"}}

      schedulers >= 2 ->
        {:warn, %{schedulers: schedulers, vm_memory_mb: vm_memory_mb, status: "limited"}}

      true ->
        {:error, %{schedulers: schedulers, vm_memory_mb: vm_memory_mb, status: "insufficient"}}
    end
  end

  # Dependency checks
  defp check_deps_compiled(_opts) do
    build_path = Path.join([File.cwd!(), "_build", "dev", "lib"])

    if File.dir?(build_path) do
      deps = File.ls!(build_path)
      {:ok, %{count: length(deps), status: "compiled"}}
    else
      {:error, %{count: 0, status: "not_compiled", fix: "mix deps.get && mix compile"}}
    end
  rescue
    # File.cwd!/0 and File.ls!/1 both raise File.Error on failure
    # (e.g. cwd deleted, permission denied listing _build/dev/lib).
    _e in [File.Error] -> {:error, %{status: "check_failed"}}
  end

  defp check_dep_conflicts(_opts) do
    case System.cmd("mix", ["deps"], stderr_to_stdout: true) do
      {output, 0} ->
        conflicts =
          output
          |> String.split("\n")
          |> Enum.filter(&String.contains?(&1, "conflict"))

        if Enum.empty?(conflicts) do
          {:ok, %{conflicts: 0, status: "no_conflicts"}}
        else
          {:warn, %{conflicts: length(conflicts), status: "has_conflicts"}}
        end

      _ ->
        {:skip, %{status: "check_failed"}}
    end
  rescue
    # System.cmd/3 raises ErlangError (:enoent, wrapping :os.find_executable
    # failure) when the "mix" executable can't be located on PATH.
    _e in [ErlangError] -> {:skip, %{status: "check_failed"}}
  end

  # Configuration checks
  defp check_config_files(_opts) do
    required_files = [
      "config/config.exs",
      "config/dev.exs",
      "config/prod.exs",
      "config/runtime.exs"
    ]

    missing =
      required_files
      |> Enum.reject(&File.exists?/1)

    if Enum.empty?(missing) do
      {:ok, %{status: "all_present", files: length(required_files)}}
    else
      {:warn, %{status: "missing_files", missing: missing}}
    end
  end

  defp check_env_vars(_opts) do
    critical_vars = [
      {"DATABASE_URL", false},
      {"SECRET_KEY_BASE", false},
      {"PHX_HOST", false}
    ]

    missing =
      critical_vars
      |> Enum.filter(fn {var, required} ->
        required && System.get_env(var) == nil
      end)
      |> Enum.map(fn {var, _} -> var end)

    set_count =
      critical_vars
      |> Enum.count(fn {var, _} -> System.get_env(var) != nil end)

    if Enum.empty?(missing) do
      {:ok, %{status: "configured", set: set_count, total: length(critical_vars)}}
    else
      {:warn, %{status: "missing_vars", missing: missing}}
    end
  end

  # Service checks
  defp check_database(_opts) do
    case System.cmd("pg_isready", ["-h", "localhost", "-p", "5432"], stderr_to_stdout: true) do
      {_, 0} ->
        {:ok, %{status: "connected", host: "localhost", port: 5432}}

      _ ->
        {:warn, %{status: "not_available", message: "PostgreSQL not responding"}}
    end
  rescue
    # System.cmd/3 raises ErlangError (:enoent) when "pg_isready" isn't on PATH.
    _e in [ErlangError] -> {:skip, %{status: "pg_isready not found"}}
  end

  defp check_redis(_opts) do
    case System.cmd("redis-cli", ["ping"], stderr_to_stdout: true) do
      {"PONG\n", 0} ->
        {:ok, %{status: "connected"}}

      _ ->
        {:info, %{status: "not_available", message: "Redis not running (optional)"}}
    end
  rescue
    # System.cmd/3 raises ErlangError (:enoent) when "redis-cli" isn't on PATH.
    _e in [ErlangError] -> {:skip, %{status: "redis-cli not found"}}
  end

  defp check_meilisearch(_opts) do
    case System.cmd("curl", ["-s", "http://localhost:7700/health"], stderr_to_stdout: true) do
      {output, 0} ->
        if String.contains?(output, "available") do
          {:ok, %{status: "healthy"}}
        else
          {:info, %{status: "not_healthy", message: "Meilisearch not healthy"}}
        end

      _ ->
        {:info, %{status: "not_available", message: "Meilisearch not running (optional)"}}
    end
  rescue
    # System.cmd/3 raises ErlangError (:enoent) when "curl" isn't on PATH.
    _e in [ErlangError] -> {:skip, %{status: "curl not found"}}
  end

  # File system checks
  defp check_disk_space(_opts) do
    case System.cmd("df", ["-h", "."], stderr_to_stdout: true) do
      {output, 0} ->
        lines = String.split(output, "\n")

        case Enum.at(lines, 1) do
          nil ->
            {:skip, %{status: "parse_error"}}

          line ->
            parts = String.split(line)
            available = Enum.at(parts, 3, "0")

            use_percent =
              Enum.at(parts, 4, "0%") |> String.replace("%", "") |> String.to_integer()

            cond do
              use_percent < 85 ->
                {:ok, %{available: available, use_percent: use_percent, status: "adequate"}}

              use_percent < 97 ->
                {:warn, %{available: available, use_percent: use_percent, status: "low"}}

              true ->
                {:error, %{available: available, use_percent: use_percent, status: "critical"}}
            end
        end

      _ ->
        {:skip, %{status: "check_failed"}}
    end
  rescue
    # System.cmd/3 raises ErlangError (:enoent) when "df" isn't on PATH; the
    # use_percent parsing (String.to_integer/1 on a non-numeric "%" field,
    # e.g. "-" on some filesystems) raises ArgumentError (badarg).
    _e in [ErlangError, ArgumentError] -> {:skip, %{status: "check_failed"}}
  end

  defp check_temp_files(_opts) do
    temp_dirs = [
      Path.join([File.cwd!(), "_build"]),
      Path.join([File.cwd!(), "deps"]),
      Path.join([File.cwd!(), ".elixir_ls"])
    ]

    total_size =
      temp_dirs
      |> Enum.filter(&File.dir?/1)
      |> Enum.map(&dir_size/1)
      |> Enum.sum()

    size_mb = div(total_size, 1_048_576)

    cond do
      size_mb < 500 ->
        {:ok, %{size_mb: size_mb, status: "normal"}}

      size_mb < 2000 ->
        {:info, %{size_mb: size_mb, status: "large", fix: "mix cache.smart --execute"}}

      true ->
        {:warn,
         %{size_mb: size_mb, status: "very_large", fix: "mix cache.smart --force --execute"}}
    end
  end

  defp dir_size(path) do
    case System.cmd("du", ["-sb", path], stderr_to_stdout: true) do
      {output, 0} ->
        output |> String.split() |> List.first() |> String.to_integer()

      _ ->
        0
    end
  rescue
    # System.cmd/3 raises ErlangError (:enoent) when "du" isn't on PATH;
    # List.first(String.split(output))/String.to_integer parsing raises
    # FunctionClauseError on nil (empty output) or ArgumentError (badarg)
    # on a non-numeric token.
    _e in [ErlangError, FunctionClauseError, ArgumentError] -> 0
  end

  # Platform checks
  defp check_aiad_index(_opts) do
    index_path = Path.join([File.cwd!(), ".aiad", "cross-references.json"])

    if File.exists?(index_path) do
      case File.stat(index_path) do
        {:ok, %{size: size, mtime: mtime}} ->
          age_hours = div(System.os_time(:second) - to_unix(mtime), 3600)

          cond do
            age_hours < 24 && size > 1000 ->
              {:ok, %{status: "fresh", age_hours: age_hours}}

            age_hours < 168 ->
              {:info, %{status: "stale", age_hours: age_hours, fix: "./.aiad/bin/aiad index"}}

            true ->
              {:warn, %{status: "outdated", age_hours: age_hours, fix: "./.aiad/bin/aiad index"}}
          end

        _ ->
          {:error, %{status: "unreadable"}}
      end
    else
      {:warn, %{status: "missing", fix: "./.aiad/bin/aiad index"}}
    end
  end

  defp check_quality_gates(_opts) do
    case System.cmd("mix", ["quality.gates", "--check"],
           stderr_to_stdout: true,
           env: [{"MIX_QUIET", "1"}]
         ) do
      {_output, 0} ->
        {:ok, %{status: "passing"}}

      {output, _} ->
        violations =
          output
          |> String.split("\n")
          |> Enum.count(&String.contains?(&1, "violation"))

        {:warn, %{status: "violations", count: violations}}
    end
  rescue
    # System.cmd/3 raises ErlangError (:enoent) when "mix" isn't on PATH.
    _e in [ErlangError] -> {:skip, %{status: "check_failed"}}
  end

  defp check_git_status(_opts) do
    case System.cmd("git", ["status", "--porcelain"], stderr_to_stdout: true) do
      {"", 0} ->
        {:ok, %{status: "clean", changes: 0}}

      {output, 0} ->
        changes = output |> String.split("\n") |> Enum.reject(&(&1 == "")) |> length()
        {:info, %{status: "uncommitted", changes: changes}}

      _ ->
        {:skip, %{status: "not_git_repo"}}
    end
  rescue
    # System.cmd/3 raises ErlangError (:enoent) when "git" isn't on PATH.
    _e in [ErlangError] -> {:skip, %{status: "git not available"}}
  end

  # Helpers
  defp parse_version(version) do
    parts = String.split(version, ".")
    major = Enum.at(parts, 0, "0") |> String.to_integer()
    minor = Enum.at(parts, 1, "0") |> String.to_integer()
    patch = Enum.at(parts, 2, "0") |> String.split("-") |> List.first() |> String.to_integer()
    {major, minor, patch}
  end

  defp to_unix({{y, m, d}, {h, min, s}}) do
    NaiveDateTime.new!(y, m, d, h, min, s)
    |> DateTime.from_naive!("Etc/UTC")
    |> DateTime.to_unix()
  end

  defp status_display({:ok, _}), do: {"✅", "32"}
  defp status_display({:info, _}), do: {"ℹ️ ", "34"}
  defp status_display({:warn, _}), do: {"⚠️ ", "33"}
  defp status_display({:error, _}), do: {"❌", "31"}
  defp status_display({:skip, _}), do: {"⏭️ ", "90"}
  defp status_display(_), do: {"❓", "90"}

  defp summarize_checks(results) do
    counts =
      Enum.reduce(results, %{ok: 0, info: 0, warn: 0, error: 0, skip: 0}, fn
        {_, {:ok, _}}, acc -> Map.update!(acc, :ok, &(&1 + 1))
        {_, {:info, _}}, acc -> Map.update!(acc, :info, &(&1 + 1))
        {_, {:warn, _}}, acc -> Map.update!(acc, :warn, &(&1 + 1))
        {_, {:error, _}}, acc -> Map.update!(acc, :error, &(&1 + 1))
        {_, {:skip, _}}, acc -> Map.update!(acc, :skip, &(&1 + 1))
        _, acc -> acc
      end)

    health =
      cond do
        counts.error > 0 -> :critical
        counts.warn > 0 -> :degraded
        true -> :healthy
      end

    Map.put(counts, :health, health)
  end

  defp output_summary(output, _opts) do
    IO.puts("")
    IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")

    s = output.summary

    health_display =
      case s.health do
        :healthy -> "\e[32mHEALTHY\e[0m"
        :degraded -> "\e[33mDEGRADED\e[0m"
        :critical -> "\e[31mCRITICAL\e[0m"
      end

    IO.puts("  Platform Health: #{health_display}")

    IO.puts(
      "  ✅ #{s.ok} passed  ⚠️  #{s.warn} warnings  ❌ #{s.error} errors  ⏭️  #{s.skip} skipped"
    )

    IO.puts("  Duration: #{output.duration_ms}ms")
    IO.puts("")
  end

  defp attempt_fixes(results, _opts) do
    fixes =
      results
      |> Enum.filter(fn {_, {status, data}} ->
        status in [:warn, :error] && Map.has_key?(data, :fix)
      end)
      |> Enum.map(fn {name, {_, data}} -> {name, data.fix} end)

    if Enum.empty?(fixes) do
      IO.puts("  \e[32m✓\e[0m No auto-fixes available")
    else
      IO.puts("\e[1m🔧 Attempting fixes:\e[0m")

      Enum.each(fixes, fn {name, fix_cmd} ->
        IO.puts("  → #{name}: #{fix_cmd}")
      end)

      IO.puts("")
      IO.puts("  \e[33m⚠️  Run the above commands manually to fix issues\e[0m")
    end

    IO.puts("")
  end

  defp determine_exit_code(results) do
    has_errors = Enum.any?(results, fn {_, {status, _}} -> status == :error end)
    has_warnings = Enum.any?(results, fn {_, {status, _}} -> status == :warn end)

    cond do
      has_errors -> System.halt(2)
      has_warnings -> :ok
      true -> :ok
    end
  end
end
