defmodule Mix.Tasks.Prismatic.Mcp.Doctor do
  @moduledoc """
  Diagnose the MCP service: module loadability, daemon state, tool registry,
  audit log, env configuration, and `.mcp.json` presence.

  Exits non-zero if any FAIL check is detected (CI/script friendly).

  ## Usage

      mix prismatic.mcp.doctor
      mix prismatic.mcp.doctor --json
  """
  use Mix.Task

  @shortdoc "Diagnose the Prismatic MCP service surface"

  @switches [json: :boolean]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    Mix.Task.run("app.config")
    Application.ensure_all_started(:prismatic_mcp)

    checks = run_checks()
    fail_count = Enum.count(checks, &(&1.status == :fail))

    if opts[:json] do
      emit_json(checks, fail_count)
    else
      print_human(checks, fail_count)
    end

    if fail_count > 0, do: exit({:shutdown, 1}), else: :ok
  end

  defp emit_json(checks, fail_count) do
    serializable = Enum.map(checks, &serialize_check/1)

    %{checks: serializable, fail_count: fail_count}
    |> Jason.encode!(pretty: true)
    |> IO.puts()
  end

  defp serialize_check(check) do
    Map.update!(check, :status, &Atom.to_string/1)
  end

  ## ─── checks ──────────────────────────────────────────────────────────

  defp run_checks do
    [
      check_module_loaded(Prismatic.MCP.Server, "prismatic_mcp app + Server module"),
      check_module_loaded(Prismatic.MCP.Executor, "Executor module"),
      check_module_loaded(Prismatic.MCP.ConfigGenerator, "ConfigGenerator module"),
      check_tool_registry(),
      check_audit_log(),
      check_daemon(),
      check_pid_file(),
      check_env_vars(),
      check_token_config(),
      check_profile_config(),
      check_mcp_json_file(),
      check_well_known_route()
    ]
  end

  defp check_module_loaded(mod, label) do
    if Code.ensure_loaded?(mod) do
      ok(label, "loaded")
    else
      fail(label, "not loaded — is :prismatic_mcp started?")
    end
  end

  defp check_tool_registry do
    if Code.ensure_loaded?(Prismatic.MCP.Executor) and
         function_exported?(Prismatic.MCP.Executor, :list_tools, 1) do
      try do
        tools = Prismatic.MCP.Executor.list_tools([])
        count = length(tools)

        cond do
          count == 0 ->
            warn("Tool registry", "0 tools registered — Foundation may not be loaded")

          count < 5 ->
            warn("Tool registry", "only #{count} tools — expected ≥ 5 (foundation pack)")

          true ->
            ok("Tool registry", "#{count} tools available")
        end
      rescue
        e in [ArgumentError, RuntimeError, UndefinedFunctionError, FunctionClauseError] ->
          fail("Tool registry", "list_tools/1 crashed: #{Exception.message(e)}")
      end
    else
      fail("Tool registry", "Executor.list_tools/1 not exported")
    end
  end

  defp check_audit_log do
    case Process.whereis(Prismatic.MCP.AuditLog) do
      nil ->
        warn("Audit log", "AuditLog GenServer not running — audits will be silently dropped")

      _pid ->
        ok("Audit log", "GenServer alive")
    end
  end

  defp check_daemon do
    case Process.whereis(Prismatic.MCP.Daemon) do
      nil ->
        info(
          "Daemon",
          "not running (this is normal for one-shot mode; start with `mix mcp.daemon start`)"
        )

      _pid ->
        case Prismatic.MCP.Daemon.health() do
          {:ok, _h} -> ok("Daemon", "running and healthy")
          {:error, reason} -> fail("Daemon", "running but unhealthy: #{inspect(reason)}")
        end
    end
  end

  defp check_pid_file do
    pid_file = System.get_env("PRISMATIC_MCP_PID_FILE") || "/tmp/prismatic-mcp.pid"

    case File.read(pid_file) do
      {:ok, content} ->
        pid = content |> String.trim() |> String.to_integer()

        if process_alive?(pid) do
          ok("PID file", "#{pid_file} -> #{pid} (alive)")
        else
          warn(
            "PID file",
            "#{pid_file} -> #{pid} (DEAD — stale, will be auto-cleaned on next start)"
          )
        end

      {:error, :enoent} ->
        info("PID file", "#{pid_file} (none — daemon not started)")

      {:error, reason} ->
        warn("PID file", "#{pid_file} unreadable: #{inspect(reason)}")
    end
  rescue
    e in [ArgumentError, File.Error] ->
      warn("PID file", "could not parse: #{Exception.message(e)}")
  end

  defp check_env_vars do
    vars = [
      "PRISMATIC_MCP_ENABLED",
      "PRISMATIC_MCP_BIND",
      "PRISMATIC_MCP_PORT",
      "PRISMATIC_MCP_TOKEN",
      "PRISMATIC_MCP_PROFILE",
      "START_PRISMATIC_API",
      "API_SERVICE_ENABLED",
      "PRISMATIC_MCP_ALLOW_EXTERNAL"
    ]

    set =
      Enum.map(vars, fn v ->
        value = System.get_env(v)
        masked = mask(v, value)
        "  #{v}=#{masked}"
      end)

    info("Env vars", "see below\n" <> Enum.join(set, "\n"))
  end

  defp check_token_config do
    case System.get_env("PRISMATIC_MCP_TOKEN") do
      nil ->
        warn(
          "Token",
          "PRISMATIC_MCP_TOKEN not set — HTTP MCP endpoints are unauthenticated. " <>
            "OK for loopback dev; set this in production."
        )

      "" ->
        warn("Token", "PRISMATIC_MCP_TOKEN is empty — treat as not set")

      _ ->
        ok("Token", "PRISMATIC_MCP_TOKEN configured (length redacted)")
    end
  end

  defp check_profile_config do
    case System.get_env("PRISMATIC_MCP_PROFILE") do
      nil -> info("Profile", "defaults to read_only")
      "read_only" -> ok("Profile", "read_only")
      "full_access" -> ok("Profile", "full_access (mutating tools allowed)")
      other -> fail("Profile", "invalid value: #{inspect(other)} (must be read_only|full_access)")
    end
  end

  defp check_mcp_json_file do
    path = Path.join(File.cwd!(), ".mcp.json")

    case File.read(path) do
      {:ok, body} ->
        case Jason.decode(body) do
          {:ok, %{"mcpServers" => servers}} when is_map(servers) ->
            count = map_size(servers)
            ok(".mcp.json", "#{path} (#{count} server entries)")

          {:ok, _} ->
            warn(".mcp.json", "#{path} valid JSON but missing 'mcpServers' key")

          {:error, reason} ->
            fail(".mcp.json", "#{path} present but invalid JSON: #{inspect(reason)}")
        end

      {:error, :enoent} ->
        info(".mcp.json", "not found at #{path} (run `mix prismatic.mcp.generate_config`)")

      {:error, reason} ->
        warn(".mcp.json", "could not read #{path}: #{inspect(reason)}")
    end
  end

  defp check_well_known_route do
    if Code.ensure_loaded?(PrismaticApi.Router) do
      ok("API route registration", "PrismaticApi.Router loaded (compile-time MCP routes present)")
    else
      warn(
        "API route registration",
        "PrismaticApi.Router not loaded — start API to expose /.well-known/mcp"
      )
    end
  end

  ## ─── output helpers ──────────────────────────────────────────────────

  defp print_human(checks, fail_count) do
    IO.puts("\nPrismatic MCP Doctor")
    IO.puts(String.duplicate("=", 64))

    Enum.each(checks, fn check ->
      glyph =
        case check.status do
          :ok -> "OK  "
          :warn -> "WARN"
          :fail -> "FAIL"
          :info -> "INFO"
        end

      IO.puts(" [#{glyph}] #{check.name}: #{check.detail}")
    end)

    IO.puts(String.duplicate("=", 64))

    if fail_count > 0 do
      IO.puts(" #{fail_count} FAIL check(s). Address them before running MCP service.")
    else
      IO.puts(" All critical checks passing.")
    end

    IO.puts("")
  end

  defp ok(name, detail), do: %{status: :ok, name: name, detail: detail}
  defp warn(name, detail), do: %{status: :warn, name: name, detail: detail}
  defp fail(name, detail), do: %{status: :fail, name: name, detail: detail}
  defp info(name, detail), do: %{status: :info, name: name, detail: detail}

  defp mask("PRISMATIC_MCP_TOKEN", nil), do: "(unset)"
  defp mask("PRISMATIC_MCP_TOKEN", ""), do: "(empty)"
  defp mask("PRISMATIC_MCP_TOKEN", _), do: "***REDACTED***"
  defp mask(_, nil), do: "(unset)"
  defp mask(_, value), do: value

  defp process_alive?(pid) when is_integer(pid) and pid > 0 do
    case System.cmd("kill", ["-0", Integer.to_string(pid)], stderr_to_stdout: true) do
      {_, 0} -> true
      _ -> false
    end
  rescue
    ErlangError -> false
  end
end
