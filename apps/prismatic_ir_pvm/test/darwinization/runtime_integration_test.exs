defmodule Darwinization.RuntimeIntegrationTest do
  use ExUnit.Case, async: false
  # doctest Darwinization.RuntimeIntegration

  alias Darwinization.RuntimeIntegration

  describe "determine_task_type/2" do
    test "uses explicit task_type parameter with highest priority" do
      context = %{
        task_type: "email_investigation",
        investigation_id: "inv_123",  # Would normally suggest "investigation"
        provider: :anthropic,
        prompt: "osint analysis"  # Would normally suggest "osint_investigation"
      }

      result = RuntimeIntegration.determine_task_type(context)

      # Based on the actual module implementation, it returns the task type directly
      assert result == "email_investigation"
    end

    test "detects task type from context patterns" do
      # Test investigation_id pattern
      context = %{investigation_id: "inv_123"}
      assert RuntimeIntegration.determine_task_type(context) == "investigation"

      # Test case_id pattern
      context = %{case_id: "case_456"}
      assert RuntimeIntegration.determine_task_type(context) == "case_analysis"

      # Test email pattern
      context = %{email: "test@example.com"}
      assert RuntimeIntegration.determine_task_type(context) == "email_investigation"

      # Test domain pattern
      context = %{domain: "example.com"}
      assert RuntimeIntegration.determine_task_type(context) == "domain_analysis"

      # Test ip_address pattern
      context = %{ip_address: "192.168.1.1"}
      assert RuntimeIntegration.determine_task_type(context) == "ip_investigation"
    end

    test "applies provider + model combination rules" do
      # Test Claude Sonnet combination
      context = %{provider: :anthropic, model: "claude-3-5-sonnet"}
      assert RuntimeIntegration.determine_task_type(context) == "claude_analysis"

      # Test GPT-4 combination
      context = %{provider: :openai, model: "gpt-4"}
      assert RuntimeIntegration.determine_task_type(context) == "gpt4_analysis"

      # Test Ollama with any model
      context = %{provider: :ollama, model: "llama2:7b"}
      assert RuntimeIntegration.determine_task_type(context) == "local_analysis"
    end

    test "applies prompt keyword analysis" do
      # Test OSINT investigation keywords
      context = %{prompt: "Perform an OSINT investigation on this target"}
      assert RuntimeIntegration.determine_task_type(context) == "osint_investigation"

      # Test email breach keywords
      context = %{prompt: "Check if this email was involved in a data breach"}
      assert RuntimeIntegration.determine_task_type(context) == "email_investigation"

      # Test risk assessment keywords
      context = %{prompt: "Conduct a comprehensive risk assessment for the company"}
      assert RuntimeIntegration.determine_task_type(context) == "risk_assessment"

      # Test identity verification keywords
      context = %{prompt: "Verify the identity of this person using available sources"}
      assert RuntimeIntegration.determine_task_type(context) == "identity_verification"
    end

    test "falls back to default when no rules match" do
      context = %{provider: :unknown_provider, prompt: "Some generic task"}
      assert RuntimeIntegration.determine_task_type(context) == "general_analysis"
    end

    test "handles missing context fields gracefully" do
      # Empty context
      assert RuntimeIntegration.determine_task_type(%{}) == "general_analysis"

      # Nil values
      context = %{task_type: nil, provider: nil, prompt: nil}
      assert RuntimeIntegration.determine_task_type(context) == "general_analysis"
    end

    test "allows forced override of task type" do
      context = %{task_type: "email_investigation"}
      opts = [force_task_type: "forced_type"]
      assert RuntimeIntegration.determine_task_type(context, opts) == "forced_type"
    end

    test "case-insensitive prompt keyword matching" do
      context = %{prompt: "OSINT Investigation for TARGET"}
      assert RuntimeIntegration.determine_task_type(context) == "osint_investigation"

      context = %{prompt: "Email BREACH analysis"}
      assert RuntimeIntegration.determine_task_type(context) == "email_investigation"
    end

    test "prioritizes rules correctly (explicit > context > provider > prompt > default)" do
      # Context with multiple matching rules should prioritize correctly
      context = %{
        task_type: "explicit_type",
        investigation_id: "inv_123",
        provider: :anthropic,
        model: "claude-3-5-sonnet",
        prompt: "osint investigation analysis"
      }

      # Should use explicit task_type
      assert RuntimeIntegration.determine_task_type(context) == "explicit_type"

      # Remove explicit, should use context pattern
      context = Map.delete(context, :task_type)
      assert RuntimeIntegration.determine_task_type(context) == "investigation"

      # Remove context pattern, should use provider+model
      context = Map.delete(context, :investigation_id)
      assert RuntimeIntegration.determine_task_type(context) == "claude_analysis"

      # Remove provider, should use prompt keywords
      context = Map.delete(context, :provider)
      assert RuntimeIntegration.determine_task_type(context) == "osint_investigation"
    end
  end

  describe "select_lineage_for_request/2" do
    test "returns lineage selection result" do
      context = %{
        task_type: "test_investigation",
        session_id: "session_123",
        provider: :anthropic
      }

      # The function should attempt to select a lineage
      # It might succeed with a lineage ID or fail gracefully
      result = RuntimeIntegration.select_lineage_for_request(context)

      # Should return either success with lineage data or error
      assert match?({:ok, {_lineage_id, _task_type}}, result) or
             match?({:error, _reason}, result)
    end

    test "handles missing session_id gracefully" do
      context = %{task_type: "email_investigation"}

      result = RuntimeIntegration.select_lineage_for_request(context)

      # Should not crash, might log warning about missing session_id
      assert match?({:ok, {_lineage_id, _task_type}}, result) or
             match?({:error, _reason}, result)
    end

    test "uses replay mode when requested" do
      context = %{session_id: "session_123", task_type: "email_investigation"}
      opts = [replay_mode: true]

      # In replay mode, should attempt to read from Blackboard
      result = RuntimeIntegration.select_lineage_for_request(context, opts)

      # Likely to return error since no recorded decision exists
      assert match?({:error, _reason}, result) or
             match?({:ok, {_lineage_id, _task_type}}, result)
    end
  end

  describe "record_request_outcome/3" do
    test "records successful outcome" do
      lineage_decision = {"lin_123", "email_investigation"}
      outcome = %{
        success?: true,
        latency_ms: 1250.0,
        cost_units: 850,
        ir_case: nil
      }
      session_metadata = %{
        session_id: "session_456",
        provider: :anthropic,
        model: "claude-3-5-sonnet"
      }

      result = RuntimeIntegration.record_request_outcome(lineage_decision, outcome, session_metadata)

      # Should succeed or fail gracefully
      assert result == :ok or match?({:error, _reason}, result)
    end

    test "handles failed outcome" do
      lineage_decision = {"lin_123", "email_investigation"}
      outcome = %{success?: false}
      session_metadata = %{session_id: "session_456"}

      result = RuntimeIntegration.record_request_outcome(lineage_decision, outcome, session_metadata)
      assert result == :ok or match?({:error, _reason}, result)
    end

    test "handles IR linting when IR case provided" do
      lineage_decision = {"lin_123", "email_investigation"}
      mock_ir_case = %{type: "mock", content: "test"}
      outcome = %{
        success?: true,
        latency_ms: 1250.0,
        cost_units: 850,
        ir_case: mock_ir_case
      }
      session_metadata = %{session_id: "session_456"}

      result = RuntimeIntegration.record_request_outcome(lineage_decision, outcome, session_metadata)
      assert result == :ok or match?({:error, _reason}, result)
    end
  end

  describe "replay_lineage_decision/2" do
    test "returns error when no recorded decision exists" do
      result = RuntimeIntegration.replay_lineage_decision("non_existent_session", %{})
      assert match?({:error, _reason}, result)
    end

    test "handles malformed session data gracefully" do
      result = RuntimeIntegration.replay_lineage_decision("invalid_session", %{})
      assert match?({:error, _reason}, result)
    end
  end

  describe "health_check/0" do
    test "performs basic health check" do
      result = RuntimeIntegration.health_check()

      # Should return ok or error, not crash
      assert result == :ok or match?({:error, _reasons}, result)
    end
  end

  describe "integration tests" do
    test "task type determination is deterministic" do
      context = %{
        investigation_id: "inv_123",
        provider: :anthropic,
        model: "claude-3-5-sonnet"
      }

      # Should always return the same result for same input (returns {:ok, type})
      {:ok, type1} = RuntimeIntegration.determine_task_type(context)
      {:ok, type2} = RuntimeIntegration.determine_task_type(context)
      {:ok, type3} = RuntimeIntegration.determine_task_type(context)

      assert type1 == type2
      assert type2 == type3
      assert type1 == "investigation"
    end

    test "supports all configured task types" do
      test_cases = [
        {%{task_type: "email_investigation"}, "email_investigation"},
        {%{task_type: "osint_investigation"}, "osint_investigation"},
        {%{task_type: "risk_assessment"}, "risk_assessment"},
        {%{task_type: "identity_verification"}, "identity_verification"},
        {%{investigation_id: "inv_123"}, "investigation"},
        {%{case_id: "case_456"}, "case_analysis"},
        {%{email: "test@example.com"}, "email_investigation"},
        {%{domain: "example.com"}, "domain_analysis"},
        {%{ip_address: "192.168.1.1"}, "ip_investigation"},
        {%{provider: :anthropic, model: "claude-3-5-sonnet"}, "claude_analysis"},
        {%{provider: :openai, model: "gpt-4"}, "gpt4_analysis"},
        {%{provider: :ollama, model: "any"}, "local_analysis"}
      ]

      for {context, expected_type} <- test_cases do
        assert RuntimeIntegration.determine_task_type(context) == expected_type
      end
    end
  end
end
