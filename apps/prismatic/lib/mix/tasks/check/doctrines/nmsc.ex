# NMSC:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Nmsc do
  @moduledoc """
  NMSC (No Mix Subprocess Contention) doctrine enforcement.

  Validates that no auto-startup GenServer module spawns `mix` subprocesses
  via `System.cmd/2` without either:

    1. Config gate via `Application.get_env/3` in supervisor (recommended), OR
    2. Explicit `# NMSC:SUBPROCESS_OK - <reason>` marker on the call line.

  Background: Phoenix.CodeReloader.Server uses `with_build_lock(:infinity)`.
  Any concurrent `mix` subprocess holding `_build/<env>` lock causes every
  dynamic HTTP request in dev mode to deadlock indefinitely. Three offenders
  fixed in commits 689116d2f3 + 1d559de7e0:

  - PrismaticSafety guardian GenServers
  - PrismaticKernel.Health.Monitor
  - MCP.AutoBootOrchestrator infinite retry loop

  See `.aiad/policies/nmsc-no-mix-subprocess-contention.policy.md` for full
  doctrine specification, banned/required patterns, and marker syntax.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    lib_files = Helpers.lib_files_only(files)

    if lib_files == [] do
      :ok
    else
      lib_files
      |> Enum.flat_map(&check_file(&1, opts))
      |> Helpers.to_result()
    end
  end

  defp check_file(file, opts) do
    content = Helpers.read_file(file)

    cond do
      Helpers.exempt?(content, file, :nmsc) ->
        []

      Helpers.comment_only_changes?(file, opts) ->
        []

      not mix_task?(file) and genserver_module?(content) ->
        check_mix_subprocess_calls(file, content)

      true ->
        []
    end
  end

  # Mix tasks ARE mix tasks — they're allowed to call other mix tasks.
  defp mix_task?(file) do
    String.contains?(file, "/lib/mix/tasks/") or String.contains?(file, "lib/mix/tasks/")
  end

  defp genserver_module?(content) do
    Regex.match?(~r/^\s*use\s+GenServer(\s|,|$)/m, content)
  end

  defp check_mix_subprocess_calls(file, content) do
    lines = String.split(content, "\n")

    lines
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {line, line_num} ->
      cond do
        not mix_subprocess_call?(line) ->
          []

        marked_subprocess_ok?(line) ->
          []

        prev_line_marked?(lines, line_num) ->
          []

        true ->
          [
            Helpers.violation(
              file,
              "AUTO_STARTUP_MIX_SPAWN",
              "GenServer module calls System.cmd(\"mix\", ...) on line #{line_num} " <>
                "without `# NMSC:SUBPROCESS_OK` marker or config gate. " <>
                "Phoenix.CodeReloader.with_build_lock(:infinity) deadlock risk in dev. " <>
                "See .aiad/policies/nmsc-no-mix-subprocess-contention.policy.md",
              :nmsc
            )
          ]
      end
    end)
  end

  # Detect `System.cmd("mix", ...)` on a non-comment line. The leading-content
  # check excludes comment lines like `# Example: System.cmd("mix"...)`.
  defp mix_subprocess_call?(line) do
    Regex.match?(~r/^\s*[^#\s].*System\.cmd\(\s*"mix"\s*[,)]/, line)
  end

  defp marked_subprocess_ok?(line) do
    Regex.match?(~r/#\s*NMSC:SUBPROCESS_OK(\s|$)/, line)
  end

  defp prev_line_marked?(lines, current_line_num) when current_line_num > 1 do
    prev_line = Enum.at(lines, current_line_num - 2, "")
    Regex.match?(~r/^\s*#\s*NMSC:SUBPROCESS_OK(\s|$)/, prev_line)
  end

  defp prev_line_marked?(_, _), do: false
end
