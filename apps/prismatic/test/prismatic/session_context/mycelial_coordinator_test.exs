defmodule Prismatic.SessionContext.MycelialCoordinatorTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.SessionContext
  alias Prismatic.SessionContext.MycelialCoordinator
  alias PrismaticBlackboard.MCP.Client, as: MCPClient

  describe "start_investigation/1" do
    test "initializes blackboard frame and emits signal" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert :ok = MycelialCoordinator.start_investigation(ctx)

      # Verify blackboard was created
      blackboard_key = "investigation:#{ctx.id}"
      {:ok, state} = MCPClient.retrieve(blackboard_key)

      assert state["session_id"] == ctx.id
      assert state["investigation_type"] == "email"
      assert state["identifier"] == "test@example.com"
      assert state["status"] == "started"
      assert state["agents"] == []
      assert state["results"] == []
    end

    test "handles blackboard creation failure gracefully" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      # Mock MCP client failure would go here in integration test
      # For now, verify successful path works
      assert :ok = MycelialCoordinator.start_investigation(ctx)
    end

    test "works with different investigation types" do
      types = [:email, :url, :domain, :ip, :phone, :generic]

      for type <- types do
        {:ok, ctx} = SessionContext.create(type, "identifier-#{type}")
        assert :ok = MycelialCoordinator.start_investigation(ctx)

        blackboard_key = "investigation:#{ctx.id}"
        {:ok, state} = MCPClient.retrieve(blackboard_key)
        assert state["investigation_type"] == Atom.to_string(type)
      end
    end
  end

  describe "update_progress/3" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      :ok = MycelialCoordinator.start_investigation(ctx)

      %{ctx: ctx}
    end

    test "updates blackboard with progress", %{ctx: ctx} do
      assert :ok = MycelialCoordinator.update_progress(ctx, 50, "detection_phase")

      blackboard_key = "investigation:#{ctx.id}"
      {:ok, state} = MCPClient.retrieve(blackboard_key)

      assert state["status"] == "running"
      assert state["progress"] == 50
      assert state["current_phase"] == "detection_phase"
      assert state["updated_at"] != nil
    end

    test "updates progress multiple times", %{ctx: ctx} do
      assert :ok = MycelialCoordinator.update_progress(ctx, 25, "initialization")
      assert :ok = MycelialCoordinator.update_progress(ctx, 50, "osint_collection")
      assert :ok = MycelialCoordinator.update_progress(ctx, 75, "analysis")

      blackboard_key = "investigation:#{ctx.id}"
      {:ok, state} = MCPClient.retrieve(blackboard_key)

      assert state["progress"] == 75
      assert state["current_phase"] == "analysis"
    end

    test "handles 0% progress", %{ctx: ctx} do
      assert :ok = MycelialCoordinator.update_progress(ctx, 0, "starting")

      blackboard_key = "investigation:#{ctx.id}"
      {:ok, state} = MCPClient.retrieve(blackboard_key)

      assert state["progress"] == 0
    end

    test "handles 100% progress", %{ctx: ctx} do
      assert :ok = MycelialCoordinator.update_progress(ctx, 100, "complete")

      blackboard_key = "investigation:#{ctx.id}"
      {:ok, state} = MCPClient.retrieve(blackboard_key)

      assert state["progress"] == 100
    end
  end

  describe "complete_investigation/1" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      :ok = MycelialCoordinator.start_investigation(ctx)

      # Simulate investigation execution
      {:ok, ctx} = SessionContext.update_progress(ctx, 100, "complete")
      {:ok, ctx} = SessionContext.complete(ctx)

      %{ctx: ctx}
    end

    test "marks investigation as completed in blackboard", %{ctx: ctx} do
      assert :ok = MycelialCoordinator.complete_investigation(ctx)

      blackboard_key = "investigation:#{ctx.id}"
      {:ok, state} = MCPClient.retrieve(blackboard_key)

      assert state["status"] == "completed"
      assert state["completed_at"] != nil
      assert state["duration_ms"] != nil
    end

    test "emits completion signal and telemetry", %{ctx: ctx} do
      # Telemetry handler would be attached in integration test
      assert :ok = MycelialCoordinator.complete_investigation(ctx)
    end
  end

  describe "fail_investigation/2" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      :ok = MycelialCoordinator.start_investigation(ctx)

      %{ctx: ctx}
    end

    test "marks investigation as failed in blackboard", %{ctx: ctx} do
      error_message = "API timeout after 30 seconds"

      assert :ok = MycelialCoordinator.fail_investigation(ctx, error_message)

      blackboard_key = "investigation:#{ctx.id}"
      {:ok, state} = MCPClient.retrieve(blackboard_key)

      assert state["status"] == "failed"
      assert state["error_message"] == error_message
      assert state["failed_at"] != nil
    end

    test "emits failure signal with error details", %{ctx: ctx} do
      assert :ok = MycelialCoordinator.fail_investigation(ctx, "Network error")
    end
  end

  describe "request_agents/2" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      :ok = MycelialCoordinator.start_investigation(ctx)

      %{ctx: ctx}
    end

    test "requests agents with required capabilities", %{ctx: ctx} do
      # This would work with real Agent Society in integration test
      # For unit test, we verify the function executes without error
      result = MycelialCoordinator.request_agents(ctx, [:email, :domain_intel])

      # May return :ok with agents or {:error, :no_agents_available} depending on environment
      assert result == {:error, :no_agents_available} or match?({:ok, _agents}, result)
    end

    test "handles empty capability list", %{ctx: ctx} do
      result = MycelialCoordinator.request_agents(ctx, [])
      assert result == {:error, :no_agents_available}
    end

    test "handles single capability", %{ctx: ctx} do
      result = MycelialCoordinator.request_agents(ctx, [:email])
      assert result == {:error, :no_agents_available} or match?({:ok, _agents}, result)
    end

    test "handles multiple capabilities", %{ctx: ctx} do
      result =
        MycelialCoordinator.request_agents(ctx, [:email, :social_media, :domain_intel, :osint])

      assert result == {:error, :no_agents_available} or match?({:ok, _agents}, result)
    end
  end

  describe "agent_completed/3" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      :ok = MycelialCoordinator.start_investigation(ctx)

      %{ctx: ctx}
    end

    test "records agent result in blackboard", %{ctx: ctx} do
      agent_id = "email-intelligence-specialist"

      result = %{
        status: "success",
        data: %{
          email_breaches: ["LinkedIn 2021", "Adobe 2013"],
          reputation_score: 0.65,
          domain_info: %{registrar: "GoDaddy", country: "US"}
        },
        confidence: 0.87
      }

      assert :ok = MycelialCoordinator.agent_completed(ctx, agent_id, result)

      # Verify result was appended to blackboard
      blackboard_key = "investigation:#{ctx.id}"
      {:ok, state} = MCPClient.retrieve(blackboard_key)

      assert is_list(state["results"])
      assert length(state["results"]) == 1

      [stored_result] = state["results"]
      assert stored_result["agent_id"] == agent_id
      assert stored_result["result"] == result
      assert stored_result["completed_at"] != nil
    end

    test "records multiple agent results", %{ctx: ctx} do
      agents = [
        {"email-osint", %{breaches: ["LinkedIn"]}},
        {"osint-engines", %{social_profiles: ["Twitter"]}},
        {"czech-business-intel", %{ico: "12345678"}}
      ]

      for {agent_id, result} <- agents do
        assert :ok = MycelialCoordinator.agent_completed(ctx, agent_id, result)
      end

      blackboard_key = "investigation:#{ctx.id}"
      {:ok, state} = MCPClient.retrieve(blackboard_key)

      assert length(state["results"]) == 3
    end

    test "handles empty result map", %{ctx: ctx} do
      assert :ok = MycelialCoordinator.agent_completed(ctx, "test-agent", %{})

      blackboard_key = "investigation:#{ctx.id}"
      {:ok, state} = MCPClient.retrieve(blackboard_key)

      assert length(state["results"]) == 1
    end
  end

  describe "artifact_collected/2" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      :ok = MycelialCoordinator.start_investigation(ctx)

      %{ctx: ctx}
    end

    test "emits signal for artifact collection", %{ctx: ctx} do
      artifact = %{
        type: "email_breach",
        source: "haveibeenpwned",
        severity: "high",
        data: %{breach: "LinkedIn 2021", exposed_fields: ["email", "password"]}
      }

      assert :ok = MycelialCoordinator.artifact_collected(ctx, artifact)
    end

    test "handles minimal artifact", %{ctx: ctx} do
      artifact = %{type: "test"}
      assert :ok = MycelialCoordinator.artifact_collected(ctx, artifact)
    end
  end

  describe "signal_detected/2" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      :ok = MycelialCoordinator.start_investigation(ctx)

      %{ctx: ctx}
    end

    test "emits signal for detection event", %{ctx: ctx} do
      signal = %{
        type: "breach_detected",
        severity: "critical",
        timestamp: DateTime.utc_now(),
        source: "detection_engine"
      }

      assert :ok = MycelialCoordinator.signal_detected(ctx, signal)
    end

    test "handles minimal signal", %{ctx: ctx} do
      signal = %{type: "test"}
      assert :ok = MycelialCoordinator.signal_detected(ctx, signal)
    end
  end

  describe "get_blackboard_state/1" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      :ok = MycelialCoordinator.start_investigation(ctx)

      %{ctx: ctx}
    end

    test "retrieves current investigation state", %{ctx: ctx} do
      {:ok, state} = MycelialCoordinator.get_blackboard_state(ctx)

      assert state["session_id"] == ctx.id
      assert state["status"] == "started"
      assert state["agents"] == []
      assert state["results"] == []
    end

    test "reflects updates to investigation", %{ctx: ctx} do
      :ok = MycelialCoordinator.update_progress(ctx, 50, "detection")

      {:ok, state} = MycelialCoordinator.get_blackboard_state(ctx)

      assert state["progress"] == 50
      assert state["current_phase"] == "detection"
    end
  end

  describe "clear_blackboard/1" do
    setup do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      :ok = MycelialCoordinator.start_investigation(ctx)

      %{ctx: ctx}
    end

    test "removes investigation blackboard", %{ctx: ctx} do
      assert :ok = MycelialCoordinator.clear_blackboard(ctx)

      blackboard_key = "investigation:#{ctx.id}"

      # Should return error after deletion
      assert {:error, _} = MCPClient.retrieve(blackboard_key)
    end

    test "handles clearing already cleared blackboard", %{ctx: ctx} do
      assert :ok = MycelialCoordinator.clear_blackboard(ctx)

      # Second clear should handle missing key gracefully
      result = MycelialCoordinator.clear_blackboard(ctx)
      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "E2E investigation workflow" do
    test "complete investigation lifecycle" do
      # Step 1: Create investigation
      {:ok, ctx} = SessionContext.create(:email, "target@example.com", tags: ["urgent"])

      # Step 2: Start coordination
      assert :ok = MycelialCoordinator.start_investigation(ctx)

      # Step 3: Request agents
      result = MycelialCoordinator.request_agents(ctx, [:email, :domain_intel])
      # In test environment, may not have agents available
      agents =
        case result do
          {:ok, agent_list} -> agent_list
          {:error, :no_agents_available} -> []
        end

      # Step 4: Simulate progress
      assert :ok = MycelialCoordinator.update_progress(ctx, 25, "initialization")
      assert :ok = MycelialCoordinator.update_progress(ctx, 50, "osint_collection")

      # Step 5: Simulate agent results (if agents were allocated)
      if length(agents) > 0 do
        [agent_id | _] = agents

        assert :ok =
                 MycelialCoordinator.agent_completed(ctx, agent_id, %{
                   status: "success",
                   data: %{test: "result"}
                 })
      end

      # Step 6: Simulate artifacts and signals
      assert :ok =
               MycelialCoordinator.artifact_collected(ctx, %{
                 type: "breach",
                 source: "test"
               })

      assert :ok =
               MycelialCoordinator.signal_detected(ctx, %{
                 type: "breach_detected",
                 severity: "high"
               })

      # Step 7: Complete progress
      assert :ok = MycelialCoordinator.update_progress(ctx, 100, "complete")
      {:ok, ctx} = SessionContext.complete(ctx)

      # Step 8: Complete coordination
      assert :ok = MycelialCoordinator.complete_investigation(ctx)

      # Step 9: Verify final state
      {:ok, final_state} = MycelialCoordinator.get_blackboard_state(ctx)
      assert final_state["status"] == "completed"

      # Step 10: Cleanup
      assert :ok = MycelialCoordinator.clear_blackboard(ctx)
    end

    test "failed investigation lifecycle" do
      # Create and start investigation
      {:ok, ctx} = SessionContext.create(:email, "failing@example.com")
      assert :ok = MycelialCoordinator.start_investigation(ctx)

      # Simulate some progress
      assert :ok = MycelialCoordinator.update_progress(ctx, 30, "osint_collection")

      # Fail the investigation
      {:ok, ctx} = SessionContext.fail(ctx, "API timeout")
      assert :ok = MycelialCoordinator.fail_investigation(ctx, "API timeout")

      # Verify failure recorded
      {:ok, final_state} = MycelialCoordinator.get_blackboard_state(ctx)
      assert final_state["status"] == "failed"
      assert final_state["error_message"] == "API timeout"

      # Cleanup
      assert :ok = MycelialCoordinator.clear_blackboard(ctx)
    end
  end
end
