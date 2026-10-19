# TACH:EXEMPT — Mix.Task CLI shim; logic lives in Prismatic.Dev.Seed.* (fully tested).
defmodule Mix.Tasks.Dev.Seed do
  @shortdoc "Build seeds: publish|select|restore|explain a compiled _build keyed by fingerprint"

  @moduledoc """
  CLI over `Prismatic.Dev.Seed`.

      mix dev.seed publish [--env dev|test] [--level LOCAL_VALIDATED] [--allow-dirty] [--build-dir P]
      mix dev.seed select  [--env dev|test]
      mix dev.seed explain [--env dev|test]
      mix dev.seed restore [--env dev|test] [--force] [--dest P] [--tmp-dir P]

  `--format json` for machine-readable output. The worktree is the one
  containing the current directory (`git rev-parse --show-toplevel`); build
  and destination directories come from `Prismatic.Dev.Env`, never from
  inherited `MIX_BUILD_PATH`/`MIX_BUILD_ROOT`, unless overridden explicitly.

  Exit status: 0 on success / hit, 1 on miss or failure, 2 on usage error.
  """

  use Mix.Task

  alias Prismatic.Dev.Cache.Manifest
  alias Prismatic.Dev.Seed.{Publish, Restore, Select}
  alias Prismatic.Dev.Validation.GitEnv

  @switches [
    env: :string,
    level: :string,
    allow_dirty: :boolean,
    force: :boolean,
    format: :string,
    build_dir: :string,
    dest: :string,
    tmp_dir: :string,
    repository: :string,
    context: :string
  ]

  @commands ~w(publish select restore explain)

  @impl Mix.Task
  def run(argv) do
    {opts, positional, invalid} = OptionParser.parse(argv, strict: @switches)

    with :ok <- reject_invalid(invalid),
         {:ok, command} <- parse_command(positional),
         {:ok, mix_env} <- parse_env(opts[:env]),
         {:ok, repo_root} <- repo_root() do
      {status, output} = dispatch(command, repo_root, mix_env, opts)
      emit(output, opts)
      if status != 0, do: exit({:shutdown, status})
    else
      {:error, message} ->
        Mix.shell().error(message)
        exit({:shutdown, 2})
    end
  end

  # ── dispatch ───────────────────────────────────────────────────────────────

  defp dispatch(:publish, repo_root, mix_env, opts) do
    publish_opts =
      [mix_env: mix_env]
      |> put_opt(:level, opts[:level])
      |> put_opt(:allow_dirty, opts[:allow_dirty])
      |> put_opt(:build_dir, opts[:build_dir])
      |> put_opt(:repository, opts[:repository])
      |> put_opt(:context, opts[:context])

    case Publish.publish(repo_root, publish_opts) do
      {:ok, %{manifest: :already_published} = result} ->
        {0,
         %{result: "already_published", key: result.key, build_seed_key: result.build_seed_key}}

      {:ok, result} ->
        {0,
         %{
           result: "published",
           key: result.key,
           build_seed_key: result.build_seed_key,
           build_dir: result.build_dir,
           duration_ms: result.duration_ms,
           manifest: Manifest.to_map(result.manifest)
         }}

      {:error, reason} ->
        {1, %{result: "error", reason: inspect(reason)}}
    end
  end

  defp dispatch(:select, repo_root, mix_env, _opts) do
    case Select.select(repo_root, mix_env: mix_env) do
      {:ok, selection} ->
        {0,
         %{
           result: Atom.to_string(selection.reason),
           key: selection.key,
           partial: selection.partial,
           distance: selection.distance,
           explanation: selection.explanation
         }}

      :miss ->
        {1, %{result: "miss"}}

      {:error, reason} ->
        {1, %{result: "error", reason: inspect(reason)}}
    end
  end

  defp dispatch(:explain, repo_root, mix_env, _opts) do
    case Select.explain(repo_root, mix_env: mix_env) do
      {:ok, report} ->
        status = if report.selected, do: 0, else: 1

        {status,
         %{
           result: if(report.selected, do: Atom.to_string(report.selected.reason), else: "miss"),
           lines: report.lines,
           fingerprint: report.fingerprint,
           candidates:
             Enum.map(report.candidates, fn c ->
               c |> Map.delete(:manifest) |> Map.update!(:diff, &diff_map/1)
             end)
         }}

      {:error, reason} ->
        {1, %{result: "error", reason: inspect(reason)}}
    end
  end

  defp dispatch(:restore, repo_root, mix_env, opts) do
    restore_opts =
      [mix_env: mix_env]
      |> put_opt(:force, opts[:force])
      |> put_opt(:dest_dir, opts[:dest])
      |> put_opt(:tmp_dir, opts[:tmp_dir])

    case Restore.restore(repo_root, restore_opts) do
      {:ok, report} -> {0, Map.put(report, :result, report.cache.status)}
      {:miss, report} -> {1, Map.put(report, :result, "miss")}
      {:error, reason} -> {1, %{result: "error", reason: inspect(reason)}}
    end
  end

  # ── helpers ────────────────────────────────────────────────────────────────

  defp put_opt(opts, _key, nil), do: opts
  defp put_opt(opts, key, value), do: Keyword.put(opts, key, value)

  defp diff_map(nil), do: nil
  defp diff_map(diff), do: Map.new(diff, fn {k, v} -> {k, Atom.to_string(v)} end)

  defp parse_env(nil), do: {:ok, :dev}
  defp parse_env("dev"), do: {:ok, :dev}
  defp parse_env("test"), do: {:ok, :test}
  defp parse_env(other), do: {:error, "--env must be dev or test, got #{inspect(other)}"}

  defp repo_root do
    case System.cmd("git", ["rev-parse", "--show-toplevel"],
           env: GitEnv.scrubbed(),
           stderr_to_stdout: true
         ) do
      {out, 0} -> {:ok, String.trim(out)}
      {out, _} -> {:error, "not inside a git repository: #{String.trim(out)}"}
    end
  end

  defp emit(output, opts) do
    if Keyword.get(opts, :format) == "json" do
      Mix.shell().info(JSON.encode!(sanitize(output)))
    else
      output |> human() |> Mix.shell().info()
    end
  end

  defp human(%{result: result, lines: lines}) when is_list(lines) do
    IO.iodata_to_binary([to_string(result), ?\n, Enum.intersperse(lines, ?\n)])
  end

  defp human(%{result: result} = output) do
    rest = output |> Map.delete(:result) |> sanitize()

    lines =
      Enum.map(rest, fn {k, v} ->
        ["  ", to_string(k), ": ", inspect(v, limit: 50, printable_limit: 200)]
      end)

    IO.iodata_to_binary([to_string(result), ?\n, Enum.intersperse(lines, ?\n)])
  end

  defp sanitize(term) when is_struct(term), do: term |> Map.from_struct() |> sanitize()

  defp sanitize(term) when is_map(term),
    do: Map.new(term, fn {k, v} -> {to_string(k), sanitize(v)} end)

  defp sanitize(term) when is_list(term), do: Enum.map(term, &sanitize/1)
  defp sanitize(term) when is_tuple(term), do: term |> Tuple.to_list() |> sanitize()
  defp sanitize(term), do: term

  defp reject_invalid([]), do: :ok

  defp reject_invalid(invalid),
    do: {:error, "invalid options: #{inspect(invalid)} — see `mix help dev.seed`"}

  defp parse_command([command]) when command in @commands,
    do: {:ok, String.to_existing_atom(command)}

  defp parse_command(other),
    do: {:error, "usage: mix dev.seed <#{Enum.join(@commands, "|")}> — got #{inspect(other)}"}
end
