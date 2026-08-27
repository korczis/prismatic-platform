defmodule Prismatic.Dev.Validation.GraphTest do
  use ExUnit.Case, async: false

  alias Prismatic.Dev.Validation.{Graph, Node, Scope}

  doctest Graph

  defp scope(attrs \\ []) do
    struct!(
      %Scope{
        mode: :staged,
        changed_files: [],
        owning_apps: [],
        affected_apps: [],
        all_apps: [],
        root_invalidated?: false,
        reasons: %{},
        why: []
      },
      attrs
    )
  end

  defp make_node(id, attrs \\ []) do
    struct!(
      %Node{
        id: id,
        description: to_string(id),
        profile: :fast,
        command: {:mix, ["help"]},
        class: :blocking
      },
      attrs
    )
  end

  describe "validate_registry/1" do
    test "the shipped registry is valid" do
      assert Graph.validate_registry() == :ok
    end

    test "rejects duplicate ids" do
      assert {:error, message} = Graph.validate_registry([make_node(:a), make_node(:a)])
      assert message =~ "duplicate node ids"
    end

    test "rejects unresolved requires/supersedes references" do
      assert {:error, message} = Graph.validate_registry([make_node(:a, requires: [:missing])])
      assert message =~ "unresolved node references"
    end

    test "rejects dependency cycles" do
      cyclic = [make_node(:a, requires: [:b]), make_node(:b, requires: [:a])]
      assert {:error, message} = Graph.validate_registry(cyclic)
      assert message =~ "cycle"
    end
  end

  describe "topological_order/1" do
    test "prerequisites always precede their dependents in the shipped registry" do
      {:ok, ordered} = Graph.topological_order()
      index = ordered |> Enum.with_index() |> Map.new(fn {n, i} -> {n.id, i} end)

      for node <- ordered, dep <- node.requires, Map.has_key?(index, dep) do
        assert index[dep] < index[node.id], "#{dep} must precede #{node.id}"
      end
    end

    test "is deterministic across invocations" do
      {:ok, first} = Graph.topological_order()
      {:ok, second} = Graph.topological_order()
      assert Enum.map(first, & &1.id) == Enum.map(second, & &1.id)
    end
  end

  describe "plan/3 — profile composition" do
    test "fast is exactly the three fast nodes" do
      {:ok, entries} = Graph.plan(:fast, scope())

      assert Enum.map(entries, fn {n, _, _} -> n.id end) ==
               [:format_check, :compile_affected, :doctrines_changed]
    end

    test "profiles are cumulative: standard contains all fast nodes" do
      {:ok, fast} = Graph.plan(:fast, scope())
      {:ok, standard} = Graph.plan(:standard, scope())
      fast_ids = MapSet.new(fast, fn {n, _, _} -> n.id end)
      standard_ids = MapSet.new(standard, fn {n, _, _} -> n.id end)
      assert MapSet.subset?(fast_ids, standard_ids)
    end

    test "full supersedes incremental variants" do
      {:ok, entries} = Graph.plan(:full, scope())
      by_id = Map.new(entries, fn {n, disposition, reason} -> {n.id, {disposition, reason}} end)

      assert {:skipped, reason} = by_id[:compile_affected]
      assert reason =~ "superseded"
      assert {:skipped, _} = by_id[:doctrines_changed]
      assert {:skipped, _} = by_id[:truth_validate]
      assert {:skipped, _} = by_id[:credo_advisory]
      assert {:selected, _} = by_id[:compile_forced]
      assert {:selected, _} = by_id[:doctrines_all]
    end
  end

  describe "plan/3 — scope applicability" do
    test "path-scoped nodes skip when no changed file matches" do
      {:ok, entries} = Graph.plan(:standard, scope(changed_files: ["docs/a.md"]))
      by_id = Map.new(entries, fn {n, d, r} -> {n.id, {d, r}} end)

      assert {:skipped, reason} = by_id[:promo_links]
      assert reason =~ "no changed file matches"
      assert {:skipped, _} = by_id[:dd_cases_validate]
      assert {:skipped, _} = by_id[:osint_pipeline_tests]
    end

    test "path-scoped nodes select on matching changes with the file in the reason" do
      changed = ["apps/prismatic_web/priv/content/glossary/x.md"]
      {:ok, entries} = Graph.plan(:standard, scope(changed_files: changed))
      by_id = Map.new(entries, fn {n, d, r} -> {n.id, {d, r}} end)

      assert {:selected, reason} = by_id[:promo_links]
      assert reason =~ "glossary/x.md"
    end

    test "root invalidation conservatively expands path-scoped nodes" do
      {:ok, entries} =
        Graph.plan(:standard, scope(changed_files: ["mix.lock"], root_invalidated?: true))

      by_id = Map.new(entries, fn {n, d, _} -> {n.id, d} end)
      assert by_id[:promo_links] == :selected
    end

    test "affected_apps applicability skips test nodes for docs-only scope" do
      {:ok, entries} = Graph.plan(:standard, scope(affected_apps: []))
      by_id = Map.new(entries, fn {n, d, r} -> {n.id, {d, r}} end)
      assert {:skipped, reason} = by_id[:tests_affected]
      assert reason =~ "no affected apps"
    end

    test "env_absent re-entrancy guard skips merge_result when the guard is set" do
      System.put_env("PRISMATIC_DEV_IN_MERGE_RESULT", "1")

      try do
        {:ok, entries} = Graph.plan(:merge, scope(affected_apps: ["prismatic"]))
        by_id = Map.new(entries, fn {n, d, r} -> {n.id, {d, r}} end)
        assert {:skipped, reason} = by_id[:merge_result]
        assert reason =~ "re-entrancy guard"
      after
        System.delete_env("PRISMATIC_DEV_IN_MERGE_RESULT")
      end
    end
  end

  describe "plan/3 — caller policy" do
    test "skip_tests skips exactly the test nodes" do
      {:ok, entries} = Graph.plan(:full, scope(affected_apps: ["a"]), skip_tests: true)
      by_id = Map.new(entries, fn {n, d, r} -> {n.id, {d, r}} end)
      assert {:skipped, reason} = by_id[:test_full]
      assert reason =~ "--skip-tests"
      assert {:selected, _} = by_id[:doctrines_all]
    end

    test "with: adds a named higher-profile node and its supersession applies" do
      {:ok, entries} = Graph.plan(:standard, scope(), with: [:credo_strict])
      by_id = Map.new(entries, fn {n, d, r} -> {n.id, {d, r}} end)

      assert {:selected, _} = by_id[:credo_strict],
             "wt-test-strict mapping: STANDARD --with credo_strict must include the node"

      assert {:skipped, reason} = by_id[:credo_advisory]
      assert reason =~ "superseded"

      refute Map.has_key?(by_id, :compile_forced),
             "--with must add exactly the named nodes, not the rest of FULL"
    end

    test "only restricts to the subset plus transitive prerequisites" do
      {:ok, entries} = Graph.plan(:fast, scope(), only: [:doctrines_changed])
      selected = for {n, :selected, _} <- entries, do: n.id
      assert selected == [:format_check, :compile_affected, :doctrines_changed]

      {:ok, entries} = Graph.plan(:fast, scope(), only: [:format_check])
      selected = for {n, :selected, _} <- entries, do: n.id
      assert selected == [:format_check]
    end
  end

  describe "selected/1" do
    test "extracts execution-ordered selected nodes" do
      {:ok, entries} = Graph.plan(:fast, scope())

      assert Enum.map(Graph.selected(entries), & &1.id) ==
               [:format_check, :compile_affected, :doctrines_changed]
    end
  end
end
