defmodule Prismatic.DueDiligencePropertyTest do
  @moduledoc """
  Property-based tests for `Prismatic.DueDiligence.run/1`.

  These tests assert the report contract holds across any well-formed
  input — the LiveView and downstream consumers depend on a stable
  output shape, so contract drift would silently break the UI.

  We do NOT assert specific risk/confidence values (those are
  non-deterministic w.r.t. signal collection). We only assert the
  shape contract.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.DueDiligence

  # Generators ────────────────────────────────────────────────────────

  defp non_empty_subject do
    StreamData.string(:alphanumeric, min_length: 1, max_length: 50)
    |> StreamData.filter(&(String.trim(&1) != ""))
  end

  defp subject_type_atom,
    do: StreamData.member_of([:company, :person, :unknown])

  defp depth_atom,
    do: StreamData.member_of([:basic, :standard, :deep])

  defp jurisdiction,
    do:
      StreamData.member_of([
        "CZ",
        "SK",
        "DE",
        "AT",
        "GB",
        "US",
        nil
      ])

  # Properties ────────────────────────────────────────────────────────

  @tag :property
  property "any non-empty subject yields a report with the full contract shape" do
    check all subject <- non_empty_subject(),
              type <- subject_type_atom(),
              depth <- depth_atom(),
              jurisdiction <- jurisdiction(),
              max_runs: 50 do
      input = %{
        subject: subject,
        subject_type: type,
        context: %{jurisdiction: jurisdiction, language: "cs"},
        options: %{depth: depth, sources: [:internal, :osint], timeout_ms: 30_000}
      }

      assert {:ok, report} = DueDiligence.run(input)

      # Top-level keys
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
        assert Map.has_key?(report, key), "missing top-level key: #{key} for subject=#{inspect(subject)}"
      end

      # Type invariants
      assert is_binary(report.id)
      assert is_binary(report.subject)
      assert is_atom(report.subject_type)
      assert report.status in [:completed, :degraded, :failed]
      assert %DateTime{} = report.started_at
      assert %DateTime{} = report.completed_at
      assert is_integer(report.duration_ms) and report.duration_ms >= 0

      # Risk shape + invariants
      assert is_float(report.risk.score)
      assert report.risk.score >= 0.0 and report.risk.score <= 1.0
      assert report.risk.level in [:low, :medium, :high, :critical, :unknown]
      assert is_list(report.risk.drivers)

      # Confidence shape + invariants
      assert is_float(report.confidence.score)
      assert report.confidence.score >= 0.0 and report.confidence.score <= 1.0
      assert report.confidence.level in [:low, :medium, :high]
      assert is_list(report.confidence.reasons)

      # Summary shape
      assert is_binary(report.summary.headline)
      assert is_binary(report.summary.executive_summary)
      assert is_list(report.summary.key_findings)

      # Collections are lists
      assert is_list(report.signals)
      assert is_list(report.sources)
      assert is_list(report.reasoning)
      assert is_list(report.flags)

      # Raw stage outputs are a map
      assert is_map(report.raw.stage_outputs)
    end
  end

  @tag :property
  property "subject is preserved verbatim (after trim)" do
    check all subject <- non_empty_subject(), max_runs: 30 do
      assert {:ok, report} = DueDiligence.run(%{subject: subject})
      assert report.subject == String.trim(subject)
    end
  end

  @tag :property
  property "every signal conforms to the signal contract" do
    check all subject <- non_empty_subject(), max_runs: 20 do
      assert {:ok, report} = DueDiligence.run(%{subject: subject})

      for signal <- report.signals do
        assert is_binary(signal.id)
        assert is_atom(signal.type)
        assert is_binary(signal.label)
        assert is_float(signal.weight)
        assert signal.weight >= 0.0 and signal.weight <= 1.0
        assert is_float(signal.confidence)
        assert signal.confidence >= 0.0 and signal.confidence <= 1.0
        assert is_binary(signal.source)
        assert is_list(signal.evidence)
        assert is_list(signal.flags)
      end
    end
  end

  @tag :property
  property "empty / whitespace-only subjects are rejected with :invalid_input" do
    check all whitespace <- StreamData.string([?\s, ?\t, ?\n], min_length: 0, max_length: 5),
              max_runs: 20 do
      assert {:error, error} = DueDiligence.run(%{subject: whitespace})
      assert error.code == :invalid_input
    end
  end

  @tag :property
  property "non-string / non-map inputs do not crash the pipeline" do
    check all bad_input <-
                StreamData.one_of([
                  StreamData.integer(),
                  StreamData.boolean(),
                  StreamData.atom(:alphanumeric),
                  StreamData.constant(nil),
                  StreamData.list_of(StreamData.integer())
                ]),
              max_runs: 20 do
      result = DueDiligence.run(bad_input)
      assert match?({:error, %{code: :invalid_input}}, result)
    end
  end
end
