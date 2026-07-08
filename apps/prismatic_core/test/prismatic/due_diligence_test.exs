defmodule Prismatic.DueDiligenceTest do
  use ExUnit.Case, async: true

  alias Prismatic.DueDiligence

  # doctest  Prismatic.DueDiligence
  # (broken: %{...} placeholder in @doc)

  describe "run/1 with valid input" do
    test "returns {:ok, report} for minimal input" do
      assert {:ok, report} = DueDiligence.run(%{subject: "Acme s.r.o."})

      assert report.subject == "Acme s.r.o."
      assert is_binary(report.id)
      assert is_float(report.risk.score)
      assert is_float(report.confidence.score)
      assert is_list(report.signals)
      assert report.status in [:completed, :degraded]
      assert %DateTime{} = report.started_at
      assert %DateTime{} = report.completed_at
      assert is_integer(report.duration_ms) and report.duration_ms >= 0
    end

    test "infers subject_type from company suffix" do
      assert {:ok, report} = DueDiligence.run(%{subject: "Acme s.r.o."})
      assert report.subject_type == :company
    end

    test "honors explicit subject_type" do
      assert {:ok, report} = DueDiligence.run(%{subject: "John Doe", subject_type: :person})
      assert report.subject_type == :person
    end

    test "trims whitespace from subject" do
      assert {:ok, report} = DueDiligence.run(%{subject: "  Acme  "})
      assert report.subject == "Acme"
    end

    test "produces stable shape with all required slots" do
      assert {:ok, report} = DueDiligence.run(%{subject: "Acme s.r.o."})

      for key <- [
            :id,
            :subject,
            :subject_type,
            :status,
            :started_at,
            :completed_at,
            :duration_ms,
            :summary,
            :risk,
            :confidence,
            :signals,
            :sources,
            :reasoning,
            :flags,
            :raw
          ] do
        assert Map.has_key?(report, key), "missing key: #{key}"
      end

      assert Map.has_key?(report.summary, :headline)
      assert Map.has_key?(report.summary, :executive_summary)
      assert Map.has_key?(report.summary, :key_findings)
      assert Map.has_key?(report.risk, :score)
      assert Map.has_key?(report.risk, :level)
      assert Map.has_key?(report.risk, :drivers)
      assert Map.has_key?(report.confidence, :score)
      assert Map.has_key?(report.confidence, :level)
      assert Map.has_key?(report.confidence, :reasons)
      assert Map.has_key?(report.raw, :stage_outputs)
    end

    test "accepts string keys for input" do
      assert {:ok, report} =
               DueDiligence.run(%{
                 "subject" => "Acme s.r.o.",
                 "context" => %{"jurisdiction" => "CZ"}
               })

      assert report.subject == "Acme s.r.o."
    end
  end

  describe "run/1 with invalid input" do
    test "rejects empty subject" do
      assert {:error, error} = DueDiligence.run(%{subject: ""})
      assert error.code == :invalid_input
    end

    test "rejects whitespace-only subject" do
      assert {:error, error} = DueDiligence.run(%{subject: "   "})
      assert error.code == :invalid_input
    end

    test "rejects missing subject" do
      assert {:error, error} = DueDiligence.run(%{})
      assert error.code == :invalid_input
    end

    test "rejects non-string subject" do
      assert {:error, error} = DueDiligence.run(%{subject: 123})
      assert error.code == :invalid_input
    end

    test "rejects non-map input" do
      assert {:error, error} = DueDiligence.run("not a map")
      assert error.code == :invalid_input
    end
  end

  describe "degraded behavior when no external data" do
    test "report is degraded when no external evidence" do
      assert {:ok, report} = DueDiligence.run(%{subject: "Some Random Subject"})

      assert report.status == :degraded
      assert Enum.any?(report.flags, &(&1.code == :no_external_data))
    end

    test "confidence is reduced when no external evidence" do
      assert {:ok, report} = DueDiligence.run(%{subject: "Some Random Subject"})
      assert report.confidence.score < 0.5
    end

    test "risk level is :unknown when zero evidence" do
      assert {:ok, report} = DueDiligence.run(%{subject: "Acme s.r.o."})
      assert report.risk.level == :unknown
    end

    test "key_findings is a list even when no signals" do
      assert {:ok, report} = DueDiligence.run(%{subject: "Acme s.r.o."})
      assert is_list(report.summary.key_findings)
    end
  end

  describe "telemetry emission" do
    setup do
      handler_id = "dd-test-#{System.unique_integer()}"
      test_pid = self()

      events = [
        [:prismatic, :decision_pipeline, :run, :start],
        [:prismatic, :decision_pipeline, :run, :stop],
        [:prismatic, :decision_pipeline, :stage, :stop]
      ]

      :telemetry.attach_many(
        handler_id,
        events,
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn -> :telemetry.detach(handler_id) end)

      :ok
    end

    test "emits run.start and run.stop" do
      DueDiligence.run(%{subject: "Acme s.r.o."})

      assert_receive {:telemetry, [:prismatic, :decision_pipeline, :run, :start], _, meta1},
                     1000

      assert is_binary(meta1.run_id)

      assert_receive {:telemetry, [:prismatic, :decision_pipeline, :run, :stop], measurements, meta2},
                     1000

      assert is_integer(measurements.duration_ms)
      assert meta2.status in [:ok, :error]
      assert meta2.run_id == meta1.run_id
    end

    test "emits stage.stop for every stage on success" do
      DueDiligence.run(%{subject: "Acme s.r.o."})

      stage_events = collect_stage_events([])

      stage_names = Enum.map(stage_events, & &1.metadata.stage)

      for required <- [
            :validate_input,
            :normalize_subject,
            :ingest_context,
            :collect_signals,
            :extract_features,
            :reason_about_risk,
            :score_risk,
            :calibrate_confidence,
            :assemble_report
          ] do
        assert required in stage_names, "missing stage telemetry: #{required}"
      end
    end

    test "emits stage.stop with status :error on validation failure" do
      DueDiligence.run(%{subject: ""})

      stage_events = collect_stage_events([])

      assert Enum.any?(stage_events, fn e ->
               e.metadata.stage == :validate_input and e.metadata.status == :error
             end)
    end

    defp collect_stage_events(acc) do
      receive do
        {:telemetry, [:prismatic, :decision_pipeline, :stage, :stop], measurements, metadata} ->
          collect_stage_events([%{measurements: measurements, metadata: metadata} | acc])
      after
        50 -> Enum.reverse(acc)
      end
    end
  end
end
