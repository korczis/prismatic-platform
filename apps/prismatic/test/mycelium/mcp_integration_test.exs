defmodule Prismatic.Mycelium.MCPIntegrationTest do
  use ExUnit.Case, async: true

  alias Prismatic.Mycelium.MCPStorage
  alias Prismatic.Mycelium.Transport
  alias Prismatic.MCP.Topics.MyceliumTopics

  @moduletag :mcp_integration

  describe "MCPStorage" do
    test "stores and retrieves patterns by domain" do
      pattern = %{
        domain: :osint,
        agent_id: "email-intelligence-specialist",
        pattern_type: :workflow,
        success_metrics: %{accuracy: 0.95, speed: 1200, completeness: 0.88, efficiency: 0.92},
        context: %{investigation_type: :email_breach},
        fingerprint: "pattern_test_#{:rand.uniform(1000)}",
        encoding_version: "1.0.0"
      }

      # Store pattern
      assert {:ok, pattern_id} = MCPStorage.store_pattern(pattern, 0.87)
      assert is_binary(pattern_id)

      # Retrieve patterns
      assert {:ok, patterns} = MCPStorage.retrieve_patterns(:osint, 0.7)
      assert length(patterns) >= 1

      # Find our pattern
      stored_pattern = Enum.find(patterns, fn p -> p.pattern_id == pattern_id end)
      assert stored_pattern != nil
      assert stored_pattern.fitness_score == 0.87
      assert stored_pattern.domain == :osint
    end

    test "filters patterns by fitness threshold" do
      high_fitness_pattern = %{
        domain: :nabla,
        agent_id: "optimizer-specialist",
        pattern_type: :optimization,
        success_metrics: %{accuracy: 0.92, speed: 800, completeness: 0.90, efficiency: 0.88},
        context: %{algorithm: "gradient_descent"},
        fingerprint: "pattern_high_#{:rand.uniform(1000)}",
        encoding_version: "1.0.0"
      }

      low_fitness_pattern = %{
        domain: :nabla,
        agent_id: "basic-agent",
        pattern_type: :configuration,
        success_metrics: %{accuracy: 0.55, speed: 3000, completeness: 0.60, efficiency: 0.50},
        context: %{algorithm: "basic"},
        fingerprint: "pattern_low_#{:rand.uniform(1000)}",
        encoding_version: "1.0.0"
      }

      # Store both patterns
      assert {:ok, high_id} = MCPStorage.store_pattern(high_fitness_pattern, 0.90)
      assert {:ok, low_id} = MCPStorage.store_pattern(low_fitness_pattern, 0.55)

      # Retrieve only high-fitness patterns
      assert {:ok, high_patterns} = MCPStorage.retrieve_patterns(:nabla, 0.8)
      high_ids = Enum.map(high_patterns, & &1.pattern_id)

      assert high_id in high_ids
      assert low_id not in high_ids
    end

    test "updates pattern fitness score" do
      pattern = %{
        domain: :catch,
        agent_id: "threat-detector",
        pattern_type: :strategy,
        success_metrics: %{accuracy: 0.80, speed: 1500, completeness: 0.75, efficiency: 0.70},
        context: %{threat_type: :malware},
        fingerprint: "pattern_update_#{:rand.uniform(1000)}",
        encoding_version: "1.0.0"
      }

      {:ok, pattern_id} = MCPStorage.store_pattern(pattern, 0.75)

      # Update fitness score
      assert :ok = MCPStorage.update_pattern_fitness(pattern_id, 0.92)

      # Verify updated score
      {:ok, patterns} = MCPStorage.retrieve_patterns(:catch, 0.9)
      updated_pattern = Enum.find(patterns, fn p -> p.pattern_id == pattern_id end)

      assert updated_pattern != nil
      assert updated_pattern.fitness_score == 0.92
    end

    test "marks pattern as propagated" do
      pattern = %{
        domain: :societies,
        agent_id: "consensus-coordinator",
        pattern_type: :workflow,
        success_metrics: %{accuracy: 0.88, speed: 1000, completeness: 0.85, efficiency: 0.80},
        context: %{coordination_type: :distributed},
        fingerprint: "pattern_propagate_#{:rand.uniform(1000)}",
        encoding_version: "1.0.0"
      }

      {:ok, pattern_id} = MCPStorage.store_pattern(pattern, 0.85)

      # Mark as propagated
      assert :ok = MCPStorage.mark_pattern_propagated(pattern_id)

      # Note: Since we can't directly retrieve propagation timestamp in current implementation,
      # we just verify the call succeeds
    end

    test "retrieves cross-domain patterns" do
      # Store patterns in different domains
      osint_pattern = %{
        domain: :osint,
        agent_id: "osint-agent",
        pattern_type: :workflow,
        success_metrics: %{accuracy: 0.85, speed: 1200, completeness: 0.80, efficiency: 0.75},
        context: %{},
        fingerprint: "pattern_osint_#{:rand.uniform(1000)}",
        encoding_version: "1.0.0"
      }

      nabla_pattern = %{
        domain: :nabla,
        agent_id: "nabla-agent",
        pattern_type: :optimization,
        success_metrics: %{accuracy: 0.90, speed: 900, completeness: 0.88, efficiency: 0.85},
        context: %{},
        fingerprint: "pattern_nabla_#{:rand.uniform(1000)}",
        encoding_version: "1.0.0"
      }

      {:ok, osint_id} = MCPStorage.store_pattern(osint_pattern, 0.82)
      {:ok, nabla_id} = MCPStorage.store_pattern(nabla_pattern, 0.88)

      # Retrieve across all domains
      {:ok, all_patterns} = MCPStorage.retrieve_patterns(:all, 0.8)
      all_ids = Enum.map(all_patterns, & &1.pattern_id)

      assert osint_id in all_ids
      assert nabla_id in all_ids
    end
  end

  describe "Transport" do
    test "encodes and decodes patterns" do
      pattern = %{
        pattern_id: "pattern_transport_test",
        domain: :osint,
        agent_id: "transport-tester",
        pattern_type: :workflow,
        success_metrics: %{accuracy: 0.95, speed: 1200, completeness: 0.88, efficiency: 0.92},
        context: %{test: "data"},
        fitness_score: 0.87,
        fingerprint: "pattern_abc123",
        encoding_version: "1.0.0"
      }

      # Encode
      assert {:ok, transport_data} = Transport.encode(pattern)
      assert is_map(transport_data)
      assert transport_data.version == "1.0.0"
      assert transport_data.encoding == "json"
      assert is_binary(transport_data.checksum)

      # Decode
      assert {:ok, decoded_pattern} = Transport.decode(transport_data)
      assert is_map(decoded_pattern)
      assert decoded_pattern.pattern_id == "pattern_transport_test"
      assert decoded_pattern.domain == "osint"
      assert decoded_pattern.fitness_score == 0.87
    end

    test "compresses large patterns" do
      # Create large pattern with lots of data
      large_context =
        Map.new(1..100, fn i -> {"key_#{i}", "value_#{i}_" <> String.duplicate("x", 50)} end)

      large_pattern = %{
        pattern_id: "pattern_large",
        domain: :osint,
        agent_id: "large-pattern-agent",
        pattern_type: :workflow,
        success_metrics: %{accuracy: 0.95, speed: 1200, completeness: 0.88, efficiency: 0.92},
        context: large_context,
        fitness_score: 0.87,
        fingerprint: "pattern_large_123",
        encoding_version: "1.0.0"
      }

      # Encode (should trigger compression)
      assert {:ok, transport_data} = Transport.encode(large_pattern)
      assert transport_data.compression == "gzip"
      assert Map.has_key?(transport_data, :payload_compressed)

      # Decode
      assert {:ok, decoded_pattern} = Transport.decode(transport_data)
      assert decoded_pattern.pattern_id == "pattern_large"

      # Verify compression statistics
      {:ok, stats} = Transport.compression_stats(large_pattern)
      assert stats.compression_ratio < 1.0
      assert stats.savings_bytes > 0
    end

    test "validates pattern schema" do
      valid_pattern = %{
        pattern_id: "pattern_valid",
        domain: :osint,
        agent_id: "validator-agent",
        pattern_type: :workflow,
        success_metrics: %{accuracy: 0.95, speed: 1200, completeness: 0.88, efficiency: 0.92},
        context: %{test: "valid"},
        fitness_score: 0.87,
        fingerprint: "pattern_valid_123"
      }

      assert :ok = Transport.validate_schema(valid_pattern)

      # Missing required field
      invalid_pattern = Map.delete(valid_pattern, :domain)

      assert {:error, {:missing_required_fields, missing}} =
               Transport.validate_schema(invalid_pattern)

      assert :domain in missing
    end

    test "detects checksum mismatch" do
      pattern = %{
        pattern_id: "pattern_checksum_test",
        domain: :osint,
        agent_id: "checksum-tester",
        pattern_type: :workflow,
        success_metrics: %{accuracy: 0.95, speed: 1200, completeness: 0.88, efficiency: 0.92},
        context: %{},
        fitness_score: 0.87,
        fingerprint: "pattern_checksum_123",
        encoding_version: "1.0.0"
      }

      {:ok, transport_data} = Transport.encode(pattern)

      # Corrupt checksum
      corrupted_data = %{transport_data | checksum: "sha256:invalid"}

      # Decode should fail
      assert {:error, :checksum_mismatch} = Transport.decode(corrupted_data)
    end
  end

  describe "MyceliumTopics" do
    test "subscribes and publishes to pattern_discovery topic" do
      # Subscribe
      assert :ok = MyceliumTopics.subscribe(:pattern_discovery)

      # Publish
      message_payload = %{
        pattern_id: "pattern_pubsub_test",
        domain: :osint,
        agent_id: "pubsub-tester",
        fitness_score: 0.85,
        timestamp: DateTime.utc_now()
      }

      assert :ok =
               MyceliumTopics.publish(:pattern_discovery, :pattern_discovered, message_payload)

      # Receive message (with timeout)
      assert_receive {:pattern_discovered, received_payload}, 1000
      assert received_payload.pattern_id == "pattern_pubsub_test"
      assert received_payload.fitness_score == 0.85
    end

    test "publishes to pattern_propagation topic" do
      assert :ok = MyceliumTopics.subscribe(:pattern_propagation)

      transport_data = %{
        version: "1.0.0",
        encoding: "json",
        compression: nil,
        checksum: "sha256:test",
        payload: %{}
      }

      message_payload = %{
        pattern_id: "pattern_propagation_test",
        source_domain: :osint,
        agent_id: "propagation-tester",
        fitness_score: 0.88,
        pattern: transport_data,
        timestamp: DateTime.utc_now()
      }

      assert :ok =
               MyceliumTopics.publish(:pattern_propagation, :pattern_propagated, message_payload)

      assert_receive {:pattern_propagated, received_payload}, 1000
      assert received_payload.pattern_id == "pattern_propagation_test"
      assert received_payload.source_domain == :osint
    end

    test "publishes to network_state topic" do
      assert :ok = MyceliumTopics.subscribe(:network_state)

      network_state = %{
        patterns_count: 42,
        avg_fitness: 0.85,
        active_domains: [:osint, :nabla, :catch, :societies],
        timestamp: DateTime.utc_now()
      }

      assert :ok = MyceliumTopics.publish(:network_state, :network_state, network_state)

      assert_receive {:network_state, received_state}, 1000
      assert received_state.patterns_count == 42
      assert received_state.avg_fitness == 0.85
    end

    test "validates payload before publishing" do
      # Missing required field
      invalid_payload = %{
        pattern_id: "test",
        domain: :osint
        # Missing: agent_id, fitness_score, timestamp
      }

      assert {:error, :invalid_payload} =
               MyceliumTopics.publish(:pattern_discovery, :pattern_discovered, invalid_payload)
    end

    test "lists all available topics" do
      topics = MyceliumTopics.list_topics()

      assert :pattern_discovery in topics
      assert :pattern_validation in topics
      assert :pattern_propagation in topics
      assert :pattern_evolution in topics
      assert :network_state in topics
      assert :emergency_stop in topics
    end

    test "provides topic descriptions" do
      description = MyceliumTopics.topic_description(:pattern_discovery)
      assert is_binary(description)
      assert String.contains?(description, "pattern")
    end
  end

  describe "E2E Integration" do
    test "complete pattern lifecycle: discovery → storage → propagation" do
      # Step 1: Discover pattern
      raw_pattern = %{
        domain: :osint,
        agent_id: "e2e-test-agent",
        pattern_type: :workflow,
        success_metrics: %{accuracy: 0.95, speed: 1200, completeness: 0.88, efficiency: 0.92},
        context: %{investigation_type: :e2e_test},
        fingerprint: "pattern_e2e_#{:rand.uniform(1000)}",
        encoding_version: "1.0.0"
      }

      # Step 2: Store in MCP Blackboard
      {:ok, pattern_id} = MCPStorage.store_pattern(raw_pattern, 0.87)

      # Step 3: Encode for transport
      stored_pattern = Map.put(raw_pattern, :pattern_id, pattern_id)
      {:ok, transport_data} = Transport.encode(stored_pattern)

      # Step 4: Publish propagation event
      MyceliumTopics.subscribe(:pattern_propagation)

      propagation_payload = %{
        pattern_id: pattern_id,
        source_domain: :osint,
        agent_id: "e2e-test-agent",
        fitness_score: 0.87,
        pattern: transport_data,
        timestamp: DateTime.utc_now()
      }

      :ok = MyceliumTopics.publish(:pattern_propagation, :pattern_propagated, propagation_payload)

      # Step 5: Verify propagation event received
      assert_receive {:pattern_propagated, received}, 1000
      assert received.pattern_id == pattern_id

      # Step 6: Decode received pattern
      {:ok, decoded_pattern} = Transport.decode(received.pattern)
      assert decoded_pattern.pattern_id == pattern_id
      assert decoded_pattern.domain == "osint"

      # Step 7: Mark as propagated
      :ok = MCPStorage.mark_pattern_propagated(pattern_id)

      # Step 8: Verify pattern retrievable
      {:ok, patterns} = MCPStorage.retrieve_patterns(:osint, 0.8)
      assert Enum.any?(patterns, fn p -> p.pattern_id == pattern_id end)
    end
  end
end
