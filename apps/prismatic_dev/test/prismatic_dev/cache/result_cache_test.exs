defmodule Prismatic.Dev.Cache.ResultCacheTest do
  use Prismatic.Dev.CacheCase, async: false

  alias Prismatic.Dev.Cache.{Layout, ResultCache, Trust}

  defp record(overrides) do
    ResultCache.new(
      Map.merge(
        %{
          node: "compile_warnings",
          node_impl_version: "3",
          input_fingerprint: key(:fp),
          producer: %{context: "ci", validation_level: "CI_VALIDATED"},
          source_tree: %{tree: key(:tree), dirty?: false, dirty_hash: nil},
          scope: ["prismatic_dev"],
          result: :pass,
          evidence_ref: "tmp/dev-validate/x.json"
        },
        overrides
      )
    )
  end

  test "put then get returns the pass record; file lives under results/<node>/<fp>.json" do
    rec = record(%{})
    assert {:ok, path} = ResultCache.put(rec)
    assert path == Path.join([Layout.results_dir(), "compile_warnings", key(:fp) <> ".json"])
    assert {:ok, got} = ResultCache.get("compile_warnings", "3", key(:fp))
    assert got.result == :pass
    assert got.scope == ["prismatic_dev"]
    assert got.source_tree == rec.source_tree
    assert got.timestamp == rec.timestamp
  end

  test "absent, wrong implementation version, and wrong node are misses" do
    {:ok, _} = ResultCache.put(record(%{}))
    assert :miss = ResultCache.get("compile_warnings", "4", key(:fp))
    assert :miss = ResultCache.get("compile_warnings", "3", key(:other))
    assert :miss = ResultCache.get("other_node", "3", key(:fp))
    assert :miss = ResultCache.get("bad node!", "3", key(:fp))
  end

  test "integer implementation versions are normalised to strings" do
    {:ok, _} = ResultCache.put(record(%{node_impl_version: 7}))
    assert {:ok, _} = ResultCache.get("compile_warnings", 7, key(:fp))
    assert {:ok, _} = ResultCache.get("compile_warnings", "7", key(:fp))
  end

  test "a failed result is returned as cached_failure and never satisfies" do
    {:ok, _} = ResultCache.put(record(%{result: :fail}))
    assert {:cached_failure, rec} = ResultCache.get("compile_warnings", "3", key(:fp))
    assert rec.result == :fail

    for level <- Trust.levels() do
      refute ResultCache.satisfies?(rec, level)
    end
  end

  test "satisfies? follows the trust ordering" do
    levels = Trust.levels()

    assert levels ==
             ~w(LOCAL_UNVERIFIED LOCAL_VALIDATED CI_VALIDATED MAIN_BASELINE RELEASE_VALIDATED)

    for {actual, i} <- Enum.with_index(levels), {required, j} <- Enum.with_index(levels) do
      rec = record(%{producer: %{context: "ci", validation_level: actual}})
      assert ResultCache.satisfies?(rec, required) == i >= j
    end

    refute ResultCache.satisfies?(record(%{}), "NOT_A_LEVEL")
  end

  test "validation rejects bad identities and results" do
    assert {:error, {:invalid_node, "Bad Node"}} = ResultCache.put(record(%{node: "Bad Node"}))

    assert {:error, {:invalid_fingerprint, "xyz"}} =
             ResultCache.put(record(%{input_fingerprint: "xyz"}))

    assert {:error, {:invalid_result, "maybe"}} = ResultCache.put(record(%{result: "maybe"}))
    assert {:error, :missing_impl_version} = ResultCache.put(record(%{node_impl_version: nil}))

    assert {:error, {:unknown_validation_level, "x"}} =
             ResultCache.put(record(%{producer: %{context: "ci", validation_level: "x"}}))
  end

  test "a corrupt record file is reported as corrupt, a schema mismatch too" do
    {:ok, path} = ResultCache.put(record(%{}))
    File.write!(path, "nope")
    assert {:corrupt, {:json, _}} = ResultCache.get("compile_warnings", "3", key(:fp))

    File.write!(Layout.schema_file(), "42\n")
    assert {:corrupt, :schema_mismatch} = ResultCache.get("compile_warnings", "3", key(:fp))
  end

  test "records never evaluate anything — unknown keys are dropped on decode" do
    {:ok, path} = ResultCache.put(record(%{}))

    json =
      path
      |> File.read!()
      |> JSON.decode!()
      |> Map.put("__struct__", "Elixir.System")
      |> JSON.encode!()

    File.write!(path, json)
    assert {:ok, %ResultCache{}} = ResultCache.get("compile_warnings", "3", key(:fp))
  end
end
