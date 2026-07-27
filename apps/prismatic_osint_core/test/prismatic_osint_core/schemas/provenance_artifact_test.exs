defmodule PrismaticOsintCore.Schemas.ProvenanceArtifactTest do
  @moduledoc """
  Changeset regression tests for the `provenance_artifacts` schema
  (ADR-028 W1 — content-addressed RAW acquisition store).
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Schemas.ProvenanceArtifact

  @valid_hash String.duplicate("ab", 32)

  defp valid_attrs(overrides \\ %{}) do
    Map.merge(
      %{
        content_hash: @valid_hash,
        raw_data: %{"ico" => "12345678"},
        request_fingerprint: String.duplicate("cd", 16),
        source_id: "czech-ares",
        fetched_at: DateTime.utc_now()
      },
      overrides
    )
  end

  test "valid attrs produce a valid changeset" do
    changeset = ProvenanceArtifact.changeset(%ProvenanceArtifact{}, valid_attrs())

    assert changeset.valid?
  end

  test "all core fields are required" do
    changeset = ProvenanceArtifact.changeset(%ProvenanceArtifact{}, %{})

    refute changeset.valid?

    for field <- [:content_hash, :raw_data, :request_fingerprint, :source_id, :fetched_at] do
      assert Keyword.has_key?(changeset.errors, field), "#{field} must be required"
    end
  end

  test "malformed content_hash is rejected" do
    changeset =
      ProvenanceArtifact.changeset(%ProvenanceArtifact{}, valid_attrs(%{content_hash: "XYZ"}))

    refute changeset.valid?
    assert Keyword.has_key?(changeset.errors, :content_hash)
  end

  test "content_hash_format/0 exposes the SHA-256 hex contract" do
    assert Regex.match?(ProvenanceArtifact.content_hash_format(), @valid_hash)
    refute Regex.match?(ProvenanceArtifact.content_hash_format(), String.upcase(@valid_hash))
  end
end
