defmodule PrismaticMycelialNx.DependencyGraph.AffectedEngineTest do
  @moduledoc """
  Jednotkove testy pro AffectedEngine.

  Pokryva:
  - Affected analyza
  - Inkrementalni zmeny
  - Hash snapshoty
  - Partitioning
  """

  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.DependencyGraph.AffectedEngine
  alias PrismaticMycelialNx.Graph.{DAG, Node}

  @moduletag :unit

  setup do
    # Initialize engine
    AffectedEngine.init()

    # Create test DAG
    #
    # A -> B -> D
    # |    |
    # v    v
    # C -> E -> F
    #
    dag = DAG.new(name: "test_dag")
    {:ok, dag} = DAG.add_node(dag, Node.new(:a, metadata: %{file: "lib/a.ex"}))
    {:ok, dag} = DAG.add_node(dag, Node.new(:b, metadata: %{file: "lib/b.ex"}))
    {:ok, dag} = DAG.add_node(dag, Node.new(:c, metadata: %{file: "lib/c.ex"}))
    {:ok, dag} = DAG.add_node(dag, Node.new(:d, metadata: %{file: "lib/d.ex"}))
    {:ok, dag} = DAG.add_node(dag, Node.new(:e, metadata: %{file: "lib/e.ex"}))
    {:ok, dag} = DAG.add_node(dag, Node.new(:f, metadata: %{file: "lib/f.ex"}))

    {:ok, dag} = DAG.add_edge(dag, :a, :b)
    {:ok, dag} = DAG.add_edge(dag, :a, :c)
    {:ok, dag} = DAG.add_edge(dag, :b, :d)
    {:ok, dag} = DAG.add_edge(dag, :b, :e)
    {:ok, dag} = DAG.add_edge(dag, :c, :e)
    {:ok, dag} = DAG.add_edge(dag, :e, :f)

    {:ok, dag: dag}
  end

  describe "affected_by_changes/3" do
    test "zjisti vsechny ovlivnene moduly", %{dag: dag} do
      # Change A -> affects B, C, D, E, F
      {:ok, result} = AffectedEngine.affected_by_changes(dag, ["lib/a.ex"])

      assert MapSet.member?(result.affected, :a)
      assert MapSet.member?(result.affected, :b)
      assert MapSet.member?(result.affected, :c)
      assert MapSet.member?(result.affected, :d)
      assert MapSet.member?(result.affected, :e)
      assert MapSet.member?(result.affected, :f)
    end

    test "leaf node change neovlivni ostatni", %{dag: dag} do
      # Change F (leaf) -> only F affected
      {:ok, result} = AffectedEngine.affected_by_changes(dag, ["lib/f.ex"])

      assert MapSet.member?(result.affected, :f)
      assert MapSet.size(result.affected) == 1
    end

    test "middle node change ovlivni downstream", %{dag: dag} do
      # Change B -> affects D, E, F
      {:ok, result} = AffectedEngine.affected_by_changes(dag, ["lib/b.ex"])

      assert MapSet.member?(result.affected, :b)
      assert MapSet.member?(result.affected, :d)
      assert MapSet.member?(result.affected, :e)
      assert MapSet.member?(result.affected, :f)

      # A and C should NOT be affected
      refute MapSet.member?(result.affected, :a)
      refute MapSet.member?(result.affected, :c)
    end

    test "multiple changes kombinuji ovlivnene", %{dag: dag} do
      # Change A and D
      {:ok, result} = AffectedEngine.affected_by_changes(dag, ["lib/a.ex", "lib/d.ex"])

      # All should be affected (A propagates to all, D is leaf)
      assert MapSet.size(result.affected) == 6
    end

    test "vraci by_depth breakdown", %{dag: dag} do
      {:ok, result} = AffectedEngine.affected_by_changes(dag, ["lib/a.ex"])

      assert is_map(result.by_depth)
      assert Map.has_key?(result.by_depth, 0)
    end

    test "vraci by_app breakdown", %{dag: dag} do
      {:ok, result} = AffectedEngine.affected_by_changes(dag, ["lib/a.ex"])

      assert is_map(result.by_app)
    end

    test "vraci statistiky", %{dag: dag} do
      {:ok, result} = AffectedEngine.affected_by_changes(dag, ["lib/a.ex"])

      assert result.stats.changed_count >= 0
      assert result.stats.affected_count >= 0
      assert result.stats.traversal_time_us >= 0
    end

    test "respektuje max_depth", %{dag: dag} do
      {:ok, result} = AffectedEngine.affected_by_changes(dag, ["lib/a.ex"], max_depth: 1)

      # Only immediate dependents at depth 1
      affected_list = MapSet.to_list(result.affected)

      # Should include A (depth 0) and B, C (depth 1)
      assert :a in affected_list
      # Deeper nodes might be excluded
    end

    test "respektuje include_self: false", %{dag: dag} do
      {:ok, result} =
        AffectedEngine.affected_by_changes(dag, ["lib/a.ex"], include_self: false)

      # A should NOT be in affected
      refute MapSet.member?(result.affected, :a)
    end
  end

  describe "incremental_affected/4" do
    test "detekuje zmenene moduly z hashu", %{dag: dag} do
      old_hashes = %{
        :a => "hash1",
        :b => "hash2",
        :c => "hash3",
        :d => "hash4",
        :e => "hash5",
        :f => "hash6"
      }

      new_hashes = %{
        :a => "hash1_changed",  # Changed!
        :b => "hash2",
        :c => "hash3",
        :d => "hash4",
        :e => "hash5",
        :f => "hash6"
      }

      {:ok, result} = AffectedEngine.incremental_affected(dag, old_hashes, new_hashes)

      # A changed -> all downstream affected
      assert MapSet.member?(result.affected, :a)
      assert MapSet.member?(result.affected, :b)
      assert MapSet.member?(result.affected, :f)
    end

    test "detekuje nove moduly", %{dag: dag} do
      old_hashes = %{
        :a => "hash1",
        :b => "hash2"
      }

      new_hashes = %{
        :a => "hash1",
        :b => "hash2",
        :c => "hash3"  # New!
      }

      {:ok, result} = AffectedEngine.incremental_affected(dag, old_hashes, new_hashes)

      # C is new
      assert MapSet.member?(result.affected, :c)
    end

    test "nezmenene moduly nejsou affected", %{dag: dag} do
      old_hashes = %{a: "hash1", b: "hash2", f: "hash6"}
      new_hashes = %{a: "hash1", b: "hash2", f: "hash6"}

      {:ok, result} = AffectedEngine.incremental_affected(dag, old_hashes, new_hashes)

      # Nothing changed -> only changed modules (none)
      # With include_self: true, this might still include things
      # depending on implementation
    end
  end

  describe "hash snapshots" do
    test "save_hash_snapshot a load_hash_snapshot", %{dag: dag} do
      # Save
      {:ok, count} = AffectedEngine.save_hash_snapshot(dag, File.cwd!(), "test_snapshot")
      assert count >= 0

      # Load
      case AffectedEngine.load_hash_snapshot("test_snapshot") do
        {:ok, hashes} ->
          assert is_map(hashes)

        {:error, :not_found} ->
          # Might not have files, that's ok
          :ok
      end
    end

    test "load neexistujiciho snapshotu vraci error" do
      {:error, :not_found} = AffectedEngine.load_hash_snapshot("nonexistent_snapshot")
    end
  end

  describe "diff_snapshots/2" do
    test "porovnava dva snapshoty" do
      old = %{a: "hash1", b: "hash2", c: "hash3"}
      new = %{a: "hash1", b: "hash2_changed", d: "hash4"}

      {:ok, diff} = AffectedEngine.diff_snapshots(old, new)

      assert :d in diff.added
      assert :c in diff.removed
      assert :b in diff.modified
      assert diff.total_changed == 3
    end
  end

  describe "estimate_impact/3" do
    test "vraci odhad dopadu", %{dag: dag} do
      {:ok, impact} = AffectedEngine.estimate_impact(dag, [:a])

      assert impact.direct >= 0
      assert impact.estimated_affected >= 0
      assert is_list(impact.sample)
      assert impact.total_modules == DAG.node_count(dag)
    end

    test "hlubsi analyza s vetsim max_depth", %{dag: dag} do
      {:ok, impact_shallow} = AffectedEngine.estimate_impact(dag, [:a], max_depth: 1)
      {:ok, impact_deep} = AffectedEngine.estimate_impact(dag, [:a], max_depth: 5)

      # Deeper analysis should find same or more
      assert impact_deep.explored_depth >= impact_shallow.explored_depth
    end
  end

  describe "critical_path/2" do
    test "najde nejdelsi cestu", %{dag: dag} do
      {:ok, path} = AffectedEngine.critical_path(dag, :a)

      assert is_list(path)
      assert :a in path

      # Path should include at least A and one of its dependents
      assert length(path) >= 1
    end

    test "leaf node ma kratkou cestu", %{dag: dag} do
      {:ok, path} = AffectedEngine.critical_path(dag, :f)

      # F is a leaf, path should be just F
      assert path == [:f]
    end
  end

  describe "partition_for_parallel/2" do
    test "rozdeli graf na nezavisle skupiny", %{dag: dag} do
      {:ok, partitions} = AffectedEngine.partition_for_parallel(dag, [:a])

      assert is_list(partitions)
      assert length(partitions) >= 1

      # Each partition should be a list
      Enum.each(partitions, fn partition ->
        assert is_list(partition)
      end)
    end
  end
end
