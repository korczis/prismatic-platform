defmodule Prismatic.Mycelium.PatternEncoderTest do
  use ExUnit.Case, async: true
  alias Prismatic.Mycelium.PatternEncoder

  describe "encode_pattern/1" do
    test "encodes OSINT pattern successfully" do
      raw_data = %{
        domain: :osint,
        agent_id: "email-intelligence-specialist",
        success_metrics: %{
          investigation_accuracy: 0.95,
          processing_time_ms: 1200,
          data_completeness: 0.88,
          source_reliability: 0.92
        },
        context: %{
          investigation_type: :email_breach,
          target_domain: "example.com",
          data_sources: ["haveibeenpwned", "hunter.io"],
          breach_count: 3
        }
      }

      assert {:ok, pattern} = PatternEncoder.encode_pattern(raw_data)

      assert pattern.domain == :osint
      assert pattern.agent_id == "email-intelligence-specialist"
      assert pattern.pattern_type in [:workflow, :configuration, :optimization, :strategy]
      assert pattern.encoding_version == "1.0.0"

      # Verify metrics normalization
      metrics = pattern.success_metrics
      assert metrics.accuracy == 0.95
      assert metrics.speed == 1200
      assert metrics.completeness == 0.88
      assert metrics.efficiency == 0.92

      # Verify context standardization
      context = pattern.context
      assert context.investigation_type == :email_breach
      assert context.target_identifier == "example.com"
      assert context.data_sources == ["haveibeenpwned", "hunter.io"]
      assert context.result_count == 3

      # Verify fingerprint generation
      assert is_binary(pattern.fingerprint)
      assert String.starts_with?(pattern.fingerprint, "pattern_")
    end

    test "handles missing domain" do
      raw_data = %{
        agent_id: "test-agent",
        success_metrics: %{accuracy: 0.8},
        context: %{}
      }

      assert {:error, :missing_domain} = PatternEncoder.encode_pattern(raw_data)
    end

    test "handles invalid agent_id" do
      raw_data = %{
        domain: :osint,
        agent_id: "",
        success_metrics: %{accuracy: 0.8},
        context: %{}
      }

      assert {:error, :invalid_agent_id} = PatternEncoder.encode_pattern(raw_data)
    end

    test "handles missing success metrics" do
      raw_data = %{
        domain: :osint,
        agent_id: "test-agent",
        context: %{}
      }

      assert {:error, :missing_success_metrics} = PatternEncoder.encode_pattern(raw_data)
    end

    test "normalizes different domain patterns" do
      domains_and_contexts = [
        {:nabla, %{computation_type: :optimization, algorithm: "gradient_descent"}},
        {:catch, %{security_domain: :malware, threat_type: :trojan}},
        {:societies, %{coordination_type: :consensus, agent_count: 5}}
      ]

      for {domain, context} <- domains_and_contexts do
        raw_data = %{
          domain: domain,
          agent_id: "#{domain}-specialist",
          success_metrics: %{accuracy: 0.85, processing_time_ms: 800},
          context: context
        }

        assert {:ok, pattern} = PatternEncoder.encode_pattern(raw_data)
        assert pattern.domain == domain
        assert is_map(pattern.context)
        assert pattern.success_metrics.accuracy == 0.85
        assert pattern.success_metrics.speed == 800
      end
    end
  end
end
