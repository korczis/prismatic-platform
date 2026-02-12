defmodule PrismaticWeb.Contexts.AgentExecutionTrackerTest do
  @moduledoc """
  Tests for PrismaticWeb.Contexts.AgentExecutionTracker.

  Covers the public `execute/4` function including:
  - Successful execution with valid inputs
  - Input validation for investigation_id
  - Execution ID format verification
  - Custom parameter acceptance
  - PubSub message broadcasting
  - Uniqueness of execution IDs across calls
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.Contexts.AgentExecutionTracker

  @base_case_data %{
    subject: "TestCorp",
    subject_type: :organization,
    investigation_type: "due_diligence",
    priority: :normal,
    findings: []
  }

  @valid_investigation_id "test-inv-#{:erlang.unique_integer([:positive])}"
  @valid_agent_id "test-agent-001"

  # ---------------------------------------------------------------------------
  # Success cases
  # ---------------------------------------------------------------------------

  describe "execute/4 with valid inputs" do
    test "returns {:ok, execution_id} for valid inputs" do
      investigation_id = "inv-valid-#{:erlang.unique_integer([:positive])}"

      assert {:ok, execution_id} =
               AgentExecutionTracker.execute(
                 investigation_id,
                 @valid_agent_id,
                 @base_case_data
               )

      assert is_binary(execution_id)
    end

    test "execution_id has exec_ prefix" do
      investigation_id = "inv-prefix-#{:erlang.unique_integer([:positive])}"

      {:ok, execution_id} =
        AgentExecutionTracker.execute(
          investigation_id,
          @valid_agent_id,
          @base_case_data
        )

      assert String.starts_with?(execution_id, "exec_")
    end

    test "execution_id contains a numeric suffix after exec_ prefix" do
      investigation_id = "inv-numeric-#{:erlang.unique_integer([:positive])}"

      {:ok, execution_id} =
        AgentExecutionTracker.execute(
          investigation_id,
          @valid_agent_id,
          @base_case_data
        )

      suffix = String.replace_prefix(execution_id, "exec_", "")
      assert {_integer, ""} = Integer.parse(suffix)
    end

    test "accepts custom_params keyword list" do
      investigation_id = "inv-custom-#{:erlang.unique_integer([:positive])}"

      custom_params = [
        search_depth: :comprehensive,
        min_confidence: 0.9,
        max_findings: 20
      ]

      assert {:ok, execution_id} =
               AgentExecutionTracker.execute(
                 investigation_id,
                 @valid_agent_id,
                 @base_case_data,
                 custom_params
               )

      assert is_binary(execution_id)
      assert String.starts_with?(execution_id, "exec_")
    end

    test "accepts empty custom_params" do
      investigation_id = "inv-empty-params-#{:erlang.unique_integer([:positive])}"

      assert {:ok, _execution_id} =
               AgentExecutionTracker.execute(
                 investigation_id,
                 @valid_agent_id,
                 @base_case_data,
                 []
               )
    end
  end

  # ---------------------------------------------------------------------------
  # Validation / error cases
  # ---------------------------------------------------------------------------

  describe "execute/4 with invalid investigation_id" do
    test "returns error for nil investigation_id" do
      assert {:error, "Missing investigation ID"} =
               AgentExecutionTracker.execute(
                 nil,
                 @valid_agent_id,
                 @base_case_data
               )
    end

    test "returns error for empty string investigation_id" do
      assert {:error, "Missing investigation ID"} =
               AgentExecutionTracker.execute(
                 "",
                 @valid_agent_id,
                 @base_case_data
               )
    end
  end

  # ---------------------------------------------------------------------------
  # Uniqueness
  # ---------------------------------------------------------------------------

  describe "execute/4 uniqueness" do
    test "different calls return different execution_ids" do
      investigation_id = "inv-unique-#{:erlang.unique_integer([:positive])}"

      {:ok, id_1} =
        AgentExecutionTracker.execute(investigation_id, "agent-alpha", @base_case_data)

      {:ok, id_2} =
        AgentExecutionTracker.execute(investigation_id, "agent-beta", @base_case_data)

      assert id_1 != id_2
    end

    test "same agent_id with separate calls returns different execution_ids" do
      investigation_id = "inv-same-agent-#{:erlang.unique_integer([:positive])}"

      {:ok, id_1} =
        AgentExecutionTracker.execute(investigation_id, @valid_agent_id, @base_case_data)

      {:ok, id_2} =
        AgentExecutionTracker.execute(investigation_id, @valid_agent_id, @base_case_data)

      assert id_1 != id_2
    end
  end

  # ---------------------------------------------------------------------------
  # PubSub broadcasting
  # ---------------------------------------------------------------------------

  describe "execute/4 PubSub broadcasting" do
    test "broadcasts agent_progress messages on the investigation topic" do
      investigation_id = "inv-pubsub-progress-#{:erlang.unique_integer([:positive])}"
      topic = "investigation:#{investigation_id}:agents"

      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

      {:ok, _execution_id} =
        AgentExecutionTracker.execute(
          investigation_id,
          @valid_agent_id,
          @base_case_data
        )

      assert_receive {:agent_progress, @valid_agent_id, _progress, _message}, 10_000
    end

    test "broadcasts agent_log messages on the investigation topic" do
      investigation_id = "inv-pubsub-log-#{:erlang.unique_integer([:positive])}"
      topic = "investigation:#{investigation_id}:agents"

      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

      {:ok, _execution_id} =
        AgentExecutionTracker.execute(
          investigation_id,
          @valid_agent_id,
          @base_case_data
        )

      assert_receive {:agent_log, @valid_agent_id, %{level: _, message: _, phase: _}}, 10_000
    end

    test "broadcasts agent_completed message upon successful execution" do
      investigation_id = "inv-pubsub-complete-#{:erlang.unique_integer([:positive])}"
      topic = "investigation:#{investigation_id}:agents"

      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

      {:ok, _execution_id} =
        AgentExecutionTracker.execute(
          investigation_id,
          @valid_agent_id,
          @base_case_data
        )

      # The full execution takes several seconds due to Process.sleep calls
      assert_receive {:agent_completed, @valid_agent_id, result}, 30_000
      assert is_map(result)
      assert result.status == :completed
      assert is_list(result.findings)
      assert result.findings_count > 0
    end

    test "progress messages include the correct agent_id" do
      investigation_id = "inv-pubsub-agent-id-#{:erlang.unique_integer([:positive])}"
      agent_id = "custom-agent-#{:erlang.unique_integer([:positive])}"
      topic = "investigation:#{investigation_id}:agents"

      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

      {:ok, _execution_id} =
        AgentExecutionTracker.execute(
          investigation_id,
          agent_id,
          @base_case_data
        )

      assert_receive {:agent_progress, ^agent_id, progress, _message}, 10_000
      assert is_integer(progress)
      assert progress >= 0 and progress <= 100
    end

    test "log messages contain structured data with phase and level" do
      investigation_id = "inv-pubsub-struct-#{:erlang.unique_integer([:positive])}"
      topic = "investigation:#{investigation_id}:agents"

      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

      {:ok, _execution_id} =
        AgentExecutionTracker.execute(
          investigation_id,
          @valid_agent_id,
          @base_case_data
        )

      assert_receive {:agent_log, @valid_agent_id, log_entry}, 10_000
      assert Map.has_key?(log_entry, :timestamp)
      assert Map.has_key?(log_entry, :level)
      assert Map.has_key?(log_entry, :message)
      assert Map.has_key?(log_entry, :phase)
      assert log_entry.phase in [:initializing, :collecting, :analyzing, :synthesizing, :completing]
      assert log_entry.level in [:info, :warning, :error, :success]
    end

    test "no messages are broadcast when investigation_id is nil" do
      topic = "investigation::agents"

      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

      {:error, _reason} =
        AgentExecutionTracker.execute(nil, @valid_agent_id, @base_case_data)

      refute_receive {:agent_progress, _, _, _}, 500
      refute_receive {:agent_log, _, _}, 500
    end

    test "no messages are broadcast when investigation_id is empty string" do
      topic = "investigation::agents"

      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

      {:error, _reason} =
        AgentExecutionTracker.execute("", @valid_agent_id, @base_case_data)

      refute_receive {:agent_progress, _, _, _}, 500
      refute_receive {:agent_log, _, _}, 500
    end
  end

  # ---------------------------------------------------------------------------
  # Case data variations
  # ---------------------------------------------------------------------------

  describe "execute/4 with varied case_data" do
    test "handles case_data with findings" do
      investigation_id = "inv-findings-#{:erlang.unique_integer([:positive])}"

      case_data = %{
        subject: "CorpWithFindings",
        subject_type: :organization,
        investigation_type: "due_diligence",
        priority: :high,
        findings: [
          %{title: "Existing Finding", category: :financial, risk_level: :medium, confidence: 0.8}
        ]
      }

      assert {:ok, execution_id} =
               AgentExecutionTracker.execute(
                 investigation_id,
                 @valid_agent_id,
                 case_data
               )

      assert String.starts_with?(execution_id, "exec_")
    end

    test "handles case_data with person subject_type" do
      investigation_id = "inv-person-#{:erlang.unique_integer([:positive])}"

      case_data = %{
        subject: "John Doe",
        subject_type: :person,
        investigation_type: "background_check",
        priority: :normal,
        findings: []
      }

      assert {:ok, _execution_id} =
               AgentExecutionTracker.execute(
                 investigation_id,
                 @valid_agent_id,
                 case_data
               )
    end

    test "handles minimal case_data map" do
      investigation_id = "inv-minimal-#{:erlang.unique_integer([:positive])}"

      assert {:ok, _execution_id} =
               AgentExecutionTracker.execute(
                 investigation_id,
                 @valid_agent_id,
                 %{}
               )
    end

    test "handles case_data with critical priority" do
      investigation_id = "inv-critical-#{:erlang.unique_integer([:positive])}"

      case_data = %{
        subject: "UrgentCorp s.r.o.",
        subject_type: :organization,
        investigation_type: "due_diligence",
        priority: :critical,
        findings: []
      }

      assert {:ok, _execution_id} =
               AgentExecutionTracker.execute(
                 investigation_id,
                 @valid_agent_id,
                 case_data
               )
    end
  end

  # ---------------------------------------------------------------------------
  # Custom parameters edge cases
  # ---------------------------------------------------------------------------

  describe "execute/4 custom_params edge cases" do
    test "accepts search_depth override" do
      investigation_id = "inv-depth-#{:erlang.unique_integer([:positive])}"

      assert {:ok, _execution_id} =
               AgentExecutionTracker.execute(
                 investigation_id,
                 @valid_agent_id,
                 @base_case_data,
                 search_depth: :comprehensive
               )
    end

    test "accepts min_confidence override" do
      investigation_id = "inv-confidence-#{:erlang.unique_integer([:positive])}"

      assert {:ok, _execution_id} =
               AgentExecutionTracker.execute(
                 investigation_id,
                 @valid_agent_id,
                 @base_case_data,
                 min_confidence: 0.95
               )
    end

    test "accepts max_findings override" do
      investigation_id = "inv-max-findings-#{:erlang.unique_integer([:positive])}"

      assert {:ok, _execution_id} =
               AgentExecutionTracker.execute(
                 investigation_id,
                 @valid_agent_id,
                 @base_case_data,
                 max_findings: 100
               )
    end

    test "accepts focus_areas override" do
      investigation_id = "inv-focus-#{:erlang.unique_integer([:positive])}"

      assert {:ok, _execution_id} =
               AgentExecutionTracker.execute(
                 investigation_id,
                 @valid_agent_id,
                 @base_case_data,
                 focus_areas: ["financial_health", "regulatory_risk"]
               )
    end

    test "accepts multiple custom_params simultaneously" do
      investigation_id = "inv-multi-params-#{:erlang.unique_integer([:positive])}"

      custom_params = [
        search_depth: :quick,
        min_confidence: 0.5,
        max_findings: 10,
        focus_areas: ["compliance"],
        timeout_minutes: 15
      ]

      assert {:ok, _execution_id} =
               AgentExecutionTracker.execute(
                 investigation_id,
                 @valid_agent_id,
                 @base_case_data,
                 custom_params
               )
    end
  end
end
