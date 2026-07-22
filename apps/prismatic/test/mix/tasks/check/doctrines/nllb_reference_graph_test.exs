# TACH:EXEMPT - Tests for enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.NllbReferenceGraphTest do
  @moduledoc """
  Tests for the `--with-graph` reference-graph extension
  (`Mix.Tasks.Check.Doctrines.Nllb.check_reference_graph/0`), kept in a
  separate DataCase-backed module from `nllb_test.exs` since the rest of
  NLLB is deliberately DB-free.
  """
  use Prismatic.DataCase, async: true

  alias Mix.Tasks.Check.Doctrines.Nllb
  alias Prismatic.Evidence.Reference.{Edge, Node}

  describe "check_reference_graph/0" do
    test "no violations for a node with no source_path" do
      {:ok, _node} = Node.upsert(%{canonical_id: "nllb.no-path", kind: :document, title: "T"})
      refute Enum.any?(Nllb.check_reference_graph(), &(&1.file == "nllb.no-path"))
    end

    test "no violations for a node whose source_path exists on disk" do
      {:ok, _node} =
        Node.upsert(%{
          canonical_id: "nllb.real-path",
          kind: :document,
          title: "T",
          source_path: "mix.exs"
        })

      violations = Nllb.check_reference_graph()

      refute Enum.any?(
               violations,
               &(&1.check == "BROKEN_REFERENCE_NODE_PATH" and &1.file == "mix.exs")
             )
    end

    test "flags a node whose source_path does not exist on disk" do
      {:ok, _node} =
        Node.upsert(%{
          canonical_id: "nllb.broken-path",
          kind: :document,
          title: "T",
          source_path: "definitely/does/not/exist.ex"
        })

      violations = Nllb.check_reference_graph()

      assert Enum.any?(violations, fn v ->
               v.check == "BROKEN_REFERENCE_NODE_PATH" and
                 v.file == "definitely/does/not/exist.ex"
             end)
    end

    test "no violations for an edge whose inverse_edge_type matches the registry" do
      {:ok, a} = Node.upsert(%{canonical_id: "nllb.edge.a", kind: :document, title: "A"})
      {:ok, b} = Node.upsert(%{canonical_id: "nllb.edge.b", kind: :document, title: "B"})
      {:ok, _edge} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :cites})

      refute Enum.any?(Nllb.check_reference_graph(), &(&1.check == "EDGE_INVERSE_MISMATCH"))
    end
  end
end
