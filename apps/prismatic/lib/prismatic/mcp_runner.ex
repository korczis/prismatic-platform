defmodule Prismatic.McpRunner do
  @moduledoc """
  Safe runner for MCP endpoints: execute mix commands in sandboxed shell,
  capture stdout/stderr, enforce timeout and size limits.
  """

  @mix_cmd "mix"
  @max_output_bytes 200_000

  def run_command(cmd, opts \\ [])
  def run_command(:compile, opts), do: run_mix(["compile"], opts)
  def run_command(:credo, opts), do: run_mix(["credo", "--format", "json"], opts)
  def run_command(:tests, opts), do: run_mix(["test", "--color", "--trace"], opts)

  def run_command(:routes_snapshot, opts),
    do: run_mix(["routes.snapshot", "--output", "tmp/routes_snapshot.json"], opts)

  def run_command(:routes_coverage, opts),
    do: run_mix(["routes.coverage", "--json", "--output", "tmp/route_coverage.json"], opts)

  def run_command(:routes_scaffold, opts), do: run_mix(["routes.scaffold"], opts)

  defp run_mix(args, opts) do
    timeout = Keyword.get(opts, :timeout, 30_000)
    cwd = Keyword.get(opts, :cwd, File.cwd!())

    _cmd =
      Enum.join(
        [
          System.find_executable("sh") || "/bin/sh",
          "-c",
          "MIX_ENV=test " <> @mix_cmd <> " " <> Enum.join(args, " ")
        ],
        " "
      )

    # Simpler, portable approach for hotfix: use System.cmd with timeout implemented via Task
    task =
      Task.async(fn ->
        System.cmd("sh", ["-c", "MIX_ENV=test " <> @mix_cmd <> " " <> Enum.join(args, " ")],
          cd: cwd,
          stderr_to_stdout: true
        )
      end)

    case Task.yield(task, timeout) || Task.shutdown(task, :brutal_kill) do
      {:ok, {out, 0}} ->
        parsed = parse_output(out)
        {:ok, Map.put(parsed, :exit_status, 0)}

      {:ok, {out, code}} when is_integer(code) ->
        parsed = parse_output(out)
        {:ok, Map.put(parsed, :exit_status, code)}

      nil ->
        {:error, %{error: :timeout, msg: "command timed out after #{timeout}ms"}}
    end
  rescue
    e ->
      {:error, %{error: :exception, msg: Exception.format(:error, e, __STACKTRACE__)}}
  end

  defp parse_output(out) when is_binary(out) do
    %{
      out: snippet(out),
      warnings: extract_warnings(out),
      errors: extract_errors(out)
    }
  end

  defp snippet(s), do: String.slice(s, 0, @max_output_bytes)

  defp extract_warnings(out) do
    Regex.scan(~r/warning:.*(?:\n.*){0,3}/i, out) |> Enum.map(&List.first/1)
  end

  defp extract_errors(out) do
    Regex.scan(~r/(?:\*\* \(SyntaxError\)|error:).*(?:\n.*){0,6}/i, out)
    |> Enum.map(&List.first/1)
  end
end
