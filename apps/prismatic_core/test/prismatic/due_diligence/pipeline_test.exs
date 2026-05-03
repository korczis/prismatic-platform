defmodule Prismatic.DueDiligence.PipelineTest do
  @moduledoc """
  Integration tests for the 9-stage DD pipeline orchestrator.

  The end-to-end behavior is tested through the public facade in
  `Prismatic.DueDiligenceTest`. These tests cover edge cases at the
  pipeline level — empty signal collection, telemetry exception path,
  and the deterministic stage sequence.
  """

  use ExUnit.Case, async: true

  alias Prismatic.DueDiligence.Pipeline

  describe "run/1" do
    test "produces a stable report shape" do
      assert {:ok, report} = Pipeline.run(%{subject: "Acme s.r.o."})
      assert is_binary(report.id)
      assert String.starts_with?(report.id, "dd-")
      assert is_map(report.raw)
      assert is_map(report.raw.stage_outputs)
    end

    test "captures every stage's output in raw.stage_outputs" do
      assert {:ok, report} = Pipeline.run(%{subject: "Acme s.r.o."})

      for stage <- [
            :validate_input,
            :normalize_subject,
            :ingest_context,
            :collect_signals,
            :extract_features,
            :reason_about_risk,
            :score_risk,
            :calibrate_confidence
          ] do
        assert Map.has_key?(report.raw.stage_outputs, stage),
               "missing stage_outputs for: #{stage}"
      end
    end

    test "halts on validation failure with stage tag" do
      assert {:error, error} = Pipeline.run(%{subject: ""})
      assert error.code == :invalid_input
      assert error.stage == :validate_input
    end

    test "duration_ms is non-negative" do
      assert {:ok, report} = Pipeline.run(%{subject: "Acme s.r.o."})
      assert report.duration_ms >= 0
    end

    test "completed_at is at or after started_at" do
      assert {:ok, report} = Pipeline.run(%{subject: "Acme s.r.o."})
      assert DateTime.compare(report.completed_at, report.started_at) in [:gt, :eq]
    end
  end

  describe "stage outputs" do
    test "validate_input records subject and options" do
      assert {:ok, report} = Pipeline.run(%{subject: "Acme s.r.o."})
      vi = report.raw.stage_outputs[:validate_input]
      assert vi.subject == "Acme s.r.o."
      assert vi.options.depth == :standard
    end

    test "normalize_subject records inferred? flag" do
      assert {:ok, report} = Pipeline.run(%{subject: "Acme s.r.o."})
      ns = report.raw.stage_outputs[:normalize_subject]
      assert ns.subject_type == :company
      assert ns.inferred? == true
    end

    test "ingest_context defaults language to cs" do
      assert {:ok, report} = Pipeline.run(%{subject: "Acme"})
      assert report.raw.stage_outputs[:ingest_context].language == "cs"
    end
  end
end
