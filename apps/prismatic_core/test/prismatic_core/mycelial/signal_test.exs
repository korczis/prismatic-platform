defmodule PrismaticCore.Mycelial.SignalTest do
  @moduledoc """
  Tests for PrismaticCore.Mycelial.Signal module.

  Validates signal creation, validation, encoding/decoding, and lifecycle management.
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.Mycelial.Signal

  describe "new/4" do
    test "creates a signal with required fields" do
      signal = Signal.new(:drift_detected, :osint_sources, %{adapter: :ares})

      assert signal.type == :drift_detected
      assert signal.source_domain == :osint_sources
      assert signal.payload == %{adapter: :ares}
      assert String.starts_with?(signal.id, "sig_")
      assert String.starts_with?(signal.correlation_id, "cor_")
      assert %DateTime{} = signal.timestamp
    end

    test "applies default priority from signal type config" do
      drift_signal = Signal.new(:drift_detected, :osint, %{})
      assert drift_signal.priority == :high

      learning_signal = Signal.new(:pattern_learned, :osint, %{})
      assert learning_signal.priority == :normal

      threshold_signal = Signal.new(:threshold_adapted, :bifurcation, %{})
      assert threshold_signal.priority == :low
    end

    test "applies default propagation mode from signal type config" do
      drift_signal = Signal.new(:drift_detected, :osint, %{})
      assert drift_signal.propagation == :broadcast

      health_signal = Signal.new(:health_changed, :osint, %{})
      assert health_signal.propagation == :hub
    end

    test "allows priority override via opts" do
      signal = Signal.new(:drift_detected, :osint, %{}, priority: :low)
      assert signal.priority == :low
    end

    test "sets custom correlation_id" do
      signal = Signal.new(:drift_detected, :osint, %{}, correlation_id: "custom_123")
      assert signal.correlation_id == "custom_123"
    end

    test "sets target_domains" do
      signal = Signal.new(:drift_detected, :osint, %{}, target_domains: [:bifurcation])
      assert signal.target_domains == [:bifurcation]
    end

    test "sets TTL" do
      signal = Signal.new(:drift_detected, :osint, %{}, ttl: 60_000)
      assert signal.ttl == 60_000
    end

    test "sets metadata" do
      signal = Signal.new(:drift_detected, :osint, %{}, metadata: %{context: "test"})
      assert signal.metadata == %{context: "test"}
    end

    test "initializes hop_count to 0" do
      signal = Signal.new(:drift_detected, :osint, %{})
      assert signal.hop_count == 0
    end

    test "sets max_hops with default or override" do
      default_signal = Signal.new(:drift_detected, :osint, %{})
      assert default_signal.max_hops == 5

      custom_signal = Signal.new(:drift_detected, :osint, %{}, max_hops: 3)
      assert custom_signal.max_hops == 3
    end
  end

  describe "validate/1" do
    test "validates a correct signal" do
      signal = Signal.new(:drift_detected, :osint, %{adapter: :ares})
      assert {:ok, ^signal} = Signal.validate(signal)
    end

    test "rejects invalid signal type" do
      signal = %Signal{
        id: "sig_test",
        type: :invalid_type,
        source_domain: :osint,
        payload: %{},
        timestamp: DateTime.utc_now()
      }

      assert {:error, :invalid_signal_type} = Signal.validate(signal)
    end

    test "rejects invalid priority" do
      signal = Signal.new(:drift_detected, :osint, %{})
      invalid = %{signal | priority: :invalid}

      assert {:error, :invalid_priority} = Signal.validate(invalid)
    end

    test "rejects invalid TTL" do
      signal = Signal.new(:drift_detected, :osint, %{})
      invalid = %{signal | ttl: -1}

      assert {:error, :invalid_ttl} = Signal.validate(invalid)
    end

    test "rejects invalid hop count" do
      signal = Signal.new(:drift_detected, :osint, %{})
      invalid = %{signal | hop_count: 10, max_hops: 5}

      assert {:error, :invalid_hop_count} = Signal.validate(invalid)
    end

    test "rejects non-map payload" do
      signal = Signal.new(:drift_detected, :osint, %{})
      invalid = %{signal | payload: "not a map"}

      assert {:error, :invalid_payload} = Signal.validate(invalid)
    end
  end

  describe "expired?/1" do
    test "returns false for fresh signal" do
      signal = Signal.new(:drift_detected, :osint, %{}, ttl: 300_000)
      refute Signal.expired?(signal)
    end

    test "returns true for expired signal" do
      signal = Signal.new(:drift_detected, :osint, %{}, ttl: 1)
      Process.sleep(5)
      assert Signal.expired?(signal)
    end
  end

  describe "can_propagate?/1" do
    test "returns true when hop_count < max_hops" do
      signal = Signal.new(:drift_detected, :osint, %{})
      assert Signal.can_propagate?(signal)
    end

    test "returns false when hop_count >= max_hops" do
      signal = Signal.new(:drift_detected, :osint, %{}, max_hops: 2)
      forwarded = signal |> Signal.forward() |> Signal.forward()
      refute Signal.can_propagate?(forwarded)
    end
  end

  describe "forward/1" do
    test "increments hop_count" do
      signal = Signal.new(:drift_detected, :osint, %{})
      assert signal.hop_count == 0

      forwarded = Signal.forward(signal)
      assert forwarded.hop_count == 1

      twice_forwarded = Signal.forward(forwarded)
      assert twice_forwarded.hop_count == 2
    end
  end

  describe "encode/1 and decode/1" do
    test "round-trips signal correctly" do
      original = Signal.new(:drift_detected, :osint_sources, %{
        adapter: :ares,
        drift_type: :html_change
      })

      assert {:ok, encoded} = Signal.encode(original)
      assert is_binary(encoded)

      assert {:ok, decoded} = Signal.decode(encoded)
      assert decoded.id == original.id
      assert decoded.type == original.type
      assert decoded.source_domain == original.source_domain
      assert decoded.payload == original.payload
      assert decoded.priority == original.priority
      assert decoded.hop_count == original.hop_count
    end

    test "preserves all fields through encoding" do
      original = Signal.new(:pattern_learned, :bifurcation, %{
        pattern_type: :hopf,
        confidence: 0.85
      },
        correlation_id: "test_cor_123",
        target_domains: [:osint],
        ttl: 120_000,
        max_hops: 3,
        metadata: %{source: "test"}
      )

      {:ok, encoded} = Signal.encode(original)
      {:ok, decoded} = Signal.decode(encoded)

      assert decoded.correlation_id == original.correlation_id
      assert decoded.target_domains == original.target_domains
      assert decoded.ttl == original.ttl
      assert decoded.max_hops == original.max_hops
      assert decoded.metadata == original.metadata
    end
  end

  describe "default_config/1" do
    test "returns config for known signal types" do
      config = Signal.default_config(:drift_detected)
      assert config.priority == :high
      assert config.propagation == :broadcast
    end

    test "returns defaults for unknown signal types" do
      config = Signal.default_config(:unknown_type)
      assert config.priority == :normal
      assert config.propagation == :broadcast
    end
  end

  describe "valid_types/0" do
    test "returns all valid signal types" do
      types = Signal.valid_types()

      assert :drift_detected in types
      assert :pattern_learned in types
      assert :knowledge_update in types
      assert :consensus_reached in types
      assert :health_changed in types
    end
  end

  describe "hash/1" do
    test "generates consistent hash for same signal" do
      signal = Signal.new(:drift_detected, :osint, %{key: "value"})

      hash1 = Signal.hash(signal)
      hash2 = Signal.hash(signal)

      assert hash1 == hash2
      assert is_binary(hash1)
      assert String.length(hash1) == 32
    end

    test "generates different hash for different signals" do
      signal1 = Signal.new(:drift_detected, :osint, %{key: "value1"})
      signal2 = Signal.new(:drift_detected, :osint, %{key: "value2"})

      assert Signal.hash(signal1) != Signal.hash(signal2)
    end
  end
end
