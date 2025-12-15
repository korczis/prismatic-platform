defmodule Prismatic.Formal.EpistemicIRTest do
  use ExUnit.Case, async: true

  alias Prismatic.Formal.EpistemicIR

  describe "new_claim/3" do
    test "creates valid claim with all required fields" do
      claim =
        EpistemicIR.new_claim(
          "The sky is blue",
          %{observer: "human", location: "Earth"},
          metadata: %{color: "blue"}
        )

      assert claim.type == :claim
      assert claim.status == :pending
      assert claim.content == "The sky is blue"
      assert claim.context.observer == "human"
      assert claim.metadata.color == "blue"
      assert claim.confidence == 0.5
      assert is_binary(claim.id)
      assert %DateTime{} = claim.timestamp
    end

    test "accepts custom confidence" do
      claim = EpistemicIR.new_claim("test", %{}, confidence: 0.8)
      assert claim.confidence == 0.8
    end

    test "generates unique IDs" do
      claim1 = EpistemicIR.new_claim("test1", %{})
      claim2 = EpistemicIR.new_claim("test2", %{})
      assert claim1.id != claim2.id
    end
  end

  describe "new_evidence/3" do
    test "creates valid evidence with source" do
      evidence =
        EpistemicIR.new_evidence(
          %{data: "measurement"},
          %{source: "sensor"},
          confidence: 0.9
        )

      assert evidence.type == :evidence
      assert evidence.status == :verified
      assert evidence.content.data == "measurement"
      assert evidence.confidence == 0.9
    end

    test "marks evidence as verified by default" do
      evidence = EpistemicIR.new_evidence(%{}, %{})
      assert evidence.status == :verified
    end
  end

  describe "new_proof/3" do
    test "creates valid proof with method" do
      proof =
        EpistemicIR.new_proof(
          %{theorem: "P -> Q", steps: ["step1", "step2"]},
          %{method: "lean4"},
          confidence: 1.0
        )

      assert proof.type == :proof
      assert proof.status == :proven
      assert proof.content.theorem == "P -> Q"
      assert proof.confidence == 1.0
    end

    test "marks proof as proven by default" do
      proof = EpistemicIR.new_proof(%{}, %{})
      assert proof.status == :proven
    end
  end

  describe "new_verdict/3" do
    test "creates valid verdict with decision" do
      verdict =
        EpistemicIR.new_verdict(
          %{decision: :accept, rationale: "Strong evidence"},
          %{judge: "system"},
          confidence: 0.95
        )

      assert verdict.type == :verdict
      assert verdict.status == :final
      assert verdict.content.decision == :accept
      assert verdict.confidence == 0.95
    end

    test "marks verdict as final by default" do
      verdict = EpistemicIR.new_verdict(%{}, %{})
      assert verdict.status == :final
    end
  end

  describe "from_trinity_result/1" do
    test "converts Trinity Bridge result to IR" do
      result = %{
        claim: "Test claim",
        kuzu_result: %{nodes: []},
        prolog_result: %{consistent: true},
        lean4_result: %{proof: "valid"},
        confidence: 0.85,
        verification_id: "v123"
      }

      ir = EpistemicIR.from_trinity_result(result)

      assert ir.type == :verdict
      assert ir.content.claim == "Test claim"
      assert ir.confidence == 0.85
      assert ir.provenance.verification_id == "v123"
    end

    test "handles missing optional fields" do
      result = %{claim: "Test", confidence: 0.5}
      ir = EpistemicIR.from_trinity_result(result)

      assert ir.type == :verdict
      assert ir.confidence == 0.5
    end
  end

  describe "aggregate_evidence/1" do
    test "aggregates multiple evidence nodes into verdict" do
      evidence_list = [
        EpistemicIR.new_evidence(%{data: "e1"}, %{}, confidence: 0.8),
        EpistemicIR.new_evidence(%{data: "e2"}, %{}, confidence: 0.9),
        EpistemicIR.new_evidence(%{data: "e3"}, %{}, confidence: 0.7)
      ]

      verdict = EpistemicIR.aggregate_evidence(evidence_list)

      assert verdict.type == :verdict
      assert verdict.status == :final
      # Average confidence: (0.8 + 0.9 + 0.7) / 3 = 0.8
      assert_in_delta verdict.confidence, 0.8, 0.01
      assert length(verdict.dependencies) == 3
    end

    test "handles empty evidence list" do
      verdict = EpistemicIR.aggregate_evidence([])

      assert verdict.type == :verdict
      assert verdict.confidence == 0.0
      assert verdict.dependencies == []
    end

    test "handles single evidence" do
      evidence = EpistemicIR.new_evidence(%{data: "e1"}, %{}, confidence: 0.85)
      verdict = EpistemicIR.aggregate_evidence([evidence])

      assert verdict.confidence == 0.85
      assert length(verdict.dependencies) == 1
    end
  end

  describe "to_json/1" do
    test "exports IR node to JSON" do
      claim = EpistemicIR.new_claim("Test claim", %{source: "test"})
      {:ok, json} = EpistemicIR.to_json(claim)

      assert is_binary(json)
      {:ok, decoded} = Jason.decode(json)

      assert decoded["type"] == "claim"
      assert decoded["content"] == "Test claim"
      assert decoded["context"]["source"] == "test"
    end

    test "includes all fields in JSON" do
      claim = EpistemicIR.new_claim("Test", %{}, metadata: %{key: "value"})
      {:ok, json} = EpistemicIR.to_json(claim)
      {:ok, decoded} = Jason.decode(json)

      assert Map.has_key?(decoded, "id")
      assert Map.has_key?(decoded, "type")
      assert Map.has_key?(decoded, "status")
      assert Map.has_key?(decoded, "confidence")
      assert Map.has_key?(decoded, "timestamp")
    end
  end

  describe "to_markdown/1" do
    test "exports claim to markdown" do
      claim = EpistemicIR.new_claim("Test claim", %{source: "test"})
      markdown = EpistemicIR.to_markdown(claim)

      assert is_binary(markdown)
      assert markdown =~ "# Epistemic IR Node"
      assert markdown =~ "**Type**: claim"
      assert markdown =~ "Test claim"
    end

    test "includes confidence in markdown" do
      claim = EpistemicIR.new_claim("Test", %{}, confidence: 0.85)
      markdown = EpistemicIR.to_markdown(claim)

      assert markdown =~ "**Confidence**: 0.85"
    end
  end

  describe "to_prolog/1" do
    test "exports to Prolog facts" do
      claim = EpistemicIR.new_claim("The sky is blue", %{})
      prolog = EpistemicIR.to_prolog(claim)

      assert is_binary(prolog)
      assert prolog =~ "claim("
      assert prolog =~ claim.id
    end

    test "handles evidence export" do
      evidence = EpistemicIR.new_evidence(%{data: "test"}, %{})
      prolog = EpistemicIR.to_prolog(evidence)

      assert prolog =~ "evidence("
    end
  end

  describe "to_lean4/1" do
    test "exports to Lean4 syntax" do
      proof = EpistemicIR.new_proof(%{theorem: "P -> Q"}, %{})
      lean4 = EpistemicIR.to_lean4(proof)

      assert is_binary(lean4)
      assert lean4 =~ "theorem"
      assert lean4 =~ proof.id
    end

    test "includes confidence as axiom" do
      claim = EpistemicIR.new_claim("Test", %{}, confidence: 0.9)
      lean4 = EpistemicIR.to_lean4(claim)

      assert lean4 =~ "confidence"
      assert lean4 =~ "0.9"
    end
  end

  describe "validate/1" do
    test "validates correct IR node" do
      claim = EpistemicIR.new_claim("Test", %{})
      assert {:ok, _} = EpistemicIR.validate(claim)
    end

    test "rejects invalid IR node" do
      # Missing required fields
      invalid = %{type: :claim}
      assert {:error, _} = EpistemicIR.validate(invalid)
    end

    test "validates confidence range" do
      claim = %{EpistemicIR.new_claim("Test", %{}) | confidence: 1.5}
      assert {:error, _} = EpistemicIR.validate(claim)

      claim2 = %{EpistemicIR.new_claim("Test", %{}) | confidence: -0.1}
      assert {:error, _} = EpistemicIR.validate(claim2)
    end
  end

  describe "update_status/2" do
    test "updates IR node status" do
      claim = EpistemicIR.new_claim("Test", %{})
      updated = EpistemicIR.update_status(claim, :verified)

      assert updated.status == :verified
      # ID unchanged
      assert updated.id == claim.id
    end
  end

  describe "add_dependency/2" do
    test "adds dependency to IR node" do
      claim = EpistemicIR.new_claim("Test", %{})
      evidence = EpistemicIR.new_evidence(%{}, %{})

      updated = EpistemicIR.add_dependency(claim, evidence.id)

      assert evidence.id in updated.dependencies
    end

    test "prevents duplicate dependencies" do
      claim = EpistemicIR.new_claim("Test", %{})
      evidence_id = "ev_123"

      updated =
        claim
        |> EpistemicIR.add_dependency(evidence_id)
        |> EpistemicIR.add_dependency(evidence_id)

      assert length(updated.dependencies) == 1
    end
  end

  describe "merge_contexts/2" do
    test "merges two IR node contexts" do
      claim1 = EpistemicIR.new_claim("Test1", %{a: 1, b: 2})
      claim2 = EpistemicIR.new_claim("Test2", %{b: 3, c: 4})

      merged = EpistemicIR.merge_contexts(claim1, claim2)

      assert merged.context.a == 1
      # claim2 value wins
      assert merged.context.b == 3
      assert merged.context.c == 4
    end
  end

  describe "calculate_combined_confidence/1" do
    test "calculates combined confidence from dependencies" do
      evidence1 = EpistemicIR.new_evidence(%{}, %{}, confidence: 0.8)
      evidence2 = EpistemicIR.new_evidence(%{}, %{}, confidence: 0.9)

      claim =
        EpistemicIR.new_claim("Test", %{})
        |> EpistemicIR.add_dependency(evidence1.id)
        |> EpistemicIR.add_dependency(evidence2.id)

      # Should calculate based on dependency confidences
      combined = EpistemicIR.calculate_combined_confidence(claim)
      assert is_float(combined)
      assert combined >= 0.0 and combined <= 1.0
    end
  end

  describe "edge cases" do
    test "handles very long content" do
      long_content = String.duplicate("a", 10_000)
      claim = EpistemicIR.new_claim(long_content, %{})

      assert claim.content == long_content
      {:ok, json} = EpistemicIR.to_json(claim)
      assert is_binary(json)
    end

    test "handles unicode content" do
      unicode_content = "Test with émojis 🎉 and Čeština"
      claim = EpistemicIR.new_claim(unicode_content, %{})

      assert claim.content == unicode_content
      markdown = EpistemicIR.to_markdown(claim)
      assert markdown =~ unicode_content
    end

    test "handles empty context" do
      claim = EpistemicIR.new_claim("Test", %{})
      assert claim.context == %{}
    end

    test "handles deeply nested context" do
      nested_context = %{
        level1: %{
          level2: %{
            level3: %{data: "deep"}
          }
        }
      }

      claim = EpistemicIR.new_claim("Test", nested_context)
      assert get_in(claim.context, [:level1, :level2, :level3, :data]) == "deep"
    end
  end

  describe "concurrent operations" do
    test "creates unique IDs under concurrent load" do
      tasks =
        for _ <- 1..100 do
          Task.async(fn -> EpistemicIR.new_claim("Test", %{}) end)
        end

      claims = Task.await_many(tasks)
      ids = Enum.map(claims, & &1.id)

      assert length(Enum.uniq(ids)) == 100
    end
  end
end
