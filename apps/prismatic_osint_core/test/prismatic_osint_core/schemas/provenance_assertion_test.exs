defmodule PrismaticOsintCore.Schemas.ProvenanceAssertionTest do
  @moduledoc """
  Changeset regression tests for the `provenance_assertions` schema
  (ADR-028 W2 — claims anchored to raw artifacts by hash).
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Schemas.ProvenanceAssertion

  @valid_hash String.duplicate("ef", 32)

  defp valid_attrs(overrides \\ %{}) do
    Map.merge(
      %{
        artifact_hash: @valid_hash,
        subject_entity_ref: "company:12345678",
        predicate: "osint.registry_status",
        object: %{"status" => "active"},
        confidence: 0.9,
        extractor: "test-extractor/1.0.0",
        extracted_at: DateTime.utc_now()
      },
      overrides
    )
  end

  test "valid attrs produce a valid changeset" do
    changeset = ProvenanceAssertion.changeset(%ProvenanceAssertion{}, valid_attrs())

    assert changeset.valid?
  end

  test "all fields are required (assertions without provenance are meaningless)" do
    changeset = ProvenanceAssertion.changeset(%ProvenanceAssertion{}, %{})

    refute changeset.valid?

    for field <- [
          :artifact_hash,
          :subject_entity_ref,
          :predicate,
          :object,
          :confidence,
          :extractor,
          :extracted_at
        ] do
      assert Keyword.has_key?(changeset.errors, field), "#{field} must be required"
    end
  end

  test "malformed artifact_hash is rejected" do
    changeset =
      ProvenanceAssertion.changeset(
        %ProvenanceAssertion{},
        valid_attrs(%{artifact_hash: "not-a-hash"})
      )

    refute changeset.valid?
    assert Keyword.has_key?(changeset.errors, :artifact_hash)
  end

  test "confidence outside 0.0..1.0 is rejected" do
    changeset =
      ProvenanceAssertion.changeset(%ProvenanceAssertion{}, valid_attrs(%{confidence: 1.5}))

    refute changeset.valid?
    assert Keyword.has_key?(changeset.errors, :confidence)
  end
end
