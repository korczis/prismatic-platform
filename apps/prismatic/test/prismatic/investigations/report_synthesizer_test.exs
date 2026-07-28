defmodule Prismatic.Investigations.ReportSynthesizerTest do
  @moduledoc """
  Tests for the ADR-028 custody-linked claim building and signed manifest
  creation added to `ReportSynthesizer`. Uses synthetic (non-network)
  IRResults with a real, locally-created provenance artifact so the test
  is fast and deterministic. The identical code path against a real live
  ARES call is exercised by
  `Prismatic.Investigations.GoldenPathCustodyWalkTest` (tagged
  `:live_network`).
  """

  use Prismatic.DataCase, async: false

  setup do
    previous = Application.get_env(:prismatic_osint_core, :repo)
    Application.put_env(:prismatic_osint_core, :repo, Prismatic.Repo)
    on_exit(fn -> Application.put_env(:prismatic_osint_core, :repo, previous) end)
    :ok
  end

  alias Prismatic.Investigations
  alias Prismatic.Investigations.IRResult
  alias Prismatic.Investigations.ProvenanceManifests
  alias Prismatic.Investigations.ReportSynthesizer
  alias Prismatic.Repo
  alias PrismaticOsintCore.ProvenanceArtifacts

  defp create_run!(identifier \\ "12345678") do
    {:ok, case_record} =
      Investigations.create_case(%{identifier: identifier, identifier_type: :ico})

    {:ok, run} = Investigations.start_epistemic_run(case_record)
    run
  end

  defp insert_ir_result!(run, attrs) do
    default = %{
      run_id: run.id,
      agent_id: "czech_business_intelligence_specialist",
      artifact_type: :osint_data,
      confidence: 0.9,
      data: %{
        "ico" => "12345678",
        "company_name" => "ACME s.r.o.",
        "is_active" => true
      }
    }

    %IRResult{}
    |> IRResult.changeset(Map.merge(default, attrs))
    |> Repo.insert!()
  end

  describe "synthesize/2 with a custody-linked IRResult" do
    test "builds a claim referencing the artifact hash and creates a signed manifest" do
      run = create_run!()

      raw = %{"obchodniJmeno" => "ACME s.r.o.", "ico" => "12345678"}

      fingerprint =
        ProvenanceArtifacts.compute_request_fingerprint("czech-business-ares", "12345678", %{})

      assert {:ok, artifact} =
               ProvenanceArtifacts.create_from_raw(%{
                 raw_data: raw,
                 source_id: "czech-business-ares",
                 request_fingerprint: fingerprint
               })

      insert_ir_result!(run, %{artifact_hashes: [artifact.content_hash]})

      assert {:ok, report} = ReportSynthesizer.synthesize(run.id)

      assert [claim] = report.claims
      assert claim["artifact_hash"] == artifact.content_hash
      assert is_binary(claim["ir_result_id"])
      assert is_binary(claim["text"]) and claim["text"] != ""

      manifest = ProvenanceManifests.get_by_report_id(report.id)
      assert manifest, "a signed manifest must exist for a report with custody-linked claims"
      assert {:ok, :valid} = ProvenanceManifests.verify(manifest)
    end

    test "uses only the first artifact hash when an IRResult carries more than one, and logs the rest" do
      import ExUnit.CaptureLog

      run = create_run!()

      fingerprint1 =
        ProvenanceArtifacts.compute_request_fingerprint("czech-business-ares", "12345678", %{})

      assert {:ok, artifact1} =
               ProvenanceArtifacts.create_from_raw(%{
                 raw_data: %{"obchodniJmeno" => "ACME s.r.o.", "ico" => "12345678"},
                 source_id: "czech-business-ares",
                 request_fingerprint: fingerprint1
               })

      fingerprint2 =
        ProvenanceArtifacts.compute_request_fingerprint("czech-business-ares", "12345678", %{
          "extra" => true
        })

      assert {:ok, artifact2} =
               ProvenanceArtifacts.create_from_raw(%{
                 raw_data: %{"obchodniJmeno" => "ACME s.r.o.", "extra" => true},
                 source_id: "czech-business-ares",
                 request_fingerprint: fingerprint2
               })

      insert_ir_result!(run, %{artifact_hashes: [artifact1.content_hash, artifact2.content_hash]})

      log =
        capture_log(fn ->
          assert {:ok, report} = ReportSynthesizer.synthesize(run.id)
          assert [claim] = report.claims
          assert claim["artifact_hash"] == artifact1.content_hash
        end)

      assert log =~ artifact2.content_hash
    end
  end

  describe "synthesize/2 without any custody-linked IRResult" do
    test "produces an empty claims list and does not create a manifest, without failing synthesis" do
      run = create_run!()

      insert_ir_result!(run, %{artifact_hashes: []})

      assert {:ok, report} = ReportSynthesizer.synthesize(run.id)
      assert report.claims == []
      refute ProvenanceManifests.get_by_report_id(report.id)
    end
  end

  describe "synthesize/2 when manifest signing genuinely fails (not :no_claims)" do
    test "report creation still succeeds; a signing failure does not roll back the report" do
      previous_key = Application.get_env(:prismatic, :manifest_signing_key)

      Application.put_env(
        :prismatic,
        :manifest_signing_key,
        {:system, "PRISMATIC_TEST_NONEXISTENT_SIGNING_KEY_VAR"}
      )

      on_exit(fn -> Application.put_env(:prismatic, :manifest_signing_key, previous_key) end)

      run = create_run!()

      raw = %{"obchodniJmeno" => "ACME s.r.o.", "ico" => "12345678"}

      fingerprint =
        ProvenanceArtifacts.compute_request_fingerprint("czech-business-ares", "12345678", %{})

      assert {:ok, artifact} =
               ProvenanceArtifacts.create_from_raw(%{
                 raw_data: raw,
                 source_id: "czech-business-ares",
                 request_fingerprint: fingerprint
               })

      insert_ir_result!(run, %{artifact_hashes: [artifact.content_hash]})

      # The signing key env var is deliberately unset, so ProvenanceManifests
      # will fail with {:signing_key_unavailable, {:env_missing, ...}} — a
      # genuine failure distinct from :no_claims. Report synthesis itself
      # must not be rolled back by this best-effort follow-up step.
      assert {:ok, report} = ReportSynthesizer.synthesize(run.id)
      assert report.claims != []

      refute ProvenanceManifests.get_by_report_id(report.id),
             "no manifest row should exist when signing genuinely fails"
    end
  end
end
