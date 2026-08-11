defmodule Prismatic.ErrorIntelligence.IncidentTest do
  @moduledoc """
  Pure changeset tests for the canonical Finding schema (ADR-025 D4a).

  No database required — exercises validation, enum membership, and the
  additive `finding_kind` generalization at the changeset level.
  """

  use ExUnit.Case, async: true

  alias Prismatic.ErrorIntelligence.Incident

  defp valid_attrs(overrides \\ %{}) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    Map.merge(
      %{
        fingerprint: String.duplicate("a", 64),
        first_seen_at: now,
        last_seen_at: now,
        count: 1,
        severity: :medium,
        source: :frontend_js,
        probable_cause: "boom"
      },
      overrides
    )
  end

  describe "changeset/2" do
    test "is valid with required fields and defaults finding_kind to :runtime_error" do
      changeset = Incident.changeset(%Incident{}, valid_attrs())

      assert changeset.valid?
      assert Ecto.Changeset.apply_changes(changeset).finding_kind == :runtime_error
    end

    test "accepts a non-runtime finding_kind with an adapter source" do
      changeset =
        Incident.changeset(
          %Incident{},
          valid_attrs(%{finding_kind: :test_failure, source: :test_suite})
        )

      assert changeset.valid?
    end

    test "rejects an invalid finding_kind" do
      changeset = Incident.changeset(%Incident{}, valid_attrs(%{finding_kind: :not_a_kind}))

      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :finding_kind)
    end

    test "rejects an invalid source" do
      changeset = Incident.changeset(%Incident{}, valid_attrs(%{source: :not_a_source}))

      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :source)
    end

    test "requires a 64-char fingerprint" do
      changeset = Incident.changeset(%Incident{}, valid_attrs(%{fingerprint: "short"}))

      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :fingerprint)
    end

    test "requires a positive count" do
      changeset = Incident.changeset(%Incident{}, valid_attrs(%{count: 0}))

      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :count)
    end
  end

  describe "canonical enum accessors" do
    test "source_values/0 exposes runtime and adapter sources" do
      values = Incident.source_values()

      assert :frontend_js in values
      assert :test_suite in values
      assert :dependency_audit in values
    end

    test "finding_kinds/0 exposes runtime and non-runtime kinds" do
      kinds = Incident.finding_kinds()

      assert :runtime_error in kinds
      assert :doctrine_violation in kinds
      assert length(kinds) == 10
    end
  end
end
