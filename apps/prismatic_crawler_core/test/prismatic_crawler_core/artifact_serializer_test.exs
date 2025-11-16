defmodule PrismaticCrawlerCore.ArtifactSerializerTest do
  use ExUnit.Case, async: true

  alias PrismaticCrawlerCore.ArtifactSerializer

  describe "to_ir_result/3" do
    test "converts crawler artifact to IRResult format" do
      artifact = %{
        type: :osint_finding,
        data: %{email: "test@example.com", breaches: []},
        source_url: "https://haveibeenpwned.com/api",
        confidence: 1.0,
        timestamp: DateTime.utc_now()
      }

      ir_result = ArtifactSerializer.to_ir_result(artifact, "run-123", "test-agent")

      assert ir_result.run_id == "run-123"
      assert ir_result.agent_id == "test-agent"
      assert ir_result.result_type == :evidence
      assert ir_result.osint_data == artifact.data
      assert ir_result.confidence_score == 1.0
      assert ir_result.metadata.source_url == artifact.source_url
      assert ir_result.metadata.artifact_type == :osint_finding
    end

    test "maps html_content to osint_data" do
      artifact = %{
        type: :html_content,
        data: %{body: "test"},
        source_url: "https://example.com",
        confidence: 0.9,
        timestamp: DateTime.utc_now()
      }

      ir_result = ArtifactSerializer.to_ir_result(artifact, "run-123", "agent-1")
      assert ir_result.result_type == :osint_data
    end

    test "maps osint_finding to evidence" do
      artifact = %{
        type: :osint_finding,
        data: %{finding: "test"},
        source_url: "https://example.com",
        confidence: 0.95,
        timestamp: DateTime.utc_now()
      }

      ir_result = ArtifactSerializer.to_ir_result(artifact, "run-123", "agent-1")
      assert ir_result.result_type == :evidence
    end

    test "maps metadata to metadata" do
      artifact = %{
        type: :metadata,
        data: %{meta: "test"},
        source_url: "https://example.com",
        confidence: 1.0,
        timestamp: DateTime.utc_now()
      }

      ir_result = ArtifactSerializer.to_ir_result(artifact, "run-123", "agent-1")
      assert ir_result.result_type == :metadata
    end
  end

  describe "to_ir_results/3" do
    test "converts multiple artifacts to IRResults" do
      artifacts = [
        %{
          type: :html_content,
          data: %{body: "test1"},
          source_url: "https://example.com/1",
          confidence: 0.9,
          timestamp: DateTime.utc_now()
        },
        %{
          type: :osint_finding,
          data: %{finding: "test2"},
          source_url: "https://example.com/2",
          confidence: 0.95,
          timestamp: DateTime.utc_now()
        }
      ]

      ir_results = ArtifactSerializer.to_ir_results(artifacts, "run-123", "agent-1")

      assert length(ir_results) == 2
      assert Enum.all?(ir_results, &is_map/1)
      assert Enum.all?(ir_results, fn result -> result.run_id == "run-123" end)
      assert Enum.all?(ir_results, fn result -> result.agent_id == "agent-1" end)
    end

    test "handles empty artifact list" do
      ir_results = ArtifactSerializer.to_ir_results([], "run-123", "agent-1")
      assert ir_results == []
    end
  end

  describe "validate_artifact/1" do
    test "validates complete artifact" do
      artifact = %{
        type: :html_content,
        data: %{body: "test"},
        source_url: "https://example.com",
        confidence: 0.9,
        timestamp: DateTime.utc_now()
      }

      assert :ok = ArtifactSerializer.validate_artifact(artifact)
    end

    test "rejects non-map artifact" do
      assert {:error, :not_a_map} = ArtifactSerializer.validate_artifact("not a map")
    end

    test "rejects artifact with missing keys" do
      artifact = %{
        type: :html_content,
        data: %{body: "test"}
        # Missing source_url, confidence, timestamp
      }

      assert {:error, :missing_required_keys} = ArtifactSerializer.validate_artifact(artifact)
    end

    test "rejects artifact with invalid confidence" do
      artifact = %{
        type: :html_content,
        data: %{body: "test"},
        source_url: "https://example.com",
        confidence: 1.5,
        timestamp: DateTime.utc_now()
      }

      assert {:error, :invalid_confidence_score} = ArtifactSerializer.validate_artifact(artifact)
    end

    test "rejects artifact with negative confidence" do
      artifact = %{
        type: :html_content,
        data: %{body: "test"},
        source_url: "https://example.com",
        confidence: -0.1,
        timestamp: DateTime.utc_now()
      }

      assert {:error, :invalid_confidence_score} = ArtifactSerializer.validate_artifact(artifact)
    end

    test "rejects artifact with invalid data format" do
      artifact = %{
        type: :html_content,
        data: "not a map",
        source_url: "https://example.com",
        confidence: 0.9,
        timestamp: DateTime.utc_now()
      }

      assert {:error, :invalid_data_format} = ArtifactSerializer.validate_artifact(artifact)
    end
  end
end
