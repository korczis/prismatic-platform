defmodule PrismaticDd.Decision.PolicyVersionProvenanceTest do
  @moduledoc """
  End-to-end provenance test for `envelope.policy_version`.

  Catches the gap where `Envelope.derive_policy_version/1` reads
  `scorecard.profile`, but nothing in the real pipeline actually
  populates it — resulting in every production envelope getting
  `"scorer-<engine>/default"` regardless of the profile the caller passed.

  Unlike `envelope_test.exs`, this test does NOT manually construct a
  fake pipeline_result. It runs `Pipeline.run/4` with real scoring opts
  and asserts the profile survives the whole chain: caller opts →
  ScoringEngine.compute → scorecard → Envelope.from_pipeline_result →
  envelope.policy_version.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.{Envelope, Pipeline, ScoringEngine}
  alias PrismaticDd.Schemas.DecisionCase

  describe "policy_version end-to-end provenance" do
    test "ScoringEngine.compute/2 includes :profile from opts in its output" do
      scorecard = ScoringEngine.compute([], profile: "hiring")
      assert Map.get(scorecard, :profile) == "hiring"
    end

    test "ScoringEngine.compute/2 defaults :profile to \"default\" when not passed" do
      scorecard = ScoringEngine.compute([])
      assert Map.get(scorecard, :profile) == "default"
    end

    test "Pipeline.run propagates profile from scoring_opts into scorecard" do
      dc = build_decision_case()
      evidence = sample_evidence()

      assert {:ok, result} =
               Pipeline.run(dc, evidence, [], scoring_opts: [profile: "finance"])

      assert Map.get(result.scorecard, :profile) == "finance"
    end

    test "envelope.policy_version reflects real profile after full pipeline run" do
      dc = build_decision_case()
      evidence = sample_evidence()

      assert {:ok, result} =
               Pipeline.run(dc, evidence, [], scoring_opts: [profile: "finance"])

      assert {:ok, envelope} = Envelope.from_pipeline_result(dc, evidence, result)

      assert envelope.policy_version =~ "scorer-"

      assert envelope.policy_version =~ "/finance",
             """
             envelope.policy_version did not contain the expected profile.
             Got: #{inspect(envelope.policy_version)}
             This indicates the profile is not propagating from scoring_opts
             through ScoringEngine.compute into scorecard.profile, breaking
             the audit trail. Without a profile in policy_version, every
             decision looks identical to every other decision regardless
             of which weight profile produced it.
             """
    end

    test "envelope.policy_version falls back to \"default\" when no profile supplied" do
      dc = build_decision_case()
      evidence = sample_evidence()

      assert {:ok, result} = Pipeline.run(dc, evidence, [])
      assert {:ok, envelope} = Envelope.from_pipeline_result(dc, evidence, result)

      # Must still be well-formed — "unknown" profile is a data quality bug,
      # "default" is the legitimate fallback.
      assert envelope.policy_version =~ ~r{\Ascorer-[^/]+/default\z}
    end

    test "envelope.policy_version override takes precedence over derived value" do
      dc = build_decision_case()
      evidence = sample_evidence()

      assert {:ok, result} =
               Pipeline.run(dc, evidence, [], scoring_opts: [profile: "finance"])

      assert {:ok, envelope} =
               Envelope.from_pipeline_result(dc, evidence, result, policy_version: "frozen-audit-v1")

      # Explicit override wins — caller can always freeze a version for
      # reproducibility or replay scenarios.
      assert envelope.policy_version == "frozen-audit-v1"
    end
  end

  # ---------------------------------------------------------------------------
  # Fixtures
  # ---------------------------------------------------------------------------

  defp build_decision_case do
    %DecisionCase{
      id: Ecto.UUID.generate(),
      title: "Investigate Test Subject",
      subject_name: "Test Subject s.r.o.",
      subject_type: "company",
      status: "open"
    }
  end

  defp sample_evidence do
    [
      %{
        id: Ecto.UUID.generate(),
        category: "legal",
        direction: "positive",
        reliability: 0.85,
        title: "Clean court record",
        source_type: "court_registry"
      },
      %{
        id: Ecto.UUID.generate(),
        category: "financial",
        direction: "negative",
        reliability: 0.7,
        title: "Late filings",
        source_type: "business_registry"
      },
      %{
        id: Ecto.UUID.generate(),
        category: "integrity",
        direction: "positive",
        reliability: 0.9,
        title: "Verified beneficial owner",
        source_type: "ares"
      }
    ]
  end
end
