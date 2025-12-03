defmodule PrismaticAgents.CapabilityTest do
  @moduledoc """
  Tests for the Capability struct and matching logic.
  """

  use ExUnit.Case, async: true

  alias PrismaticAgents.Capability

  describe "new/1" do
    test "creates capability with required fields" do
      attrs = %{
        domain: :osint,
        action: :extract_email
      }

      assert {:ok, capability} = Capability.new(attrs)
      assert capability.domain == :osint
      assert capability.action == :extract_email
      assert capability.confidence == 1.0
      assert capability.complexity == :medium
    end

    test "creates capability with all fields" do
      attrs = %{
        domain: :analysis,
        action: :score,
        input_types: [:text, :json],
        output_types: [:score, :metadata],
        confidence: 0.95,
        complexity: :complex,
        avg_duration_ms: 2500,
        success_rate: 0.92,
        tags: ["ml", "scoring"],
        metadata: %{version: "1.0"}
      }

      assert {:ok, capability} = Capability.new(attrs)
      assert capability.domain == :analysis
      assert capability.action == :score
      assert capability.input_types == [:text, :json]
      assert capability.output_types == [:score, :metadata]
      assert capability.confidence == 0.95
      assert capability.complexity == :complex
      assert capability.avg_duration_ms == 2500
      assert capability.success_rate == 0.92
    end

    test "returns error for missing required fields" do
      assert {:error, :missing_required_fields} = Capability.new(%{domain: :osint})
      assert {:error, :missing_required_fields} = Capability.new(%{action: :extract})
      assert {:error, :missing_required_fields} = Capability.new(%{})
    end

    test "clamps confidence to valid range" do
      assert {:ok, cap1} = Capability.new(%{domain: :test, action: :test, confidence: 1.5})
      assert cap1.confidence == 1.0

      assert {:ok, cap2} = Capability.new(%{domain: :test, action: :test, confidence: -0.5})
      assert cap2.confidence == 0.0
    end
  end

  describe "new!/1" do
    test "returns capability on success" do
      cap = Capability.new!(%{domain: :osint, action: :extract})
      assert %Capability{domain: :osint} = cap
    end

    test "raises on error" do
      assert_raise ArgumentError, fn ->
        Capability.new!(%{domain: nil})
      end
    end
  end

  describe "matches?/2" do
    setup do
      capability = Capability.new!(%{
        domain: :osint,
        action: :extract_email,
        input_types: [:text, :html, :url],
        output_types: [:entities, :metadata],
        confidence: 0.95
      })

      {:ok, capability: capability}
    end

    test "matches exact domain and action", %{capability: cap} do
      requirement = %{domain: :osint, action: :extract_email}
      assert Capability.matches?(cap, requirement)
    end

    test "matches with input type", %{capability: cap} do
      requirement = %{domain: :osint, action: :extract_email, input_type: :text}
      assert Capability.matches?(cap, requirement)
    end

    test "fails when input type not supported", %{capability: cap} do
      requirement = %{domain: :osint, action: :extract_email, input_type: :pdf}
      refute Capability.matches?(cap, requirement)
    end

    test "fails when domain doesn't match", %{capability: cap} do
      requirement = %{domain: :analysis, action: :extract_email}
      refute Capability.matches?(cap, requirement)
    end

    test "fails when action doesn't match", %{capability: cap} do
      requirement = %{domain: :osint, action: :validate}
      refute Capability.matches?(cap, requirement)
    end

    test "respects min_confidence requirement", %{capability: cap} do
      passing = %{domain: :osint, action: :extract_email, min_confidence: 0.9}
      assert Capability.matches?(cap, passing)

      failing = %{domain: :osint, action: :extract_email, min_confidence: 0.99}
      refute Capability.matches?(cap, failing)
    end

    test "matches with :any input type" do
      cap = Capability.new!(%{domain: :osint, action: :search, input_types: [:any]})
      requirement = %{domain: :osint, action: :search, input_type: :anything}
      assert Capability.matches?(cap, requirement)
    end

    test "matches when requirement input_type is :any" do
      cap = Capability.new!(%{domain: :osint, action: :search, input_types: [:text]})
      requirement = %{domain: :osint, action: :search, input_type: :any}
      assert Capability.matches?(cap, requirement)
    end
  end

  describe "match_score/2" do
    test "returns high score for exact match" do
      cap = Capability.new!(%{
        domain: :osint,
        action: :extract_email,
        input_types: [:text],
        output_types: [:entities],
        confidence: 1.0,
        success_rate: 1.0
      })

      requirement = %{
        domain: :osint,
        action: :extract_email,
        input_type: :text,
        output_type: :entities
      }

      score = Capability.match_score(cap, requirement)
      assert score >= 0.9
    end

    test "returns lower score for partial match" do
      cap = Capability.new!(%{
        domain: :osint,
        action: :extract_email,
        input_types: [:text],
        confidence: 0.7,
        success_rate: 0.8
      })

      requirement = %{
        domain: :osint,
        action: :extract_email,
        input_type: :html  # Not in input_types
      }

      score = Capability.match_score(cap, requirement)
      assert score < 0.7
    end

    test "returns 0 for domain mismatch" do
      cap = Capability.new!(%{domain: :osint, action: :extract_email})
      requirement = %{domain: :analysis, action: :extract_email}

      score = Capability.match_score(cap, requirement)
      assert score < 0.5
    end
  end

  describe "update_metrics/3" do
    test "updates avg_duration on first execution" do
      cap = Capability.new!(%{domain: :test, action: :test})

      updated = Capability.update_metrics(cap, true, 1000)

      assert updated.avg_duration_ms == 1000
      assert updated.success_rate == 1.0
      assert updated.metadata.execution_count == 1
    end

    test "calculates moving average for duration" do
      cap = Capability.new!(%{domain: :test, action: :test, avg_duration_ms: 1000})

      updated = Capability.update_metrics(cap, true, 2000)

      # Moving average: (1000 + 2000) / 2 = 1500
      assert updated.avg_duration_ms == 1500
    end

    test "updates success_rate on failure" do
      cap = %Capability{
        domain: :test,
        action: :test,
        success_rate: 1.0,
        avg_duration_ms: 1000,
        metadata: %{execution_count: 9}
      }

      updated = Capability.update_metrics(cap, false, 500)

      # 9 successes + 1 failure = 0.9 success rate
      assert updated.success_rate == 0.9
    end

    test "tracks last_execution timestamp" do
      cap = Capability.new!(%{domain: :test, action: :test})

      updated = Capability.update_metrics(cap, true, 100)

      assert %DateTime{} = updated.metadata.last_execution
    end
  end

  describe "to_map/1 and from_map/1" do
    test "round-trips capability" do
      original = Capability.new!(%{
        domain: :osint,
        action: :extract_email,
        input_types: [:text, :html],
        output_types: [:entities],
        confidence: 0.95,
        complexity: :medium,
        avg_duration_ms: 1500,
        success_rate: 0.92
      })

      map = Capability.to_map(original)
      assert {:ok, restored} = Capability.from_map(map)

      assert restored.domain == original.domain
      assert restored.action == original.action
      assert restored.input_types == original.input_types
      assert restored.confidence == original.confidence
    end
  end
end
