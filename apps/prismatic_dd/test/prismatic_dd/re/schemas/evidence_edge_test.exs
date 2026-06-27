defmodule PrismaticDd.RE.Schemas.EvidenceEdgeTest do
  @moduledoc """
  Changeset + schema-shape tests for `PrismaticDd.RE.Schemas.EvidenceEdge`.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Schemas.EvidenceEdge

  describe "changeset/2 — validity" do
    test "valid with required nodes + edge_type + in-range confidence" do
      cs =
        EvidenceEdge.changeset(%EvidenceEdge{}, %{
          from_node_id: "assumption:1",
          to_node_id: "observation:2",
          edge_type: :supports,
          confidence: 0.85,
          strength: 0.7,
          evidence_ref: %{"source_id" => "sreality"}
        })

      assert cs.valid?
    end

    test "missing required fields ⇒ invalid" do
      cs = EvidenceEdge.changeset(%EvidenceEdge{}, %{})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :from_node_id)
      assert Keyword.has_key?(cs.errors, :to_node_id)
      assert Keyword.has_key?(cs.errors, :edge_type)
    end

    test "confidence above 1.0 ⇒ invalid" do
      cs =
        EvidenceEdge.changeset(%EvidenceEdge{}, %{
          from_node_id: "a",
          to_node_id: "b",
          edge_type: :contradicts,
          confidence: 1.4
        })

      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :confidence)
    end

    test "unknown edge_type ⇒ invalid" do
      cs =
        EvidenceEdge.changeset(%EvidenceEdge{}, %{
          from_node_id: "a",
          to_node_id: "b",
          edge_type: :hand_waves
        })

      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :edge_type)
    end

    test "evidence_ref defaults to empty map" do
      assert %EvidenceEdge{}.evidence_ref == %{}
    end
  end

  describe "introspection" do
    test "edge_types/0 includes the documented relationships" do
      types = EvidenceEdge.edge_types()
      assert :supports in types
      assert :contradicts in types
      assert :derived_from in types
    end

    test "__schema__ source + fields" do
      assert EvidenceEdge.__schema__(:source) == "re_evidence_edges"
      fields = EvidenceEdge.__schema__(:fields)
      assert :from_node_id in fields
      assert :edge_type in fields
      assert :evidence_ref in fields
    end
  end
end
