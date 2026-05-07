defmodule PrismaticDeduction.Integration.CrossModuleTest do
  @moduledoc """
  Integration tests for cross-module interactions.
  """
  use ExUnit.Case, async: true

  alias PrismaticDeduction.DIL.Adapter, as: DILAdapter
  alias PrismaticDeduction.Lean4.TheoremGenerator
  alias PrismaticDeduction.Logic.Modal
  alias PrismaticDeduction.Prolog.Exporter
  alias PrismaticDeduction.{Adapter, Claim, Findings, Graph, Relation, Rules}

  describe "Lean4 <-> Rules integration" do
    test "generates theorems for all rule types" do
      # Create graph with various rule violations
      {:ok, c1} = Claim.new(%{id: "c1", subject: :a, predicate: :p, object: 1, confidence: 0.9})
      {:ok, c2} = Claim.new(%{id: "c2", subject: :b, predicate: :p, object: 2, confidence: 0.9})

      {:ok, c3} =
        Claim.new(%{
          id: "c3",
          subject: :a,
          predicate: :p,
          object: 1,
          polarity: :neg,
          confidence: 0.9
        })

      graph =
        Graph.new()
        |> Graph.put_claim(c1)
        |> Graph.put_claim(c2)
        |> Graph.put_claim(c3)

      # Add implication relation
      {:ok, implies} = Relation.new(%{from_id: "c1", to_id: "c2", type: :implies, weight: 0.9})
      {:ok, graph} = Graph.put_relation(graph, implies)

      # Run rules
      findings = Rules.run(graph)

      # Generate Lean4 code
      lean_code = TheoremGenerator.generate(findings)

      assert is_binary(lean_code)
      assert String.contains?(lean_code, "namespace PrismaticDeduction")

      # Check proof obligations align with findings
      obligations = TheoremGenerator.generate_proof_obligations(findings)

      contradiction_count =
        Enum.count(obligations, fn o -> o.type == :contradiction end)

      assert contradiction_count == length(findings.contradictions)
    end

    test "generates axioms that preserve graph semantics" do
      {:ok, c1} = Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})
      {:ok, c2} = Claim.new(%{id: "c2", subject: :bob, predicate: :age, object: 30})
      {:ok, rel} = Relation.new(%{from_id: "c1", to_id: "c2", type: :implies, weight: 0.8})

      graph =
        Graph.new()
        |> Graph.put_claim(c1)
        |> Graph.put_claim(c2)

      {:ok, graph} = Graph.put_relation(graph, rel)

      axioms = TheoremGenerator.graph_to_axioms(graph)

      # Verify all claims are represented
      assert String.contains?(axioms, "c1")
      assert String.contains?(axioms, "c2")

      # Verify relation is represented
      assert String.contains?(axioms, "implies")
      assert String.contains?(axioms, "0.8")
    end
  end

  describe "Prolog <-> Graph integration" do
    test "export preserves all graph information" do
      {:ok, c1} =
        Claim.new(%{
          id: "c1",
          subject: :alice,
          predicate: :age,
          object: 25,
          polarity: :pos,
          confidence: 0.95,
          scope: :global
        })

      {:ok, c2} = Claim.new(%{id: "c2", subject: :bob, predicate: :age, object: 30})

      {:ok, rel1} = Relation.new(%{from_id: "c1", to_id: "c2", type: :implies, weight: 0.8})

      graph =
        Graph.new()
        |> Graph.put_claim(c1)
        |> Graph.put_claim(c2)

      {:ok, graph} = Graph.put_relation(graph, rel1)

      prolog = Exporter.export(graph)

      # All claims present
      assert String.contains?(prolog, "claim(c1,")
      assert String.contains?(prolog, "claim(c2,")

      # Claim details preserved
      assert String.contains?(prolog, "alice")
      assert String.contains?(prolog, "age")
      assert String.contains?(prolog, "0.95")

      # Relations preserved
      assert String.contains?(prolog, "implies(c1, c2,")
    end

    test "findings queries match actual findings" do
      findings = %Findings{
        contradictions: [
          %{source_id: "c1", target_id: "c2", rule: "R2"}
        ],
        missing_requirements: [
          %{source_id: "c3", missing_id: "c4", rule: "R3"}
        ],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      queries = Exporter.findings_to_queries(findings)

      assert String.contains?(queries, "contradiction(c1, c2)")
      assert String.contains?(queries, "missing_requirement(c3, c4)")
    end
  end

  describe "DIL <-> Findings integration" do
    test "DIL format captures all finding types" do
      findings = %Findings{
        contradictions: [
          %{
            type: :direct_contradiction,
            source_id: "c1",
            target_id: "c2",
            reason: "Direct conflict",
            severity: 0.8,
            rule: "R2",
            relation: %{},
            meta: %{dil_integration_hook: true, lean_proof_hook: true}
          }
        ],
        missing_requirements: [
          %{
            type: :missing_requirement,
            source_id: "c3",
            missing_id: "c4",
            reason: "Missing required claim",
            severity: 0.6,
            rule: "R3",
            relation: %{},
            meta: %{mycelial_growth_hint: true}
          }
        ],
        implied_missing: [
          %{
            type: :implied_missing,
            source_id: "c5",
            missing_id: "c6",
            reason: "Implied but missing",
            severity: 0.4,
            rule: "R4",
            relation: %{},
            meta: %{}
          }
        ],
        notes: [],
        meta: %{}
      }

      dil = DILAdapter.to_dil_format(findings)

      # Contradictions become decision events
      assert length(dil.decision_events) == 1
      event = hd(dil.decision_events)
      assert event.event_type == :contradiction_detected

      # Gaps become integrity constraints
      assert length(dil.integrity_constraints) == 2

      # Metadata captures lean proof status
      assert dil.metadata.lean_verification_pending == true
    end

    test "DIL import creates valid graph" do
      dil_data = %{
        events: [
          %{
            event_id: "e1",
            subject: :alice,
            predicate: :status,
            object: :active,
            confidence: 0.9
          },
          %{event_id: "e2", subject: :bob, predicate: :status, object: :inactive, confidence: 0.8}
        ],
        constraints: []
      }

      {:ok, graph} = DILAdapter.import_dil_data(Graph.new(), dil_data)

      assert Graph.claim_count(graph) == 2
      assert Graph.has_claim?(graph, "e1")
      assert Graph.has_claim?(graph, "e2")

      {:ok, claim} = Graph.get_claim(graph, "e1")
      assert claim.subject == :alice
      assert claim.confidence == 0.9
    end
  end

  describe "Modal <-> Claim integration" do
    test "modal operators preserve claim identity" do
      {:ok, base_claim} =
        Claim.new(%{
          id: "theorem_1",
          subject: :math,
          predicate: :proven,
          object: true,
          confidence: 1.0,
          meta: %{source: "axiom"}
        })

      # Apply different modal operators
      necessary = Modal.necessarily(base_claim)
      possible = Modal.possibly(base_claim)
      known = Modal.knows(:mathematician, base_claim)

      # Convert back to claims
      {:ok, nec_claim} = Modal.to_claim(necessary)
      {:ok, pos_claim} = Modal.to_claim(possible)
      {:ok, know_claim} = Modal.to_claim(known)

      # Original data preserved
      assert nec_claim.id == "theorem_1"
      assert nec_claim.subject == :math
      assert nec_claim.meta[:source] == "axiom"

      # Modal metadata added
      assert nec_claim.meta[:modal_type] == :necessity
      assert pos_claim.meta[:modal_type] == :possibility
      assert know_claim.meta[:modal_type] == :knowledge
      assert know_claim.meta[:modal_agent] == :mathematician
    end

    test "Kripke frame evaluation matches semantics" do
      {:ok, claim} = Claim.new(%{id: "p", subject: :x, predicate: :value, object: true})

      # Create S5 frame (reflexive, symmetric, transitive)
      frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_world(:w3)
        # Reflexive
        |> Modal.add_accessibility(:w1, :w1)
        |> Modal.add_accessibility(:w2, :w2)
        |> Modal.add_accessibility(:w3, :w3)
        # Symmetric
        |> Modal.add_accessibility(:w1, :w2)
        |> Modal.add_accessibility(:w2, :w1)
        |> Modal.add_accessibility(:w2, :w3)
        |> Modal.add_accessibility(:w3, :w2)
        # Transitive completion
        |> Modal.add_accessibility(:w1, :w3)
        |> Modal.add_accessibility(:w3, :w1)

      # Set p true in all worlds
      frame =
        frame
        |> Modal.set_valuation(:w1, "p", true)
        |> Modal.set_valuation(:w2, "p", true)
        |> Modal.set_valuation(:w3, "p", true)

      # Necessarily p should be true
      nec = Modal.necessarily(claim, world: :w1)
      assert Modal.evaluate(nec, frame) == true

      # Possibly p should be true
      pos = Modal.possibly(claim, world: :w1)
      assert Modal.evaluate(pos, frame) == true

      # Frame should be S5
      assert Modal.classify_frame(frame) == :S5
    end
  end

  describe "Adapter <-> Graph integration" do
    test "custom adapter integrates with graph operations" do
      # Define a test adapter
      defmodule TestAdapter do
        use PrismaticDeduction.Adapter

        def to_claim(%{id: id, name: name, value: value}) do
          PrismaticDeduction.Claim.new(%{
            id: id,
            subject: name,
            predicate: :has_value,
            object: value
          })
        end

        def to_claim(_), do: {:error, :invalid_format}

        def to_relations(%{related_to: target_id} = data, _graph) when is_binary(target_id) do
          case PrismaticDeduction.Relation.new(%{
                 from_id: data.id,
                 to_id: target_id,
                 type: :implies
               }) do
            {:ok, rel} -> [rel]
            _ -> []
          end
        end

        def to_relations(_, _), do: []
      end

      # Use adapter with graph
      graph = Graph.new()

      data1 = %{id: "d1", name: :entity_a, value: 100}
      data2 = %{id: "d2", name: :entity_b, value: 200, related_to: "d1"}

      {:ok, {graph, _}} = Adapter.convert(TestAdapter, data1, graph)
      {:ok, {graph, _}} = Adapter.convert(TestAdapter, data2, graph)

      assert Graph.claim_count(graph) == 2
      assert Graph.has_claim?(graph, "d1")
      assert Graph.has_claim?(graph, "d2")
    end
  end

  describe "full pipeline integration" do
    test "complete workflow from data to all exports" do
      # 1. Create claims via adapter pattern
      claims = [
        %{id: "fact1", subject: :earth, predicate: :shape, object: :spheroid, confidence: 0.99},
        %{id: "fact2", subject: :earth, predicate: :orbits, object: :sun, confidence: 0.99},
        %{
          id: "theory1",
          subject: :gravity,
          predicate: :explains,
          object: :orbits,
          confidence: 0.95
        }
      ]

      # 2. Build graph
      graph =
        Enum.reduce(claims, Graph.new(), fn c, g ->
          {:ok, claim} =
            Claim.new(%{
              id: c.id,
              subject: c.subject,
              predicate: c.predicate,
              object: c.object,
              confidence: c.confidence
            })

          Graph.put_claim(g, claim)
        end)

      # 3. Add relations
      {:ok, rel} =
        Relation.new(%{from_id: "theory1", to_id: "fact2", type: :supports, weight: 0.9})

      {:ok, graph} = Graph.put_relation(graph, rel)

      # 4. Run deduction
      findings = Rules.run(graph)

      # 5. Export to all formats
      lean = TheoremGenerator.generate(findings)
      prolog = Exporter.export(graph)
      dil = DILAdapter.to_dil_format(findings)

      # 6. Verify all exports are valid
      {:ok, :valid} = TheoremGenerator.validate_syntax(lean)
      {:ok, :valid} = Exporter.validate_syntax(prolog)
      {:ok, :valid} = DILAdapter.validate_dil_format(%{events: [], constraints: []})

      # 7. Verify content
      assert String.contains?(prolog, "earth")
      assert String.contains?(prolog, "spheroid")
      assert dil.protocol_version == "1.0.0"
    end
  end
end
