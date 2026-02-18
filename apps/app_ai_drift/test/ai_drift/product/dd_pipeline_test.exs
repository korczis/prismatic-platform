defmodule AppAiDrift.Product.DDPipelineTest do
  @moduledoc """
  Tests for the DD Pipeline Engine Integration.
  """

  use ExUnit.Case, async: true

  alias AppAiDrift.Product.DDPipeline

  describe "enrich_investigation/2" do
    test "enriches investigation with drift governance context" do
      investigation = %{
        entity_id: "ent_001",
        entity_name: "Test Corp",
        findings: [%{source: "ARES", data: %{}}]
      }

      {:ok, enriched} = DDPipeline.enrich_investigation(investigation, systems: ["sys_001"])
      assert enriched.investigation == investigation
      assert is_map(enriched.drift_governance)
      assert is_map(enriched.drift_governance.assessments)
      assert Map.has_key?(enriched.drift_governance.assessments, "sys_001")
    end

    test "includes compliance by default" do
      {:ok, enriched} = DDPipeline.enrich_investigation(%{}, systems: [])
      assert Map.has_key?(enriched.drift_governance, :compliance)
    end

    test "excludes compliance when requested" do
      {:ok, enriched} =
        DDPipeline.enrich_investigation(%{}, systems: [], include_compliance: false)

      refute Map.has_key?(enriched.drift_governance, :compliance)
    end

    test "includes contract version" do
      {:ok, enriched} = DDPipeline.enrich_investigation(%{}, systems: [])
      assert is_binary(enriched.drift_governance.contract_version)
    end

    test "includes confidence summary" do
      {:ok, enriched} =
        DDPipeline.enrich_investigation(%{}, systems: ["sys_001", "sys_002"])

      summary = enriched.drift_governance.confidence_summary
      assert is_map(summary)
      assert Map.has_key?(summary, :mean)
      assert Map.has_key?(summary, :count)
      assert Map.has_key?(summary, :level)
    end
  end

  describe "generate_artifact/2" do
    setup do
      {:ok, enriched} =
        DDPipeline.enrich_investigation(
          %{entity: "test", findings: []},
          systems: ["sys_001"]
        )

      %{enriched: enriched}
    end

    test "generates artifact with required fields", %{enriched: enriched} do
      {:ok, artifact} = DDPipeline.generate_artifact(enriched)
      assert is_binary(artifact.artifact_id)
      assert artifact.artifact_type == :investigation_report
      assert artifact.content == enriched
      assert is_binary(artifact.canonical_hash)
      assert artifact.hash_algorithm == :sha512
      assert artifact.immutable == true
      assert %DateTime{} = artifact.generated_at
    end

    test "artifact hash is deterministic", %{enriched: enriched} do
      {:ok, artifact1} = DDPipeline.generate_artifact(enriched)
      {:ok, artifact2} = DDPipeline.generate_artifact(enriched)
      assert artifact1.canonical_hash == artifact2.canonical_hash
    end

    test "different content produces different hashes" do
      {:ok, artifact1} = DDPipeline.generate_artifact(%{data: "one"})
      {:ok, artifact2} = DDPipeline.generate_artifact(%{data: "two"})
      refute artifact1.canonical_hash == artifact2.canonical_hash
    end

    test "artifact hash is SHA-512 (128 hex chars)", %{enriched: enriched} do
      {:ok, artifact} = DDPipeline.generate_artifact(enriched)
      assert String.length(artifact.canonical_hash) == 128
      assert artifact.canonical_hash =~ ~r/^[0-9a-f]+$/
    end

    test "includes metadata", %{enriched: enriched} do
      {:ok, artifact} = DDPipeline.generate_artifact(enriched)
      assert is_map(artifact.metadata)
      assert artifact.metadata.content_size_bytes > 0
    end

    test "supports custom artifact type" do
      {:ok, artifact} =
        DDPipeline.generate_artifact(%{test: true}, artifact_type: :compliance_report)

      assert artifact.artifact_type == :compliance_report
      assert artifact.artifact_id =~ "compliance_report"
    end
  end

  describe "verify_artifact/1" do
    test "verifies intact artifact" do
      {:ok, enriched} = DDPipeline.enrich_investigation(%{test: true}, systems: [])
      {:ok, artifact} = DDPipeline.generate_artifact(enriched)
      assert {:ok, :verified} = DDPipeline.verify_artifact(artifact)
    end

    test "detects tampered artifact" do
      {:ok, enriched} = DDPipeline.enrich_investigation(%{test: true}, systems: [])
      {:ok, artifact} = DDPipeline.generate_artifact(enriched)

      tampered = Map.put(artifact, :content, %{test: false, tampered: true})
      assert {:error, :tampered} = DDPipeline.verify_artifact(tampered)
    end

    test "rejects invalid artifact structure" do
      assert {:error, :invalid_artifact} = DDPipeline.verify_artifact(%{})
      assert {:error, :invalid_artifact} = DDPipeline.verify_artifact(%{content: nil})
    end
  end

  describe "replay_artifact/2" do
    test "confirms reproducibility of valid artifact" do
      {:ok, enriched} = DDPipeline.enrich_investigation(%{test: true}, systems: [])
      {:ok, artifact} = DDPipeline.generate_artifact(enriched)
      {:ok, result} = DDPipeline.replay_artifact(artifact)

      assert result.match == true
      assert result.verdict == :reproducible
      assert result.original_hash == result.replayed_hash
    end

    test "detects non-reproducibility of modified artifact" do
      {:ok, enriched} = DDPipeline.enrich_investigation(%{test: true}, systems: [])
      {:ok, artifact} = DDPipeline.generate_artifact(enriched)

      modified = %{artifact | content: %{test: false}}
      {:ok, result} = DDPipeline.replay_artifact(modified)

      assert result.match == false
      assert result.verdict == :non_reproducible
    end

    test "includes replay metadata" do
      {:ok, enriched} = DDPipeline.enrich_investigation(%{}, systems: [])
      {:ok, artifact} = DDPipeline.generate_artifact(enriched)
      {:ok, result} = DDPipeline.replay_artifact(artifact)

      assert is_binary(result.original_artifact_id)
      assert %DateTime{} = result.replayed_at
      assert result.artifact_type == :investigation_report
    end
  end

  describe "process_batch/3" do
    test "processes empty batch" do
      {:ok, result} = DDPipeline.process_batch([], ["sys_001"])
      assert result.total_entities == 0
      assert result.successful == 0
      assert result.failed == 0
      assert result.results == []
    end

    test "processes batch of entities" do
      entities = [
        %{id: "ent_001", name: "Alpha Corp"},
        %{id: "ent_002", name: "Beta Inc"},
        %{id: "ent_003", name: "Gamma Ltd"}
      ]

      {:ok, result} = DDPipeline.process_batch(entities, ["sys_001"])
      assert result.total_entities == 3
      assert result.successful == 3
      assert result.failed == 0
      assert length(result.results) == 3
    end

    test "deterministic ordering of batch results" do
      entities = [
        %{id: "ent_003", name: "Gamma"},
        %{id: "ent_001", name: "Alpha"},
        %{id: "ent_002", name: "Beta"}
      ]

      {:ok, result} = DDPipeline.process_batch(entities, [])

      entity_ids = Enum.map(result.results, & &1.entity_id)
      assert entity_ids == ["ent_001", "ent_002", "ent_003"]
    end

    test "batch includes timing information" do
      {:ok, result} = DDPipeline.process_batch([], [])
      assert is_integer(result.duration_ms)
      assert result.duration_ms >= 0
      assert is_binary(result.batch_id)
      assert result.batch_id =~ "batch_"
    end

    test "batch records systems assessed" do
      systems = ["sys_001", "sys_002"]
      {:ok, result} = DDPipeline.process_batch([], systems)
      assert result.systems_assessed == systems
    end
  end
end
