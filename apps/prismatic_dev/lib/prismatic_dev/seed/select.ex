defmodule Prismatic.Dev.Seed.Select do
  @moduledoc """
  Choose the best compatible build seed for a worktree — never "the latest".

  Priority, with an explicit reason for every verdict:

    1. `:exact` — the artifact key equals the worktree's full fingerprint key
       (same baseline, same source tree).
    2. `:ancestor` — same baseline (`seed.build_seed_key`: toolchain, deps,
       compile config, project, mix env) and the seed's `base_sha` is an
       ancestor of `HEAD` (`git merge-base --is-ancestor`); among several, the
       nearest one (`git rev-list --count <base>..HEAD` minimal) wins.
    3. `:deps_only` — same mix env, toolchain and dependency fingerprints only; the
       seed is `partial: true` (dependency beams reusable, apps recompile).
       Among several, ancestors-by-distance first, then key order.
    4. `:miss`.

  Every tier first requires the seed's recorded fingerprint algorithm
  version (`seed.fingerprint_version`, absent = 1) to equal the current one,
  so a seed from an older build layout is never chosen, not even as
  `:deps_only` (#2077).

  A seed from a commit that is **not** an ancestor of `HEAD` is never chosen
  at tier 2, however recent it is; a seed without a `seed` section (published
  by the generic `mix dev.cache publish`) is never chosen at all.
  """

  alias Prismatic.Dev.Cache.{Manifest, Store}
  alias Prismatic.Dev.Env
  alias Prismatic.Dev.Fingerprint
  alias Prismatic.Dev.Seed.{Event, Provenance}

  @typedoc "Why a candidate was accepted or rejected."
  @type verdict :: :exact | :ancestor | :deps_only | :rejected | :corrupt

  @typedoc "One considered candidate."
  @type candidate :: %{
          key: String.t(),
          verdict: verdict(),
          reason: String.t(),
          distance: non_neg_integer() | nil,
          partial: boolean(),
          diff: [{Fingerprint.component(), :unchanged | :changed}] | nil,
          manifest: Manifest.t() | nil
        }

  @typedoc "Selection."
  @type selection :: %{
          key: String.t(),
          manifest: Manifest.t(),
          reason: :exact | :ancestor | :deps_only,
          partial: boolean(),
          distance: non_neg_integer() | nil,
          explanation: String.t()
        }

  @doc """
  Select a seed for the worktree at `repo_root`.

  Options: `:mix_env` (default `:dev`), `:fingerprint` / `:env` to reuse
  already-computed values.
  """
  @spec select(Path.t(), keyword()) :: {:ok, selection()} | :miss | {:error, term()}
  def select(repo_root, opts \\ []) do
    with {:ok, report} <- explain(repo_root, opts) do
      case report.selected do
        nil ->
          Event.emit("cache.miss", %{
            kind: Provenance.kind(),
            key: report.fingerprint.key,
            build_seed_key: report.fingerprint.build_seed_key,
            candidates: length(report.candidates)
          })

          :miss

        %{} = chosen ->
          Event.emit("cache.hit", %{
            kind: Provenance.kind(),
            key: chosen.key,
            reason: chosen.reason,
            partial: chosen.partial,
            distance: chosen.distance
          })

          {:ok, chosen}
      end
    end
  end

  @doc """
  Evaluate every `beam-build-seed` artifact against the worktree and report
  the verdicts. `selected` is the winner or `nil`; `lines` is a human
  rendering, one line per candidate.
  """
  @spec explain(Path.t(), keyword()) ::
          {:ok,
           %{
             fingerprint: Provenance.summary(),
             head_sha: String.t(),
             candidates: [candidate()],
             selected: selection() | nil,
             lines: [String.t()]
           }}
          | {:error, term()}
  def explain(repo_root, opts \\ []) do
    mix_env = Keyword.get(opts, :mix_env, :dev)

    with {:ok, env} <- resolve_env(repo_root, mix_env, opts) do
      fp =
        Keyword.get_lazy(opts, :fingerprint, fn -> Fingerprint.compute(env.repo_root, mix_env) end)

      now = Provenance.summary(fp)
      kind = Provenance.kind()

      candidates =
        kind
        |> Store.list()
        |> Enum.map(&evaluate(kind, &1, now, env))

      selected = choose(candidates)

      {:ok,
       %{
         fingerprint: now,
         head_sha: env.head_sha,
         candidates: candidates,
         selected: selected,
         lines: render(now, candidates, selected)
       }}
    end
  end

  @doc """
  Pick the winner among evaluated candidates (pure). Exact beats ancestor
  beats deps-only; ties inside a tier break on smallest distance (ancestors
  before non-ancestors), then key order — never on timestamps.
  """
  @spec choose([candidate()]) :: selection() | nil
  def choose(candidates) do
    [:exact, :ancestor, :deps_only]
    |> Enum.find_value(fn tier ->
      candidates
      |> Enum.filter(&(&1.verdict == tier))
      |> Enum.sort_by(&{&1.distance || :infinity, &1.key})
      |> List.first()
    end)
    |> case do
      nil ->
        nil

      c ->
        %{
          key: c.key,
          manifest: c.manifest,
          reason: c.verdict,
          partial: c.partial,
          distance: c.distance,
          explanation: c.reason
        }
    end
  end

  @doc "Evaluate one artifact key against the current summary (pure apart from git)."
  @spec evaluate(String.t(), String.t(), Provenance.summary(), Env.t()) :: candidate()
  def evaluate(kind, key, now, env) do
    case Store.read_manifest(kind, key) do
      {:ok, %Manifest{seed: nil}} ->
        candidate(
          key,
          :rejected,
          "no seed section (published without fingerprint provenance)",
          nil
        )

      {:ok, %Manifest{} = manifest} ->
        classify(key, manifest, now, env)

      {:error, reason} ->
        candidate(key, :corrupt, "manifest unreadable: #{inspect(reason)}", nil)
    end
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp classify(key, manifest, now, env) do
    was = Provenance.manifest_summary(manifest)
    diff = Fingerprint.diff(Provenance.as_fingerprint(now), Provenance.as_fingerprint(was))
    changed = for {name, :changed} <- diff, do: name
    base = manifest.source.base_sha
    ancestor? = Provenance.ancestor?(env.repo_root, base, env.head_sha)
    distance = if ancestor?, do: Provenance.distance(env.repo_root, base, env.head_sha)

    cond do
      # Before every tier: the deps-only tier compares unversioned digests
      # (toolchain, mix.lock) and would otherwise accept a version-1 seed, one
      # copied out of the flat pre-#2077 tree where dev and test shared lib/.
      was.fingerprint_version != now.fingerprint_version ->
        %{
          candidate(
            key,
            :rejected,
            "fingerprint algorithm version #{was.fingerprint_version || "1"}, " <>
              "current #{now.fingerprint_version}: published from an older build layout",
            manifest
          )
          | diff: diff
        }

      key == now.key ->
        %{
          candidate(key, :exact, "exact fingerprint key", manifest)
          | distance: distance,
            diff: diff
        }

      was.build_seed_key == now.build_seed_key and ancestor? ->
        %{
          candidate(
            key,
            :ancestor,
            "same baseline; base #{short(base)} is #{distance} commit(s) behind HEAD",
            manifest
          )
          | distance: distance,
            diff: diff
        }

      was.build_seed_key == now.build_seed_key ->
        %{
          candidate(
            key,
            :rejected,
            "same baseline but base #{short(base)} is not an ancestor of HEAD",
            manifest
          )
          | diff: diff
        }

      now.mix_env == was.mix_env and
        now.toolchain_fingerprint == was.toolchain_fingerprint and
          now.dependency_fingerprint == was.dependency_fingerprint ->
        %{
          candidate(
            key,
            :deps_only,
            "toolchain and dependencies match; changed: #{Enum.join(changed, ", ")}",
            manifest
          )
          | partial: true,
            distance: distance,
            diff: diff
        }

      true ->
        %{
          candidate(key, :rejected, "changed: #{Enum.join(changed, ", ")}", manifest)
          | diff: diff
        }
    end
  end

  defp candidate(key, verdict, reason, manifest) do
    %{
      key: key,
      verdict: verdict,
      reason: reason,
      distance: nil,
      partial: false,
      diff: nil,
      manifest: manifest
    }
  end

  defp resolve_env(repo_root, mix_env, opts) do
    case Keyword.get(opts, :env) do
      %Env{} = env -> {:ok, env}
      nil -> Env.resolve(cwd: repo_root, mix_env: mix_env)
    end
  end

  defp render(now, candidates, selected) do
    header =
      "build seed for #{short(now.key)} (baseline #{short(now.build_seed_key)}): #{length(candidates)} candidate(s)"

    lines =
      Enum.map(candidates, fn c ->
        marker = if selected && selected.key == c.key, do: "* ", else: "  "

        IO.iodata_to_binary([
          marker,
          short(c.key),
          " ",
          Atom.to_string(c.verdict),
          " — ",
          c.reason
        ])
      end)

    outcome =
      case selected do
        nil -> "=> miss"
        s -> "=> #{s.reason} #{short(s.key)}#{if s.partial, do: " (partial)", else: ""}"
      end

    [header | lines] ++ [outcome]
  end

  defp short(value) when is_binary(value), do: String.slice(value, 0, 12)
  defp short(value), do: inspect(value)
end
