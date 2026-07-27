defmodule Prismatic.Investigations.CustodyWalkAcceptanceTest do
  @moduledoc """
  ADR-028 acceptance criterion — the NCLB gate for the "full provenance"
  claim (end-to-end chain of custody over persisted data only).

  > Given a fresh case, run one OSINT acquisition and one DD acquisition,
  > derive a finding, emit a report, export it with a manifest. Then, using
  > ONLY persisted data: for every claim in the report, walk
  > claim → ir_result → artifact_hash → artifact row, recompute SHA-256
  > over raw_data, match content_hash, and verify the manifest signature.
  > Any broken link or hash mismatch fails the test.

  Both acquisition legs go through the canonical RAW store
  (`provenance_artifacts`, ADR-028 Amendment 1) — the OSINT leg with an
  OSINT tool `source_id`, the DD leg with a DD source `source_id`.
  (`dd_fetch_records` has no migration anywhere in the tree — it is a
  schema without a table; the projection path in ADR-028 W1 therefore has
  no live data to project. Recorded as a follow-up finding, not silently
  papered over.)

  Until this test passes in CI, no external "full provenance" claim may be
  made (NCLB pillar).
  """

  use Prismatic.DataCase, async: false

  setup do
    # The umbrella config points :prismatic_osint_core at PrismaticWeb.Repo,
    # which is a plain delegator module (no repo process) — the runtime
    # availability check would report :repo_unavailable. Point it at the
    # real (sandboxed) Prismatic.Repo, the same physical database.
    previous = Application.get_env(:prismatic_osint_core, :repo)
    Application.put_env(:prismatic_osint_core, :repo, Prismatic.Repo)
    on_exit(fn -> Application.put_env(:prismatic_osint_core, :repo, previous) end)
    :ok
  end

  alias Prismatic.Investigations
  alias Prismatic.Investigations.EpistemicReport
  alias Prismatic.Investigations.IRResult
  alias Prismatic.Investigations.ProvenanceManifests
  alias Prismatic.Repo
  alias PrismaticOsintCore.ProvenanceArtifacts

  test "end-to-end custody walk: claim -> ir_result -> artifact -> recomputed hash -> signed manifest" do
    # --- Acquisition leg 1: OSINT tool raw response ---
    osint_raw = %{"ico" => "12345678", "obchodniJmeno" => "ACME s.r.o.", "stav" => "aktivni"}
    osint_fp = ProvenanceArtifacts.compute_request_fingerprint("czech-ares", "12345678", %{})

    assert {:ok, osint_artifact} =
             ProvenanceArtifacts.create_from_raw(%{
               raw_data: osint_raw,
               source_id: "czech-ares",
               request_fingerprint: osint_fp,
               source_url: "https://ares.gov.cz/ekonomicke-subjekty/12345678"
             })

    # --- Acquisition leg 2: DD source raw fetch ---
    dd_raw = %{"subject" => "ACME s.r.o.", "insolvency" => [], "checked" => true}
    dd_fp = ProvenanceArtifacts.compute_request_fingerprint("dd:justice-cz", "ACME s.r.o.", %{})

    assert {:ok, dd_artifact} =
             ProvenanceArtifacts.create_from_raw(%{
               raw_data: dd_raw,
               source_id: "dd:justice-cz",
               request_fingerprint: dd_fp
             })

    # --- Fresh case + run ---
    {:ok, case_record} =
      Investigations.create_case(%{
        identifier: "custody-walk-#{System.unique_integer([:positive])}@example.com",
        identifier_type: :email
      })

    {:ok, run} = Investigations.start_epistemic_run(case_record)

    # --- Derived finding: ir_result linking BOTH raw artifacts (W3) ---
    ir_result =
      %IRResult{}
      |> IRResult.changeset(%{
        run_id: run.id,
        agent_id: "custody-walk-analyst",
        artifact_type: :analysis,
        confidence: 0.9,
        data: %{"risk_level" => "low", "basis" => "registry + insolvency check"},
        artifact_hashes: [osint_artifact.content_hash, dd_artifact.content_hash]
      })
      |> Repo.insert!()

    # --- Report with custody-linked claims (W3 ratchet shape) ---
    report =
      %EpistemicReport{}
      |> EpistemicReport.changeset(%{
        case_id: case_record.id,
        run_id: run.id,
        summary: "Custody walk acceptance report",
        sections: [%{title: "Findings", content: "Low risk", confidence: 0.9}],
        claims: [
          %{
            "text" => "Subject is an active company per ARES",
            "ir_result_id" => ir_result.id,
            "artifact_hash" => osint_artifact.content_hash
          },
          %{
            "text" => "No insolvency records found",
            "ir_result_id" => ir_result.id,
            "artifact_hash" => dd_artifact.content_hash
          }
        ]
      })
      |> Repo.insert!()

    # --- Export with signed manifest (W5) ---
    assert {:ok, _manifest} = ProvenanceManifests.create_for_report(report)

    # ============== THE WALK — persisted data only ==============
    manifest = ProvenanceManifests.get_by_report_id(report.id)
    assert manifest, "manifest row must be persisted"

    claims = manifest.body["claims"]
    assert length(claims) == 2

    for claim <- claims do
      # claim -> ir_result
      walked_ir = Repo.get(IRResult, claim["ir_result_id"])
      assert walked_ir, "claim must resolve to a persisted ir_result"

      # ir_result -> artifact_hash
      assert claim["artifact_hash"] in walked_ir.artifact_hashes,
             "claim artifact_hash must be among the ir_result input hashes"

      # artifact_hash -> artifact row
      assert {:ok, artifact} = ProvenanceArtifacts.get_by_hash(claim["artifact_hash"])

      # recompute SHA-256 over raw_data, match content_hash
      assert :ok = ProvenanceArtifacts.verify_integrity(artifact)
    end

    # verify the manifest signature (ED25519 over canonical body)
    assert {:ok, :valid} = ProvenanceManifests.verify(manifest)
  end

  test "a broken link fails the walk: claim pointing to a non-persisted artifact" do
    {:ok, case_record} =
      Investigations.create_case(%{
        identifier: "custody-broken-#{System.unique_integer([:positive])}@example.com",
        identifier_type: :email
      })

    {:ok, run} = Investigations.start_epistemic_run(case_record)
    phantom_hash = String.duplicate("99", 32)

    report =
      %EpistemicReport{}
      |> EpistemicReport.changeset(%{
        case_id: case_record.id,
        run_id: run.id,
        summary: "Broken chain report",
        sections: [%{title: "S", content: "C", confidence: 0.5}],
        claims: [
          %{
            "text" => "Claim with no backing artifact",
            "ir_result_id" => Ecto.UUID.generate(),
            "artifact_hash" => phantom_hash
          }
        ]
      })
      |> Repo.insert!()

    {:ok, manifest} = ProvenanceManifests.create_for_report(report)

    [claim] = manifest.body["claims"]
    assert {:error, :not_found} = ProvenanceArtifacts.get_by_hash(claim["artifact_hash"])
  end

  test "a tampered artifact fails integrity recomputation" do
    raw = %{"value" => "original"}
    fp = ProvenanceArtifacts.compute_request_fingerprint("tamper-check", "q", %{})

    {:ok, artifact} =
      ProvenanceArtifacts.create_from_raw(%{
        raw_data: raw,
        source_id: "tamper-check",
        request_fingerprint: fp
      })

    tampered = %{artifact | raw_data: %{"value" => "FORGED"}}

    assert {:error, :hash_mismatch} = ProvenanceArtifacts.verify_integrity(tampered)
  end
end
