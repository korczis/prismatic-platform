defmodule Prismatic.Evidence.Reference.NodeTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.Evidence.Reference.Node

  defp node_attrs(overrides \\ %{}) do
    Map.merge(
      %{
        canonical_id: "doc.example.#{System.unique_integer([:positive])}",
        kind: :document,
        title: "Example"
      },
      overrides
    )
  end

  describe "upsert/1" do
    test "creates a new node" do
      assert {:ok, node} = Node.upsert(node_attrs())
      assert node.id
      assert node.status == :active
    end

    test "is idempotent for an unchanged canonical_id — same row, not a duplicate" do
      attrs = node_attrs()
      assert {:ok, first} = Node.upsert(attrs)
      assert {:ok, second} = Node.upsert(attrs)
      assert first.id == second.id
    end

    test "updates fields on repeated upsert of the same canonical_id" do
      attrs = node_attrs()
      assert {:ok, first} = Node.upsert(attrs)
      assert {:ok, updated} = Node.upsert(Map.put(attrs, :title, "Renamed"))
      assert updated.id == first.id
      assert updated.title == "Renamed"
    end

    test "rejects a node missing required fields" do
      assert {:error, changeset} = Node.upsert(%{kind: :document})
      assert %{canonical_id: ["can't be blank"]} = errors_on(changeset)
    end
  end

  describe "get_by_canonical_id/1" do
    test "finds an existing node" do
      {:ok, node} = Node.upsert(node_attrs(%{canonical_id: "doc.findme"}))
      assert %{id: id} = Node.get_by_canonical_id("doc.findme")
      assert id == node.id
    end

    test "returns nil when not found" do
      assert Node.get_by_canonical_id("doc.does.not.exist") == nil
    end
  end

  describe "resolve/2" do
    test "resolves by canonical_id directly" do
      {:ok, node} = Node.upsert(node_attrs(%{canonical_id: "doc.direct"}))
      assert %{id: id} = Node.resolve("doc.direct")
      assert id == node.id
    end

    test "falls back to alias resolution within the default scope" do
      {:ok, node} = Node.upsert(node_attrs(%{canonical_id: "doc.canonical"}))
      {:ok, _alias} = Node.add_alias(node, "doc.old-name")

      assert %{id: id} = Node.resolve("doc.old-name")
      assert id == node.id
    end

    test "does not resolve an alias registered in a different scope" do
      {:ok, node} = Node.upsert(node_attrs(%{canonical_id: "doc.scoped"}))
      {:ok, _alias} = Node.add_alias(node, "doc.scoped-alias", scope: "app:prismatic_web")

      assert Node.resolve("doc.scoped-alias") == nil
      assert %{id: id} = Node.resolve("doc.scoped-alias", scope: "app:prismatic_web")
      assert id == node.id
    end

    test "returns nil for an unresolvable identifier" do
      assert Node.resolve("nothing.matches.this") == nil
    end
  end

  describe "add_alias/3 uniqueness" do
    test "rejects a duplicate (alias, scope) pair pointing at a different node" do
      {:ok, node_a} = Node.upsert(node_attrs(%{canonical_id: "doc.a"}))
      {:ok, node_b} = Node.upsert(node_attrs(%{canonical_id: "doc.b"}))

      assert {:ok, _} = Node.add_alias(node_a, "shared-alias")
      assert {:error, changeset} = Node.add_alias(node_b, "shared-alias")
      assert %{alias: [_ | _]} = errors_on(changeset)
    end

    test "allows the same alias string in two different scopes" do
      {:ok, node_a} = Node.upsert(node_attrs(%{canonical_id: "doc.c"}))
      {:ok, node_b} = Node.upsert(node_attrs(%{canonical_id: "doc.d"}))

      assert {:ok, _} = Node.add_alias(node_a, "shared-across-scopes", scope: "scope-1")
      assert {:ok, _} = Node.add_alias(node_b, "shared-across-scopes", scope: "scope-2")
    end
  end

  describe "orphans/1" do
    test "lists nodes with no edges, filterable by kind" do
      {:ok, orphan} = Node.upsert(node_attrs(%{canonical_id: "doc.orphan", kind: :document}))

      {:ok, _other_kind_orphan} =
        Node.upsert(node_attrs(%{canonical_id: "mod.orphan", kind: :module}))

      orphan_ids = Node.orphans() |> Enum.map(& &1.id)
      assert orphan.id in orphan_ids

      doc_orphan_ids = Node.orphans(kind: :document) |> Enum.map(& &1.id)
      assert orphan.id in doc_orphan_ids
    end
  end
end
