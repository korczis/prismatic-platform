defmodule Prismatic.Investigations.EpistemicReportTest do
  @moduledoc """
  Changeset regression tests for the `epistemic_reports` schema, including
  the ADR-028 W3 structured `claims` custody validation.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Investigations.EpistemicReport

  @valid_hash String.duplicate("ab", 32)
  @uuid Ecto.UUID.generate()

  defp valid_attrs(overrides \\ %{}) do
    Map.merge(
      %{
        case_id: @uuid,
        run_id: @uuid,
        summary: "Report summary",
        sections: [%{title: "S1", content: "C1", confidence: 0.9}]
      },
      overrides
    )
  end

  test "valid attrs produce a valid changeset" do
    changeset = EpistemicReport.changeset(%EpistemicReport{}, valid_attrs())

    assert changeset.valid?
  end

  test "case_id, run_id and summary are required" do
    changeset = EpistemicReport.changeset(%EpistemicReport{}, %{})

    refute changeset.valid?

    # :sections is also in validate_required but its schema default of []
    # satisfies the check, so only the nil-able fields error here.
    for field <- [:case_id, :run_id, :summary] do
      assert Keyword.has_key?(changeset.errors, field), "#{field} must be required"
    end
  end

  test "sections without title/content/confidence keys are rejected" do
    changeset =
      EpistemicReport.changeset(
        %EpistemicReport{},
        valid_attrs(%{sections: [%{"loose" => "map"}]})
      )

    refute changeset.valid?
    assert Keyword.has_key?(changeset.errors, :sections)
  end

  test "summary over 5000 characters is rejected" do
    changeset =
      EpistemicReport.changeset(
        %EpistemicReport{},
        valid_attrs(%{summary: String.duplicate("x", 5001)})
      )

    refute changeset.valid?
    assert Keyword.has_key?(changeset.errors, :summary)
  end

  test "claims with custody links are accepted (ADR-028 W3)" do
    claims = [%{"text" => "Backed claim", "artifact_hash" => @valid_hash}]

    changeset = EpistemicReport.changeset(%EpistemicReport{}, valid_attrs(%{claims: claims}))

    assert changeset.valid?
  end

  test "claims without custody links are rejected (ADR-028 W3)" do
    claims = [%{"text" => "Unbacked claim"}]

    changeset = EpistemicReport.changeset(%EpistemicReport{}, valid_attrs(%{claims: claims}))

    refute changeset.valid?
    assert {msg, _} = changeset.errors[:claims]
    assert msg =~ "custody link"
  end
end
