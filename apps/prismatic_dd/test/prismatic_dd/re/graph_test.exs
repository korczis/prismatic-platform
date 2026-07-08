defmodule PrismaticDd.RE.GraphTest do
  @moduledoc """
  Pure (DB-free) tests for the evidence graph layer.

  Covers the anti-hallucination evidence_ref primitive, the typed-edge
  invariant, and the in-memory path traversal (`paths_in/4` + `explain_path/1`).
  No repo is touched — traversal is exercised on plain edge maps.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.EvidenceRef
  alias PrismaticDd.RE.Graph

  doctest PrismaticDd.RE.EvidenceRef
  doctest PrismaticDd.RE.Graph

  describe "EvidenceRef.valid?/1" do
    test "accepts a complete ref" do
      ref = %{source_id: "sreality", retrieved_at: ~U[2026-06-16 10:00:00Z], confidence: 0.9}
      assert EvidenceRef.valid?(ref)
    end

    test "rejects missing confidence" do
      refute EvidenceRef.valid?(%{source_id: "x", retrieved_at: ~U[2026-06-16 10:00:00Z]})
    end

    test "rejects missing source_id" do
      refute EvidenceRef.valid?(%{retrieved_at: ~U[2026-06-16 10:00:00Z], confidence: 0.5})
    end

    test "rejects missing retrieved_at" do
      refute EvidenceRef.valid?(%{source_id: "x", confidence: 0.5})
    end

    test "rejects out-of-range confidence" do
      refute EvidenceRef.valid?(%{
               source_id: "x",
               retrieved_at: ~U[2026-06-16 10:00:00Z],
               confidence: 1.4
             })
    end

    test "rejects non-map" do
      refute EvidenceRef.valid?(nil)
      refute EvidenceRef.valid?("not a ref")
    end
  end

  describe "EvidenceRef.new/1" do
    test "builds a ref and fills optional nils" do
      assert {:ok, ref} =
               EvidenceRef.new(
                 source_id: "sreality",
                 retrieved_at: ~U[2026-06-16 10:00:00Z],
                 confidence: 0.9
               )

      assert ref.source_id == "sreality"
      assert ref.confidence == 0.9
      assert ref.source_kind == nil
      assert EvidenceRef.valid?(ref)
    end

    test "fails closed on missing source_id" do
      assert {:error, {:missing, :source_id}} =
               EvidenceRef.new(retrieved_at: ~U[2026-06-16 10:00:00Z], confidence: 0.9)
    end
  end

  describe "node_type/1" do
    test "reads the id prefix" do
      assert Graph.node_type("assumption:abc") == :assumption
      assert Graph.node_type("observation:1") == :observation
      assert Graph.node_type("source:sreality") == :source
      assert Graph.node_type("finding:f") == :finding
      assert Graph.node_type("project:p") == :project
      assert Graph.node_type("evidence:e") == :evidence
    end

    test "unknown prefix or malformed id" do
      assert Graph.node_type("weird-id") == :unknown
      assert Graph.node_type("nope:x") == :unknown
    end
  end

  describe "typed-edge invariant" do
    test "competes is allowed project↔project" do
      assert :ok = Graph.validate_typed_edge(:competes, "project:a", "project:b")
    end

    test "competes is rejected project↔assumption" do
      assert {:error, {:invalid_edge, details}} =
               Graph.validate_typed_edge(:competes, "project:a", "assumption:b")

      assert details.from_type == :project
      assert details.to_type == :assumption
    end

    test "contradicts allowed evidence→assumption and finding→finding" do
      assert :ok = Graph.validate_typed_edge(:contradicts, "evidence:e", "assumption:a")
      assert :ok = Graph.validate_typed_edge(:contradicts, "finding:f1", "finding:f2")
    end

    test "contradicts rejected project→project" do
      assert {:error, {:invalid_edge, _}} =
               Graph.validate_typed_edge(:contradicts, "project:a", "project:b")
    end

    test "derived_from allowed finding→observation, rejected assumption→source" do
      assert :ok = Graph.validate_typed_edge(:derived_from, "finding:f", "observation:o")

      assert {:error, {:invalid_edge, _}} =
               Graph.validate_typed_edge(:derived_from, "assumption:a", "source:s")
    end

    test "unknown edge_type rejects everything" do
      assert {:error, {:invalid_edge, _}} =
               Graph.validate_typed_edge(:bogus, "project:a", "project:b")
    end
  end

  describe "F8 — add_edge/1 fails closed on unknown strings (never raises)" do
    defp valid_ref do
      %{source_id: "sreality", retrieved_at: ~U[2026-06-16 10:00:00Z], confidence: 0.9}
    end

    test "unknown edge_type STRING returns {:error, _}, does not raise" do
      # String.to_existing_atom/1 would raise ArgumentError on an unknown atom name
      # and break the {:ok,_}|{:error,_} contract. The whitelist path returns an
      # error instead. (No repo is hit — the edge_type check precedes insert.)
      attrs = %{
        from_node_id: "observation:o1",
        to_node_id: "assumption:a1",
        edge_type: "totally_not_a_real_edge_type_zzz",
        confidence: 0.5,
        evidence_ref: valid_ref()
      }

      assert {:error, {:invalid_edge, :unknown_edge_type}} = Graph.add_edge(attrs)
    end

    test "unknown edge_type ATOM (not in the whitelist) returns {:error, _}" do
      attrs = %{
        from_node_id: "observation:o1",
        to_node_id: "assumption:a1",
        edge_type: :bogus_edge,
        confidence: 0.5,
        evidence_ref: valid_ref()
      }

      assert {:error, {:invalid_edge, :unknown_edge_type}} = Graph.add_edge(attrs)
    end

    test "unknown attribute key STRING returns {:error, _}, does not raise" do
      # atomize/1 must not String.to_existing_atom an unknown key string.
      attrs = %{
        "from_node_id" => "observation:o1",
        "to_node_id" => "assumption:a1",
        "edge_type" => "supports",
        "evidence_ref" => valid_ref(),
        "definitely_unknown_key_zzz" => 1
      }

      assert {:error, {:invalid_edge, :unknown_key}} = Graph.add_edge(attrs)
    end
  end

  describe "paths_in/4 (pure traversal)" do
    # Linear reasoning chain (one path to source):
    #   assumption:roi ⟵contradicts⟵ evidence:m1 ⟵derived_from⟵ observation:o1 ⟵derived_from⟵ source:sreality
    # Edges are oriented so traversal flows assumption -> ... -> source.
    defp sample_edges do
      [
        %{
          from_node_id: "assumption:roi",
          to_node_id: "evidence:m1",
          edge_type: :contradicts,
          confidence: 0.9
        },
        %{
          from_node_id: "evidence:m1",
          to_node_id: "observation:o1",
          edge_type: :derived_from,
          confidence: 0.8
        },
        %{
          from_node_id: "observation:o1",
          to_node_id: "source:sreality",
          edge_type: :derived_from,
          confidence: 0.95
        }
      ]
    end

    test "finds the single deep path within depth" do
      paths = Graph.paths_in(sample_edges(), "assumption:roi", "source:sreality", 5)
      assert length(paths) == 1
      [path] = paths
      assert Enum.map(path, & &1.edge_type) == [:contradicts, :derived_from, :derived_from]
    end

    test "finds two distinct paths to a shared node" do
      # Two routes a -> c: directly, and via b.
      edges = [
        %{
          from_node_id: "finding:a",
          to_node_id: "finding:c",
          edge_type: :correlates,
          confidence: 0.9
        },
        %{
          from_node_id: "finding:a",
          to_node_id: "finding:b",
          edge_type: :correlates,
          confidence: 0.7
        },
        %{
          from_node_id: "finding:b",
          to_node_id: "finding:c",
          edge_type: :correlates,
          confidence: 0.6
        }
      ]

      paths = Graph.paths_in(edges, "finding:a", "finding:c", 5)
      assert length(paths) == 2
      assert Enum.map(paths, &length/1) |> Enum.sort() == [1, 2]
    end

    test "respects max_depth" do
      # depth 1 cannot reach source:sreality (needs 3 hops)
      assert Graph.paths_in(sample_edges(), "assumption:roi", "source:sreality", 1) == []
    end

    test "no path when target unreachable" do
      assert Graph.paths_in(sample_edges(), "assumption:roi", "project:nope", 5) == []
    end

    test "does not loop on cycles (simple paths only)" do
      cyclic = [
        %{
          from_node_id: "finding:a",
          to_node_id: "finding:b",
          edge_type: :correlates,
          confidence: 0.9
        },
        %{
          from_node_id: "finding:b",
          to_node_id: "finding:a",
          edge_type: :correlates,
          confidence: 0.9
        },
        %{
          from_node_id: "finding:b",
          to_node_id: "finding:c",
          edge_type: :correlates,
          confidence: 0.9
        }
      ]

      paths = Graph.paths_in(cyclic, "finding:a", "finding:c", 10)
      assert length(paths) == 1
      [path] = paths
      assert length(path) == 2
    end
  end

  describe "explain_path/1" do
    test "renders a readable provenance chain" do
      [path] = Graph.paths_in(sample_edges(), "assumption:roi", "source:sreality", 5)

      assert Graph.explain_path(path) ==
               "assumption:roi ⟵contradicts⟵ evidence:m1 ⟵derived_from⟵ observation:o1 ⟵derived_from⟵ source:sreality"
    end

    test "empty path" do
      assert Graph.explain_path([]) == "(empty path)"
    end
  end
end
