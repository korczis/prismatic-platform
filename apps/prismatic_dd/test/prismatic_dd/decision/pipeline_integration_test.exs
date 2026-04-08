defmodule PrismaticDd.Decision.PipelineIntegrationTest do
  @moduledoc """
  Integration test exercising the full decision flow:
  evidence -> pipeline -> envelope -> outcome -> reconciliation

  Uses pure functions only (no DB). Tests the complete data flow.
  """
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.{Envelope, OutcomeProcessor, Pipeline}
  alias PrismaticDd.Schemas.DecisionCase

  defp build_case(overrides \\ %{}) do
    defaults = %{
      id: Ecto.UUID.generate(),
      subject_name: "Test Corp s.r.o.",
      subject_type: "company",
      title: "Investment screening",
      status: "scoring"
    }

    struct(DecisionCase, Map.merge(defaults, overrides))
  end

  describe "full decision flow" do
    test "evidence -> pipeline -> envelope -> reconciliation" do
      # Step 1: Build a case
      case_struct = build_case()

      # Step 2: Build evidence
      evidence = [
        %{
          id: Ecto.UUID.generate(),
          title: "Clean commercial register",
          category: "legal",
          direction: "positive",
          reliability: 0.9,
          description: "Clean commercial register",
          source: "ares"
        },
        %{
          id: Ecto.UUID.generate(),
          title: "Revenue declining 30% YoY",
          category: "financial",
          direction: "negative",
          reliability: 0.8,
          description: "Revenue declining 30% YoY",
          source: "financial_report"
        },
        %{
          id: Ecto.UUID.generate(),
          title: "No media controversies found",
          category: "integrity",
          direction: "positive",
          reliability: 0.7,
          description: "No media controversies found",
          source: "media_scan"
        },
        %{
          id: Ecto.UUID.generate(),
          title: "Active court case",
          category: "legal",
          direction: "negative",
          reliability: 0.6,
          description: "Active court case",
          source: "isir"
        }
      ]

      hypotheses = []

      # Step 3: Run pipeline
      assert {:ok, result} = Pipeline.run(case_struct, evidence, hypotheses)

      assert is_map(result.scorecard)
      assert is_map(result.uncertainty)
      assert is_map(result.recommendation)

      assert result.recommendation.verdict in [
               "proceed",
               "proceed_with_conditions",
               "caution",
               "halt"
             ]

      # Step 4: Build envelope
      assert {:ok, envelope} = Envelope.from_pipeline_result(case_struct, evidence, result)

      assert envelope.case_id == case_struct.id
      assert envelope.verdict == result.recommendation.verdict
      assert String.starts_with?(envelope.trace_id, "dec_")
      assert length(envelope.evidence_refs) == 4

      # Step 5: Serialize for transport/storage
      map = Envelope.to_map(envelope)
      assert is_binary(map.generated_at)
      assert map.verdict == envelope.verdict

      # Step 6: Simulate outcome recording
      outcome = %{
        decision_case_id: case_struct.id,
        id: Ecto.UUID.generate(),
        human_decision: "accepted",
        actual_outcome: "positive",
        correctness: "correct",
        recommended_confidence: envelope.confidence,
        recommended_verdict: envelope.verdict
      }

      # Step 7: Compute calibration stats
      outcomes = [outcome]
      stats = OutcomeProcessor.calibration_stats(outcomes)
      assert stats.total_outcomes == 1
      assert stats.overall_accuracy == 1.0
    end

    test "deterministic: identical inputs produce identical envelopes" do
      case_struct = build_case(%{subject_name: "Determinism Corp"})

      evidence = [
        %{
          id: Ecto.UUID.generate(),
          title: "Clean record",
          category: "legal",
          direction: "positive",
          reliability: 0.85,
          description: "Clean record",
          source: "test"
        },
        %{
          id: Ecto.UUID.generate(),
          title: "Debt concern",
          category: "financial",
          direction: "negative",
          reliability: 0.75,
          description: "Debt concern",
          source: "test"
        }
      ]

      {:ok, r1} = Pipeline.run(case_struct, evidence, [])
      {:ok, r2} = Pipeline.run(case_struct, evidence, [])

      assert r1.scorecard.overall_score == r2.scorecard.overall_score
      assert r1.recommendation.verdict == r2.recommendation.verdict
      assert r1.recommendation.confidence == r2.recommendation.confidence
      assert r1.uncertainty.epistemic == r2.uncertainty.epistemic
    end

    test "envelope diff detects changes from new evidence" do
      case_struct = build_case(%{subject_name: "Evolving Corp"})

      evidence_v1 = [
        %{
          id: Ecto.UUID.generate(),
          title: "Clean",
          category: "legal",
          direction: "positive",
          reliability: 0.9,
          description: "Clean",
          source: "test"
        }
      ]

      new_evidence_id = Ecto.UUID.generate()

      evidence_v2 =
        evidence_v1 ++
          [
            %{
              id: new_evidence_id,
              title: "Fraud discovered",
              category: "financial",
              direction: "negative",
              reliability: 0.95,
              description: "Fraud discovered",
              source: "investigation"
            }
          ]

      {:ok, r1} = Pipeline.run(case_struct, evidence_v1, [])
      {:ok, r2} = Pipeline.run(case_struct, evidence_v2, [])

      {:ok, env1} = Envelope.from_pipeline_result(case_struct, evidence_v1, r1)
      {:ok, env2} = Envelope.from_pipeline_result(case_struct, evidence_v2, r2)

      diff = Envelope.diff(env1, env2)
      assert new_evidence_id in diff.evidence_added
      # Adding negative evidence should change evidence counts at minimum
      assert length(diff.evidence_added) == 1
    end

    test "persist/2 builds a valid changeset for a repo" do
      case_struct = build_case()

      evidence = [
        %{
          id: Ecto.UUID.generate(),
          title: "Clean",
          category: "legal",
          direction: "positive",
          reliability: 0.9,
          description: "Clean",
          source: "test"
        }
      ]

      {:ok, result} = Pipeline.run(case_struct, evidence, [])
      {:ok, envelope} = Envelope.from_pipeline_result(case_struct, evidence, result)

      # Module-based mock repo that validates the changeset without touching the DB
      defmodule TestRepo do
        @moduledoc false
        def insert(changeset) do
          if changeset.valid? do
            {:ok, Ecto.Changeset.apply_changes(changeset)}
          else
            {:error, changeset}
          end
        end
      end

      assert {:ok, record} = Envelope.persist(envelope, TestRepo)
      assert record.trace_id == envelope.trace_id
      assert record.verdict == envelope.verdict
      assert record.risk_level == to_string(envelope.risk_level)

      # Verify uncertainty tuples were serialized
      assert is_map(record.uncertainty)
    end

    test "uncertainty serialization handles tuples and nil" do
      case_struct = build_case()

      evidence = [
        %{
          id: Ecto.UUID.generate(),
          title: "Clean",
          category: "legal",
          direction: "positive",
          reliability: 0.9,
          description: "Clean",
          source: "test"
        },
        %{
          id: Ecto.UUID.generate(),
          title: "Concern",
          category: "financial",
          direction: "negative",
          reliability: 0.8,
          description: "Concern",
          source: "test"
        }
      ]

      {:ok, result} = Pipeline.run(case_struct, evidence, [])
      {:ok, envelope} = Envelope.from_pipeline_result(case_struct, evidence, result)

      # The envelope should have uncertainty with a confidence_interval tuple
      assert is_map(envelope.uncertainty)

      # Serialize via to_map (used for JSON transport)
      map = Envelope.to_map(envelope)
      assert is_map(map.uncertainty)

      # The serialized map should be JSON-safe (no tuples)
      assert {:ok, _json} = Jason.encode(map)
    end
  end
end
