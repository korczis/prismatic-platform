defmodule Prismatic.Investigations.GoldenPathCustodyWalkTest do
  @moduledoc """
  ADR-028 acceptance criterion, exercised via the REAL production Golden
  Path (`OsintCollector.collect/2` -> `ReportSynthesizer.synthesize/2`) for
  the `:ico` identifier type, rather than a synthetic fixture inserted
  directly with `Repo.insert!/1`.

  Companion to `CustodyWalkAcceptanceTest`, which proves the custody-walk
  mechanics in isolation. This test proves the actual `/investigate` Golden
  Path — the code path a real user hits — produces a report whose claims
  survive the same walk, against a real, legally safe public subject
  (Ceska narodni banka, ICO 00177041 — already used as a real test subject
  elsewhere in this repo, e.g.
  `prismatic_osint_sources/test/.../ares_comprehensive_test.exs`).

  Requires network access to ares.gov.cz. If ARES is unreachable, the
  underlying agent falls back gracefully (see `OsintCollector.execute_agent_with_fallback/3`)
  and this test's claims/manifest assertions will correctly fail closed
  rather than silently passing on synthetic data.
  """

  use Prismatic.DataCase, async: false

  @moduletag :live_network

  alias Prismatic.Investigations
  alias Prismatic.Investigations.OsintCollector
  alias Prismatic.Investigations.ProvenanceManifests
  alias Prismatic.Investigations.ReportSynthesizer
  alias Prismatic.Repo
  alias PrismaticOsintCore.ProvenanceArtifacts

  @real_ico "00177041"

  test "real /investigate Golden Path for an IČO seed produces a cited, custody-verifiable dossier" do
    {:ok, case_record} =
      Investigations.create_case(%{
        identifier: @real_ico,
        identifier_type: :ico
      })

    {:ok, run} = Investigations.start_epistemic_run(case_record)

    assert {:ok, ir_results} =
             OsintCollector.collect(run.id, %{
               identifier: @real_ico,
               identifier_type: :ico,
               case_id: case_record.id
             })

    business_result =
      Enum.find(ir_results, fn r ->
        r.agent_id && String.contains?(r.agent_id, "business")
      end)

    assert business_result, "expected a czech_business_intelligence_specialist IRResult"

    assert business_result.artifact_hashes != [],
           "the real ARES agent must persist a provenance artifact and record its hash"

    assert {:ok, report} = ReportSynthesizer.synthesize(run.id)
    assert report.claims != [], "the synthesized report must carry custody-linked claims"

    # ============== THE WALK — persisted data only, real production path ==============
    for claim <- report.claims do
      ir_result_id = Map.get(claim, "ir_result_id") || Map.get(claim, :ir_result_id)
      artifact_hash = Map.get(claim, "artifact_hash") || Map.get(claim, :artifact_hash)

      walked_ir = Repo.get(Investigations.IRResult, ir_result_id)
      assert walked_ir, "claim must resolve to a persisted ir_result"
      assert artifact_hash in walked_ir.artifact_hashes

      assert {:ok, artifact} = ProvenanceArtifacts.get_by_hash(artifact_hash)
      assert :ok = ProvenanceArtifacts.verify_integrity(artifact)
      assert artifact.source_id == "czech-business-ares"
    end

    manifest = ProvenanceManifests.get_by_report_id(report.id)
    assert manifest, "a signed manifest must exist for a report with custody-linked claims"
    assert {:ok, :valid} = ProvenanceManifests.verify(manifest)
  end
end
