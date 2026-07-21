defmodule Prismatic.Investigations.ProvenanceManifestsTest do
  @moduledoc """
  Regression tests for ADR-028 W5 — signed report manifests.

  Covers: manifest creation from a claims-bearing report, signature
  verification, tamper detection (body + hash), and the no-claims guard.
  """

  use Prismatic.DataCase, async: false

  alias Prismatic.Investigations
  alias Prismatic.Investigations.EpistemicReport
  alias Prismatic.Investigations.ProvenanceManifests
  alias Prismatic.Repo

  @valid_hash String.duplicate("ab", 32)

  defp create_report_with_claims do
    {:ok, case_record} =
      Investigations.create_case(%{
        identifier: "manifest-test-#{System.unique_integer([:positive])}@example.com",
        identifier_type: :email
      })

    {:ok, run} = Investigations.start_epistemic_run(case_record)

    ir_result_id = Ecto.UUID.generate()

    %EpistemicReport{}
    |> EpistemicReport.changeset(%{
      case_id: case_record.id,
      run_id: run.id,
      summary: "Custody manifest test report",
      sections: [%{title: "S1", content: "C1", confidence: 0.9}],
      claims: [
        %{
          "text" => "Subject appears in insolvency register",
          "ir_result_id" => ir_result_id,
          "artifact_hash" => @valid_hash
        }
      ]
    })
    |> Repo.insert!()
  end

  test "create_for_report/1 produces an immutable signed manifest" do
    report = create_report_with_claims()

    assert {:ok, manifest} = ProvenanceManifests.create_for_report(report)
    assert manifest.report_id == report.id
    assert manifest.case_id == report.case_id
    assert [triple] = manifest.body["claims"]
    assert triple["artifact_hash"] == @valid_hash
    assert manifest.body["report_content_hash"] == manifest.report_content_hash
    assert manifest.algorithm == "ed25519"
  end

  test "verify/1 passes for an untampered manifest (after DB round-trip)" do
    report = create_report_with_claims()
    {:ok, manifest} = ProvenanceManifests.create_for_report(report)

    reloaded = ProvenanceManifests.get_by_report_id(report.id)

    assert reloaded.id == manifest.id
    assert {:ok, :valid} = ProvenanceManifests.verify(reloaded)
  end

  test "verify/1 fails when the body is tampered" do
    report = create_report_with_claims()
    {:ok, manifest} = ProvenanceManifests.create_for_report(report)

    tampered_claims = [%{"text" => "FORGED", "artifact_hash" => @valid_hash}]
    tampered = %{manifest | body: Map.put(manifest.body, "claims", tampered_claims)}

    assert {:error, _reason} = ProvenanceManifests.verify(tampered)
  end

  test "verify/1 fails when the embedded report hash is tampered" do
    report = create_report_with_claims()
    {:ok, manifest} = ProvenanceManifests.create_for_report(report)

    forged_hash = String.duplicate("00", 32)
    tampered = %{manifest | report_content_hash: forged_hash}

    assert {:error, :report_content_hash_mismatch} = ProvenanceManifests.verify(tampered)
  end

  test "create_for_report/1 rejects a report without claims" do
    report = create_report_with_claims()
    claimless = %{report | claims: []}

    assert {:error, :no_claims} = ProvenanceManifests.create_for_report(claimless)
  end
end
