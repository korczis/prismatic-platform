defmodule Prismatic.LLM.RuntimeMetadataTest do
  use ExUnit.Case, async: true

  alias Prismatic.LLM.RuntimeMetadata

  doctest RuntimeMetadata

  describe "build/1" do
    test "creates metadata with required fields" do
      assert {:ok, metadata} =
               RuntimeMetadata.build(%{
                 tenant_id: "tenant_acme",
                 session_id: "session_abc123",
                 provider: :ollama
               })

      assert metadata.tenant_id == "tenant_acme"
      assert metadata.session_id == "session_abc123"
      assert metadata.provider == :ollama
      assert %DateTime{} = metadata.timestamp
      assert metadata.tags == %{}
      assert is_nil(metadata.investigation_id)
      assert is_nil(metadata.evidence_ref)
    end

    test "creates metadata with all optional fields" do
      custom_timestamp = DateTime.truncate(DateTime.utc_now(), :second)

      assert {:ok, metadata} =
               RuntimeMetadata.build(%{
                 tenant_id: "tenant_corp",
                 session_id: "session_xyz789",
                 provider: :anthropic,
                 investigation_id: "inv_12345",
                 evidence_ref: "evd_67890",
                 tags: %{priority: "high", domain: "osint"},
                 timestamp: custom_timestamp
               })

      assert metadata.investigation_id == "inv_12345"
      assert metadata.evidence_ref == "evd_67890"
      assert metadata.tags == %{priority: "high", domain: "osint"}
      assert metadata.timestamp == custom_timestamp
    end

    test "validates all supported providers" do
      for provider <- [:ollama, :openai, :anthropic, :lm_studio] do
        assert {:ok, metadata} =
                 RuntimeMetadata.build(%{
                   tenant_id: "tenant",
                   session_id: "session",
                   provider: provider
                 })

        assert metadata.provider == provider
      end
    end

    test "returns error for missing tenant_id" do
      assert {:error, :tenant_id_required} =
               RuntimeMetadata.build(%{
                 session_id: "session_123",
                 provider: :ollama
               })
    end

    test "returns error for empty tenant_id" do
      assert {:error, :tenant_id_required} =
               RuntimeMetadata.build(%{
                 tenant_id: "",
                 session_id: "session_123",
                 provider: :ollama
               })
    end

    test "returns error for missing session_id" do
      assert {:error, :session_id_required} =
               RuntimeMetadata.build(%{
                 tenant_id: "tenant_123",
                 provider: :ollama
               })
    end

    test "returns error for empty session_id" do
      assert {:error, :session_id_required} =
               RuntimeMetadata.build(%{
                 tenant_id: "tenant_123",
                 session_id: "",
                 provider: :ollama
               })
    end

    test "returns error for missing provider" do
      assert {:error, :provider_required} =
               RuntimeMetadata.build(%{
                 tenant_id: "tenant_123",
                 session_id: "session_123"
               })
    end

    test "returns error for invalid provider" do
      assert {:error, :invalid_provider} =
               RuntimeMetadata.build(%{
                 tenant_id: "tenant_123",
                 session_id: "session_123",
                 provider: :invalid_provider
               })
    end

    test "returns error for empty investigation_id" do
      assert {:error, :invalid_investigation_id} =
               RuntimeMetadata.build(%{
                 tenant_id: "tenant_123",
                 session_id: "session_123",
                 provider: :ollama,
                 investigation_id: ""
               })
    end

    test "returns error for empty evidence_ref" do
      assert {:error, :invalid_evidence_ref} =
               RuntimeMetadata.build(%{
                 tenant_id: "tenant_123",
                 session_id: "session_123",
                 provider: :ollama,
                 evidence_ref: ""
               })
    end

    test "returns error for invalid timestamp" do
      assert {:error, :invalid_timestamp} =
               RuntimeMetadata.build(%{
                 tenant_id: "tenant_123",
                 session_id: "session_123",
                 provider: :ollama,
                 timestamp: "not a datetime"
               })
    end

    test "returns error for invalid tags" do
      assert {:error, :invalid_tags} =
               RuntimeMetadata.build(%{
                 tenant_id: "tenant_123",
                 session_id: "session_123",
                 provider: :ollama,
                 tags: "not a map"
               })
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_options} = RuntimeMetadata.build("not a map")
      assert {:error, :invalid_options} = RuntimeMetadata.build(nil)
      assert {:error, :invalid_options} = RuntimeMetadata.build([])
    end
  end

  describe "validate!/1" do
    test "returns {:ok, metadata} for valid struct" do
      metadata = %RuntimeMetadata{
        tenant_id: "tenant_1",
        session_id: "session_1",
        provider: :ollama,
        timestamp: DateTime.utc_now(),
        tags: %{}
      }

      assert {:ok, ^metadata} = RuntimeMetadata.validate!(metadata)
    end

    test "raises ArgumentError for empty tenant_id" do
      metadata = %RuntimeMetadata{
        tenant_id: "",
        session_id: "session_1",
        provider: :ollama,
        timestamp: DateTime.utc_now()
      }

      assert_raise ArgumentError, "Validation failed: tenant_id_required", fn ->
        RuntimeMetadata.validate!(metadata)
      end
    end

    test "raises ArgumentError for invalid provider" do
      metadata = %RuntimeMetadata{
        tenant_id: "tenant_1",
        session_id: "session_1",
        provider: :invalid,
        timestamp: DateTime.utc_now()
      }

      assert_raise ArgumentError, "Validation failed: invalid_provider", fn ->
        RuntimeMetadata.validate!(metadata)
      end
    end

    test "raises ArgumentError for empty investigation_id" do
      metadata = %RuntimeMetadata{
        tenant_id: "tenant_1",
        session_id: "session_1",
        provider: :ollama,
        timestamp: DateTime.utc_now(),
        investigation_id: ""
      }

      assert_raise ArgumentError, "Validation failed: invalid_investigation_id", fn ->
        RuntimeMetadata.validate!(metadata)
      end
    end
  end

  describe "valid_providers/0" do
    test "returns list of valid providers" do
      assert RuntimeMetadata.valid_providers() == [:ollama, :openai, :anthropic, :lm_studio]
    end
  end

  describe "valid_provider?/1" do
    test "returns true for valid providers" do
      assert RuntimeMetadata.valid_provider?(:ollama)
      assert RuntimeMetadata.valid_provider?(:openai)
      assert RuntimeMetadata.valid_provider?(:anthropic)
      assert RuntimeMetadata.valid_provider?(:lm_studio)
    end

    test "returns false for invalid providers" do
      refute RuntimeMetadata.valid_provider?(:invalid)
      refute RuntimeMetadata.valid_provider?(:gemini)
      refute RuntimeMetadata.valid_provider?(nil)
      refute RuntimeMetadata.valid_provider?("ollama")
    end
  end

  describe "to_blackboard_map/1" do
    test "converts metadata to map" do
      timestamp = DateTime.truncate(DateTime.utc_now(), :second)

      metadata = %RuntimeMetadata{
        tenant_id: "tenant_1",
        session_id: "session_1",
        investigation_id: "inv_1",
        evidence_ref: "evd_1",
        provider: :anthropic,
        timestamp: timestamp,
        tags: %{key: "value"}
      }

      map = RuntimeMetadata.to_blackboard_map(metadata)

      assert map.tenant_id == "tenant_1"
      assert map.session_id == "session_1"
      assert map.investigation_id == "inv_1"
      assert map.evidence_ref == "evd_1"
      assert map.provider == :anthropic
      assert map.timestamp == timestamp
      assert map.tags == %{key: "value"}
    end
  end

  describe "update/2" do
    test "updates specified fields while preserving others" do
      {:ok, base} =
        RuntimeMetadata.build(%{
          tenant_id: "tenant_1",
          session_id: "session_1",
          provider: :ollama
        })

      {:ok, updated} =
        RuntimeMetadata.update(base, %{
          investigation_id: "inv_new",
          tags: %{updated: true}
        })

      assert updated.tenant_id == "tenant_1"
      assert updated.session_id == "session_1"
      assert updated.provider == :ollama
      assert updated.investigation_id == "inv_new"
      assert updated.tags == %{updated: true}
    end

    test "validates updated fields" do
      {:ok, base} =
        RuntimeMetadata.build(%{
          tenant_id: "tenant_1",
          session_id: "session_1",
          provider: :ollama
        })

      assert {:error, :invalid_provider} =
               RuntimeMetadata.update(base, %{provider: :invalid})
    end

    test "can update timestamp" do
      {:ok, base} =
        RuntimeMetadata.build(%{
          tenant_id: "tenant_1",
          session_id: "session_1",
          provider: :ollama
        })

      new_timestamp = DateTime.add(base.timestamp, 3600)

      {:ok, updated} = RuntimeMetadata.update(base, %{timestamp: new_timestamp})

      assert updated.timestamp == new_timestamp
    end
  end
end
