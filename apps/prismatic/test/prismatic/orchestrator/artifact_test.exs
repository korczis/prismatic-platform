defmodule Prismatic.Orchestrator.ArtifactTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.Artifact

  describe "Artifact.new/5" do
    test "creates artifact with deterministic ID" do
      data = %{analysis: "test", confidence: 0.85}
      metadata = %{processor: "IR.Engine"}

      artifact1 = Artifact.new("job-123", 1, :ir_result, data, metadata)
      artifact2 = Artifact.new("job-123", 1, :ir_result, data, metadata)

      # Same inputs should generate same artifact ID
      assert artifact1.id == artifact2.id
      assert String.starts_with?(artifact1.id, "artifact-")
    end

    test "creates artifact with required fields" do
      data = %{test: "data"}
      metadata = %{source: "test"}

      artifact = Artifact.new("job-123", 1, :ir_result, data, metadata)

      assert artifact.id
      assert artifact.job_id == "job-123"
      assert artifact.seq == 1
      assert artifact.type == :ir_result
      # JSON roundtrip converts atom keys to strings
      assert artifact.data["test"] == "data"
      assert artifact.created_at != nil
    end

    test "enriches metadata with artifact info" do
      data = %{result: "test"}
      metadata = %{custom: "value"}

      artifact = Artifact.new("job-123", 1, :ir_result, data, metadata)

      assert artifact.metadata[:artifact_type] == :ir_result
      assert artifact.metadata[:sequence] == 1
      assert artifact.metadata[:created_at]
      assert artifact.metadata[:custom] == "value"
    end

    test "ensures data is JSON-safe" do
      # Test with JSON-encodable data
      safe_data = %{string: "test", number: 42, list: [1, 2, 3]}
      artifact = Artifact.new("job-123", 1, :ir_result, safe_data, %{})

      # JSON roundtrip converts atom keys to string keys
      assert artifact.data["string"] == "test"
      assert artifact.data["number"] == 42
      assert artifact.data["list"] == [1, 2, 3]
    end

    test "converts non-JSON-safe data to safe representation" do
      # DateTime IS JSON-encodable via Jason protocol (to ISO8601 string)
      datetime_data = DateTime.utc_now()
      artifact = Artifact.new("job-123", 1, :ir_result, datetime_data, %{})

      # DateTime gets converted to ISO8601 string (JSON-safe)
      assert is_binary(artifact.data)
      assert String.match?(artifact.data, ~r/^\d{4}-\d{2}-\d{2}T/)

      # Test with truly non-JSON-encodable data (like PID)
      pid_data = self()
      artifact2 = Artifact.new("job-123", 2, :error_context, pid_data, %{})

      # PIDs get wrapped in the fallback structure
      assert is_map(artifact2.data)
      assert artifact2.data[:data_type] == "non_json_encodable"
    end

    test "raises on invalid artifact type" do
      assert_raise ArgumentError, fn ->
        Artifact.new("job-123", 1, :invalid_type, %{}, %{})
      end
    end
  end

  describe "Artifact.from_ir_result/4" do
    test "creates IR result artifact with specialized metadata" do
      ir_result = %{analysis: "threat detected", confidence: 0.87}
      execution_meta = %{execution_time_ms: 1234}

      artifact = Artifact.from_ir_result("job-123", 1, ir_result, execution_meta)

      assert artifact.type == :ir_result
      # JSON roundtrip converts atom keys to strings
      assert artifact.data["analysis"] == "threat detected"
      assert artifact.data["confidence"] == 0.87
      assert artifact.metadata[:artifact_source] == "IR.Engine"
      assert artifact.metadata[:data_type] == "ir_analysis_result"
      assert artifact.metadata[:schema_version] == "1.0"
      assert artifact.metadata[:execution_time_ms] == 1234
    end
  end

  describe "Artifact.from_pvm_result/4" do
    test "creates PVM result artifact with specialized metadata" do
      pvm_result = %{workflow_status: :completed, steps_executed: 5}
      execution_meta = %{total_duration_ms: 5678}

      artifact = Artifact.from_pvm_result("job-123", 1, pvm_result, execution_meta)

      assert artifact.type == :pvm_result
      # JSON roundtrip converts atom keys to strings, :completed atom to string
      assert artifact.data["workflow_status"] == "completed"
      assert artifact.data["steps_executed"] == 5
      assert artifact.metadata[:artifact_source] == "PVM"
      assert artifact.metadata[:data_type] == "workflow_execution_result"
      assert artifact.metadata[:schema_version] == "1.0"
      assert artifact.metadata[:total_duration_ms] == 5678
    end
  end

  describe "Artifact.summary/1" do
    test "returns artifact summary" do
      data = %{large: "data", with: "many", nested: %{keys: "values"}}
      artifact = Artifact.new("job-123", 1, :ir_result, data, %{})

      summary = Artifact.summary(artifact)

      assert summary.id == artifact.id
      assert summary.job_id == "job-123"
      assert summary.seq == 1
      assert summary.type == :ir_result
      assert summary.data_size_bytes > 0
      assert summary.created_at == artifact.created_at
      assert is_list(summary.metadata_keys)
    end
  end

  describe "Artifact.validate/1" do
    test "validates correct artifact" do
      artifact = Artifact.new("job-123", 1, :ir_result, %{test: "data"}, %{})

      assert Artifact.validate(artifact) == :ok
    end

    test "validates all supported artifact types" do
      for type <- Artifact.artifact_types() do
        artifact = Artifact.new("job-123", 1, type, %{data: "test"}, %{})
        assert Artifact.validate(artifact) == :ok
      end
    end

    test "rejects artifact with invalid type" do
      artifact = Artifact.new("job-123", 1, :ir_result, %{}, %{})
      invalid = %{artifact | type: :invalid_type}

      assert {:error, {:invalid_artifact_type, :invalid_type}} = Artifact.validate(invalid)
    end

    test "validates JSON safety" do
      # Valid JSON-safe data
      artifact = Artifact.new("job-123", 1, :ir_result, %{safe: "data"}, %{})
      assert Artifact.validate(artifact) == :ok
    end
  end

  describe "Artifact.artifact_types/0" do
    test "returns list of all supported types" do
      types = Artifact.artifact_types()

      assert :ir_result in types
      assert :pvm_result in types
      assert :session_metadata in types
      assert :job_metadata in types
      assert :error_context in types
      assert :telemetry_data in types
      assert :audit_trail in types
      assert :validation_result in types

      assert is_list(types)
      assert length(types) > 0
    end
  end

  describe "artifact data integrity" do
    test "preserves complex nested data structures" do
      complex_data = %{
        level1: %{
          level2: %{
            level3: [1, 2, 3],
            strings: ["a", "b", "c"],
            mixed: [%{key: "value"}, "string", 123]
          }
        },
        array: [1, 2, 3, 4, 5],
        boolean: true,
        null_value: nil
      }

      artifact = Artifact.new("job-123", 1, :ir_result, complex_data, %{})

      # JSON roundtrip converts atom keys to strings
      assert artifact.data["level1"]["level2"]["level3"] == [1, 2, 3]
      assert artifact.data["array"] == [1, 2, 3, 4, 5]
      assert artifact.data["boolean"] == true
      assert artifact.data["null_value"] == nil
    end

    test "handles empty data structures" do
      empty_data = %{}
      artifact = Artifact.new("job-123", 1, :ir_result, empty_data, %{})

      assert artifact.data == %{}
    end

    test "handles large data payloads" do
      # Create large dataset
      large_data = %{
        items:
          Enum.map(1..1000, fn i ->
            %{id: i, value: "item-#{i}", nested: %{data: "value-#{i}"}}
          end)
      }

      artifact = Artifact.new("job-123", 1, :ir_result, large_data, %{})

      # JSON roundtrip converts atom keys to strings
      assert length(artifact.data["items"]) == 1000

      assert Enum.all?(artifact.data["items"], fn item ->
               is_map(item) and Map.has_key?(item, "id")
             end)
    end
  end
end
