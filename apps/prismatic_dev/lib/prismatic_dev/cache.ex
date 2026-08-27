defmodule Prismatic.Dev.Cache do
  @moduledoc """
  Content-addressed build cache and artifact store (EPIC 3).

  Facade over `Prismatic.Dev.Cache.*`. Keys are opaque 64-hex strings produced
  by the fingerprint layer; this module never computes them — callers pass the
  key and the component map in, which keeps cache and fingerprint decoupled.

      Cache.publish("beam-build-seed", key, "_build/dev", %{source: ..., environment: ...})
      Cache.lookup("beam-build-seed", key)            # {:hit, manifest} | :miss | {:corrupt, _}
      Cache.restore("beam-build-seed", key, "_build/dev")
      Cache.explain_miss("beam-build-seed", key, components_now, manifest_components)
  """

  alias Prismatic.Dev.Cache.{Doctor, GC, Layout, Manifest, ResultCache, Store}
  alias Prismatic.Dev.Seed

  @doc "Cache root directory."
  @spec root() :: Path.t()
  defdelegate root(), to: Layout

  @doc "See `Prismatic.Dev.Cache.Store.list/1`."
  @spec list(String.t()) :: [String.t()]
  defdelegate list(kind), to: Store

  @doc "See `Prismatic.Dev.Seed.Publish.publish/2` — publish a worktree's build as a seed."
  @spec seed_publish(Path.t(), keyword()) :: {:ok, Seed.Publish.result()} | {:error, term()}
  defdelegate seed_publish(repo_root, opts \\ []), to: Seed.Publish, as: :publish

  @doc "See `Prismatic.Dev.Seed.Select.select/2` — best compatible seed, never \"latest\"."
  @spec seed_select(Path.t(), keyword()) ::
          {:ok, Seed.Select.selection()} | :miss | {:error, term()}
  defdelegate seed_select(repo_root, opts \\ []), to: Seed.Select, as: :select

  @doc "See `Prismatic.Dev.Seed.Select.explain/2`."
  @spec seed_explain(Path.t(), keyword()) :: {:ok, map()} | {:error, term()}
  defdelegate seed_explain(repo_root, opts \\ []), to: Seed.Select, as: :explain

  @doc "See `Prismatic.Dev.Seed.Restore.restore/2` — select, materialize, relocate, report."
  @spec seed_restore(Path.t(), keyword()) ::
          {:ok, Seed.Restore.report()} | {:miss, Seed.Restore.report()} | {:error, term()}
  defdelegate seed_restore(repo_root, opts \\ []), to: Seed.Restore, as: :restore

  @doc "See `Prismatic.Dev.Cache.Store.publish/5`."
  @spec publish(String.t(), String.t(), Path.t(), map(), keyword()) ::
          {:ok, Manifest.t() | :already_published} | {:error, term()}
  defdelegate publish(kind, key, src_dir, manifest_fields, opts \\ []), to: Store

  @doc "See `Prismatic.Dev.Cache.Store.lookup/2`."
  @spec lookup(String.t(), String.t()) :: Store.lookup()
  defdelegate lookup(kind, key), to: Store

  @doc "See `Prismatic.Dev.Cache.Store.verify/2`."
  @spec verify(String.t(), String.t()) :: :ok | :miss | {:corrupt, term()}
  defdelegate verify(kind, key), to: Store

  @doc "See `Prismatic.Dev.Cache.Store.restore/4`."
  @spec restore(String.t(), String.t(), Path.t(), keyword()) :: {:ok, map()} | {:error, term()}
  defdelegate restore(kind, key, dest_dir, opts \\ []), to: Store

  @doc "See `Prismatic.Dev.Cache.GC.plan/1`."
  @spec gc_plan(keyword()) :: GC.plan()
  defdelegate gc_plan(opts \\ []), to: GC, as: :plan

  @doc "See `Prismatic.Dev.Cache.GC.run/2`."
  @spec gc_run(GC.plan(), keyword()) :: map()
  defdelegate gc_run(plan, opts \\ []), to: GC, as: :run

  @doc "See `Prismatic.Dev.Cache.Doctor.quick/1`."
  @spec doctor(:quick | :deep | :repair, keyword()) :: map()
  def doctor(mode \\ :quick, opts \\ [])
  def doctor(:quick, opts), do: Doctor.quick(opts)
  def doctor(:deep, opts), do: Doctor.deep(opts)
  def doctor(:repair, opts), do: Doctor.repair(opts)

  @doc "See `Prismatic.Dev.Cache.ResultCache.put/1`."
  @spec put_result(ResultCache.t() | map()) :: {:ok, Path.t()} | {:error, term()}
  defdelegate put_result(record), to: ResultCache, as: :put

  @doc "See `Prismatic.Dev.Cache.ResultCache.get/3`."
  @spec get_result(String.t(), String.t(), String.t()) ::
          {:ok, ResultCache.t()} | {:cached_failure, ResultCache.t()} | :miss | {:corrupt, term()}
  defdelegate get_result(node, impl_version, input_fingerprint), to: ResultCache, as: :get

  @doc """
  Explain why `{kind, key}` missed by diffing the caller's current fingerprint
  components against the components recorded for the artifact the caller
  expected to hit. Both maps are `%{component_name => value}`; values are
  compared structurally, and nested `source_tree` maps are compared per field.

  Returns `%{lines: [String.t()], changed: [atom|String], unchanged: [...]}`
  where `lines` is human-readable, one per component.
  """
  @spec explain_miss(String.t(), String.t(), map(), map() | nil) :: %{
          kind: String.t(),
          key: String.t(),
          lines: [String.t()],
          changed: [term()],
          unchanged: [term()]
        }
  def explain_miss(kind, key, components_now, manifest_components)
      when is_map(components_now) do
    previous = manifest_components || %{}

    names =
      (Map.keys(components_now) ++ Map.keys(previous))
      |> Enum.uniq()
      |> Enum.sort_by(&to_string/1)

    {changed, unchanged, lines} =
      Enum.reduce(names, {[], [], []}, fn name, {changed, unchanged, lines} ->
        now = Map.get(components_now, name, :absent)
        was = Map.get(previous, name, :absent)

        cond do
          previous == %{} ->
            {[name | changed], unchanged,
             [[label(name), ": no recorded artifact to compare against"] | lines]}

          now == was ->
            {changed, [name | unchanged],
             [[label(name), ": unchanged (", short(now), ")"] | lines]}

          true ->
            {[name | changed], unchanged,
             [[label(name), ": CHANGED ", short(was), " -> ", short(now)] | lines]}
        end
      end)

    header =
      if previous == %{},
        do: "#{kind}/#{String.slice(key, 0, 12)}: miss — nothing recorded for this key",
        else:
          "#{kind}/#{String.slice(key, 0, 12)}: miss — #{length(changed)} of #{length(names)} components changed"

    %{
      kind: kind,
      key: key,
      lines: [header | lines |> Enum.reverse() |> Enum.map(&IO.iodata_to_binary/1)],
      changed: Enum.reverse(changed),
      unchanged: Enum.reverse(unchanged)
    }
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp label(name), do: ["  ", to_string(name)]

  defp short(:absent), do: "<absent>"

  defp short(value) when is_binary(value) and byte_size(value) > 16,
    do: IO.iodata_to_binary([String.slice(value, 0, 12), "…"])

  defp short(value) when is_binary(value), do: value
  defp short(value) when is_atom(value), do: Atom.to_string(value)

  defp short(value) when is_map(value) do
    value
    |> Enum.sort_by(fn {k, _} -> to_string(k) end)
    |> Enum.map_join(",", fn {k, v} -> "#{k}=#{short(v)}" end)
    |> then(&IO.iodata_to_binary(["{", &1, "}"]))
  end

  defp short(value), do: inspect(value)
end
