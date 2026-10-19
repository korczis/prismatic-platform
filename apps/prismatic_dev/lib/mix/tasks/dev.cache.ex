# TACH:EXEMPT — Mix.Task CLI shim; logic lives in Prismatic.Dev.Cache.* (fully tested).
defmodule Mix.Tasks.Dev.Cache do
  @shortdoc "Content-addressed build cache: lookup|publish|restore|verify|gc|doctor"

  @moduledoc """
  CLI over the content-addressed artifact store.

      mix dev.cache lookup  --kind beam-build-seed --key <64hex>
      mix dev.cache publish --kind beam-build-seed --key <64hex> --src _build/dev [--level LOCAL_VALIDATED]
      mix dev.cache restore --kind beam-build-seed --key <64hex> --dest _build/dev
      mix dev.cache verify  --kind beam-build-seed --key <64hex>
      mix dev.cache gc [--execute] [--keep-generations N] [--max-bytes N] [--protect k1,k2] [--referenced k1,k2]
      mix dev.cache doctor [quick|deep|repair]

  Options: `--format json` for machine-readable output. `publish` accepts
  `--repository`, `--base-sha`, `--tree`, `--mix-env`, `--toolchain`,
  `--deps`, `--compile-config`, `--context local|ci`, `--level <trust>` to
  fill the manifest; keys are supplied explicitly (fingerprint wiring lands
  in a later epic). Root: `PRISMATIC_CACHE_ROOT` or `~/.cache/prismatic/dev`.

  `--src`/`--dest` must resolve inside the current working directory tree,
  the cache root, or the user's home directory — see `resolve_boundary/1`.

  `restore` removes `<dest>/.mix/cached_dot_formatter` after a successful
  restore (`Prismatic.Dev.Cache.FormatCache`, #2072): the copy is not
  relocated, and that cache would point `mix format` at the producer's
  checkout. The JSON result reports `format_cache: "removed" | "absent"`.

  Exit status: 0 on success / hit, 1 on miss, corrupt or failure, 2 on usage error.
  """

  use Mix.Task

  alias Prismatic.Dev.Cache
  alias Prismatic.Dev.Cache.FormatCache
  alias Prismatic.Dev.Cache.Layout
  alias Prismatic.Dev.Cache.Manifest

  @switches [
    kind: :string,
    key: :string,
    src: :string,
    dest: :string,
    format: :string,
    execute: :boolean,
    keep_generations: :integer,
    max_bytes: :integer,
    protect: :string,
    referenced: :string,
    repository: :string,
    base_sha: :string,
    tree: :string,
    mix_env: :string,
    toolchain: :string,
    deps: :string,
    compile_config: :string,
    context: :string,
    level: :string
  ]

  @impl Mix.Task
  def run(argv) do
    {opts, positional, invalid} = OptionParser.parse(argv, strict: @switches)

    with :ok <- reject_invalid(invalid),
         {:ok, command, rest} <- parse_command(positional) do
      {status, output} = dispatch(command, rest, opts)
      emit(output, opts)
      if status != 0, do: exit({:shutdown, status})
    else
      {:error, message} ->
        Mix.shell().error(message)
        exit({:shutdown, 2})
    end
  end

  # ── dispatch ───────────────────────────────────────────────────────────────

  defp dispatch(:lookup, _rest, opts) do
    with {:ok, kind, key} <- ref(opts) do
      case Cache.lookup(kind, key) do
        {:hit, manifest} -> {0, %{result: "hit", manifest: Manifest.to_map(manifest)}}
        :miss -> {1, %{result: "miss"}}
        {:corrupt, reason} -> {1, %{result: "corrupt", reason: inspect(reason)}}
      end
    end
  end

  defp dispatch(:verify, _rest, opts) do
    with {:ok, kind, key} <- ref(opts) do
      case Cache.verify(kind, key) do
        :ok -> {0, %{result: "ok"}}
        :miss -> {1, %{result: "miss"}}
        {:corrupt, reason} -> {1, %{result: "corrupt", reason: inspect(reason)}}
      end
    end
  end

  defp dispatch(:publish, _rest, opts) do
    with {:ok, kind, key} <- ref(opts),
         {:ok, src} <- required(opts, :src),
         :ok <- resolve_boundary(src) do
      case Cache.publish(kind, key, src, manifest_fields(opts)) do
        {:ok, :already_published} -> {0, %{result: "already_published"}}
        {:ok, manifest} -> {0, %{result: "published", manifest: Manifest.to_map(manifest)}}
        {:error, reason} -> {1, %{result: "error", reason: inspect(reason)}}
      end
    end
  end

  defp dispatch(:restore, _rest, opts) do
    with {:ok, kind, key} <- ref(opts),
         {:ok, dest} <- required(opts, :dest),
         :ok <- resolve_boundary(dest) do
      case Cache.restore(kind, key, dest) do
        {:ok, %{materialize: report}} -> purge_format_cache(dest, report)
        {:error, reason} -> {1, %{result: "error", reason: inspect(reason)}}
      end
    end
  end

  defp dispatch(:gc, _rest, opts) do
    plan =
      Cache.gc_plan(
        keep_generations: opts[:keep_generations],
        max_bytes: opts[:max_bytes],
        protect: split(opts[:protect]),
        referenced: split(opts[:referenced])
      )

    outcome = Cache.gc_run(plan, dry_run: not Keyword.get(opts, :execute, false))

    {0,
     %{
       result: if(outcome.dry_run, do: "dry_run", else: "executed"),
       evict: Enum.map(plan.evict, &"#{&1.kind}/#{&1.key}"),
       keep: Enum.map(plan.keep, &"#{&1.kind}/#{&1.key}"),
       reasons: plan.reasons,
       tmp_evict: plan.tmp_evict,
       bytes_before: plan.bytes_before,
       bytes_after: plan.bytes_after,
       outcome: outcome
     }}
  end

  defp dispatch(:doctor, rest, _opts) do
    mode =
      case rest do
        [] -> :quick
        ["quick"] -> :quick
        ["deep"] -> :deep
        ["repair"] -> :repair
        other -> {:error, "unknown doctor mode #{inspect(other)}"}
      end

    case mode do
      {:error, message} ->
        {2, %{result: "usage", reason: message}}

      :repair ->
        outcome = Cache.doctor(:repair)
        {status_code(outcome.report.status), Map.put(outcome, :result, "repaired")}

      quick_or_deep ->
        report = Cache.doctor(quick_or_deep)
        {status_code(report.status), Map.put(report, :result, Atom.to_string(report.status))}
    end
  end

  # ── helpers ────────────────────────────────────────────────────────────────

  defp status_code(:fail), do: 1
  defp status_code(_), do: 0

  # A restored build may carry the producer checkout's `mix format` cache
  # (absolute paths, reused on mtime alone) — remove it (#2072).
  defp purge_format_cache(dest, report) do
    case FormatCache.purge(dest) do
      {:ok, outcome} ->
        {0, %{result: "restored", materialize: report, format_cache: Atom.to_string(outcome)}}

      {:error, reason} ->
        {1, %{result: "error", reason: inspect(reason)}}
    end
  end

  defp ref(opts) do
    with {:ok, kind} <- required(opts, :kind),
         {:ok, key} <- required(opts, :key) do
      {:ok, kind, key}
    end
  end

  # `--src`/`--dest` are typed by the operator invoking this CLI directly
  # (shell-level trust already required), so this is not a payload-content
  # guard like Store.check_entries_safe/2 — it exists so a materialize
  # target/source can't land outside the areas this tool is meant to touch
  # (repo checkouts, the cache root, home-relative scratch dirs) if this
  # task is ever driven by a generated or templated argument list rather
  # than typed by hand. `..` itself is not rejected: `--dest ../sibling`
  # from inside a subdirectory is ordinary, intended usage.
  @spec resolve_boundary(String.t()) :: :ok | usage_error()
  defp resolve_boundary(path) do
    resolved = Path.expand(path)

    allowed_roots =
      [File.cwd!(), Layout.root(), System.user_home!()]
      |> Enum.map(&Path.expand/1)

    if Enum.any?(allowed_roots, &under_root?(resolved, &1)) do
      :ok
    else
      {2,
       %{
         result: "usage",
         reason:
           IO.iodata_to_binary([
             inspect(path),
             " resolves outside the allowed roots (cwd, cache root, home directory): ",
             resolved
           ])
       }}
    end
  end

  # Exact containment by path segments — same shape as, and for the same
  # reason as, Prismatic.Dev.Cache.Store's private inside?/2: a
  # string-prefix test would accept "/home/user-evil" for root
  # "/home/user".
  defp under_root?(candidate, root) do
    root_segments = Path.split(root)
    candidate_segments = Path.split(candidate)

    length(candidate_segments) >= length(root_segments) and
      Enum.take(candidate_segments, length(root_segments)) == root_segments
  end

  # A missing flag is a usage error: status 2 with a usage payload. The `with`
  # chains in dispatch/3 have no `else`, so this `{2, output}` value falls
  # through unchanged as the subcommand's `{status, output}` result — that is
  # deliberate and covered by a test, not an accident of pattern matching.
  @typep usage_error :: {2, %{result: String.t(), reason: String.t()}}
  @spec required(keyword(), atom()) :: {:ok, String.t()} | usage_error()
  defp required(opts, name) do
    case Keyword.get(opts, name) do
      nil ->
        {2,
         %{
           result: "usage",
           reason: IO.iodata_to_binary(["--", Atom.to_string(name), " is required"])
         }}

      value ->
        {:ok, value}
    end
  end

  defp split(nil), do: []
  defp split(value), do: value |> String.split(",", trim: true) |> Enum.map(&String.trim/1)

  @field_defaults [
    repository: "unspecified",
    base_sha: "unspecified",
    tree: "unspecified",
    toolchain: "unspecified",
    deps: "unspecified",
    compile_config: "unspecified",
    context: "local",
    level: "LOCAL_UNVERIFIED"
  ]

  # Provenance fields default to "unspecified" only until the fingerprint
  # wiring lands (EPIC 7 plan E22/E29). A manifest without real toolchain /
  # dependency / compile-config fingerprints cannot protect against reuse
  # across incompatible environments, so publishing with defaults is loud.
  @provenance_fields [:toolchain, :deps, :compile_config, :base_sha, :tree]

  defp manifest_fields(opts) do
    o = Keyword.merge(@field_defaults, Keyword.take(opts, Keyword.keys(@field_defaults)))

    case Enum.reject(@provenance_fields, &Keyword.has_key?(opts, &1)) do
      [] ->
        :ok

      missing ->
        IO.puts(
          :stderr,
          IO.iodata_to_binary([
            "warning: publishing with unspecified provenance (",
            Enum.map_join(missing, ", ", &IO.iodata_to_binary(["--", Atom.to_string(&1)])),
            "); this artifact carries no fingerprint protection and must only be used in fixtures"
          ])
        )
    end

    %{
      source: %{repository: o[:repository], base_sha: o[:base_sha], tree: o[:tree]},
      environment: %{
        mix_env: Keyword.get_lazy(opts, :mix_env, fn -> to_string(Mix.env()) end),
        toolchain_fingerprint: o[:toolchain],
        dependency_fingerprint: o[:deps],
        compile_config_fingerprint: o[:compile_config]
      },
      producer: %{context: o[:context], validation_level: o[:level]}
    }
  end

  defp emit(output, opts) do
    if Keyword.get(opts, :format) == "json" do
      Mix.shell().info(JSON.encode!(sanitize(output)))
    else
      output |> human() |> Mix.shell().info()
    end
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
    do: {:error, "invalid options: #{inspect(invalid)} — see `mix help dev.cache`"}

  @commands ~w(lookup publish restore verify gc doctor)

  defp parse_command([command | rest]) when command in @commands do
    {:ok, String.to_existing_atom(command), rest}
  end

  defp parse_command(other),
    do: {:error, "usage: mix dev.cache <#{Enum.join(@commands, "|")}> — got #{inspect(other)}"}
end
