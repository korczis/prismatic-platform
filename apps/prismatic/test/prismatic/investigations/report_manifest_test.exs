defmodule Prismatic.Investigations.ReportManifestTest do
  @moduledoc """
  Changeset regression tests for the `report_manifests` schema
  (ADR-028 W5 — immutable signed export manifests).
  """

  use ExUnit.Case, async: true

  alias Prismatic.Investigations.ReportManifest

  @valid_hash String.duplicate("ab", 32)

  defp valid_attrs(overrides \\ %{}) do
    Map.merge(
      %{
        report_id: Ecto.UUID.generate(),
        case_id: Ecto.UUID.generate(),
        version: 1,
        body: %{"claims" => [], "report_content_hash" => @valid_hash},
        report_content_hash: @valid_hash,
        signature: Base.encode64("sig"),
        public_key: Base.encode64("pub"),
        algorithm: "ed25519",
        signed_at: DateTime.utc_now()
      },
      overrides
    )
  end

  test "valid attrs produce a valid changeset" do
    changeset = ReportManifest.changeset(%ReportManifest{}, valid_attrs())

    assert changeset.valid?
  end

  test "all fields are required" do
    changeset = ReportManifest.changeset(%ReportManifest{}, %{})

    refute changeset.valid?

    for field <- [:report_id, :case_id, :body, :report_content_hash, :signature, :public_key] do
      assert Keyword.has_key?(changeset.errors, field), "#{field} must be required"
    end
  end

  test "malformed report_content_hash is rejected" do
    changeset =
      ReportManifest.changeset(%ReportManifest{}, valid_attrs(%{report_content_hash: "FORGED"}))

    refute changeset.valid?
    assert {msg, _} = changeset.errors[:report_content_hash]
    assert msg =~ "SHA-256"
  end

  test "non-positive version is rejected" do
    changeset = ReportManifest.changeset(%ReportManifest{}, valid_attrs(%{version: 0}))

    refute changeset.valid?
    assert Keyword.has_key?(changeset.errors, :version)
  end

  test "schema is append-only: no updated_at field" do
    refute :updated_at in ReportManifest.__schema__(:fields)
    assert :inserted_at in ReportManifest.__schema__(:fields)
  end
end
