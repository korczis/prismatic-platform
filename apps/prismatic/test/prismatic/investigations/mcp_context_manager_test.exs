defmodule Prismatic.Investigations.MCPContextManagerTest do
  use ExUnit.Case, async: true
  # doctest  Prismatic.Investigations.MCPContextManager
  # (broken: %{...} placeholder in @doc)

  alias Prismatic.Investigations.MCPContextManager

  setup do
    # Generate unique run_id for each test to avoid ETS table conflicts
    run_id = Ecto.UUID.generate()

    # Subscribe to PubSub topics for testing
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_run:#{run_id}")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_runs")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:epistemic:init")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:epistemic:osint_collection")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:epistemic:complete")

    on_exit(fn ->
      # Cleanup ETS table after test
      MCPContextManager.cleanup_context(run_id)
    end)

    {:ok, run_id: run_id}
  end

  describe "create_context/2" do
    test "creates MCP context with required fields", %{run_id: run_id} do
      options = %{
        identifier: "test@example.com",
        identifier_type: :email,
        agents: [:email_intelligence_specialist, :osint_engines_specialist],
        priority: :high
      }

      {:ok, context} = MCPContextManager.create_context(run_id, options)

      assert is_map(context)
      assert context.blackboard_key == "epistemic_run:#{run_id}"
      assert context.society_id == "osint-society"
      assert is_map(context.run_metadata)
      assert context.run_metadata.run_id == run_id
      assert context.run_metadata.identifier == "test@example.com"
      assert context.run_metadata.identifier_type == :email
      assert context.run_metadata.priority == :high
      assert is_list(context.agents)
      assert length(context.agents) == 2
    end

    test "creates ETS fallback storage", %{run_id: run_id} do
      options = %{
        identifier: "test@example.com",
        identifier_type: :email,
        agents: [:osint_engines_specialist],
        priority: :normal
      }

      {:ok, context} = MCPContextManager.create_context(run_id, options)

      assert context.fallback_storage == :ets

      # Verify ETS table was created
      table_name = String.to_existing_atom("epistemic_run_context_#{run_id}")
      assert :ets.whereis(table_name) != :undefined
    end

    test "sets default priority if not provided", %{run_id: run_id} do
      options = %{
        identifier: "test.com",
        identifier_type: :domain,
        agents: [:osint_engines_specialist]
      }

      {:ok, context} = MCPContextManager.create_context(run_id, options)

      assert context.run_metadata.priority == :normal
    end

    test "handles empty agent list", %{run_id: run_id} do
      options = %{
        identifier: "192.168.1.1",
        identifier_type: :ip,
        agents: [],
        priority: :low
      }

      {:ok, context} = MCPContextManager.create_context(run_id, options)

      assert context.agents == []
    end
  end

  describe "broadcast_phase/4" do
    test "broadcasts phase transition to MCP topic", %{run_id: run_id} do
      # Create context first
      options = %{
        identifier: "test@example.com",
        identifier_type: :email,
        agents: [:email_intelligence_specialist],
        priority: :normal
      }

      {:ok, context} = MCPContextManager.create_context(run_id, options)

      # Broadcast phase change
      :ok = MCPContextManager.broadcast_phase(run_id, :init, :osint_collection, context)

      # Verify MCP topic message
      assert_receive {:phase_transition, message}, 500
      assert message.run_id == run_id
      assert message.from_phase == :init
      assert message.to_phase == :osint_collection
      assert message.blackboard_key == "epistemic_run:#{run_id}"
      assert is_list(message.agents)
    end

    test "broadcasts to run-specific PubSub topic", %{run_id: run_id} do
      options = %{
        identifier: "test.com",
        identifier_type: :domain,
        agents: [:osint_engines_specialist],
        priority: :normal
      }

      {:ok, context} = MCPContextManager.create_context(run_id, options)

      :ok = MCPContextManager.broadcast_phase(run_id, :osint_collection, :ir_analysis, context)

      # Verify run-specific topic message
      assert_receive {:phase_change, message}, 500
      assert message.run_id == run_id
      assert message.from_phase == :osint_collection
      assert message.to_phase == :ir_analysis
    end

    test "broadcasts to global epistemic_runs topic", %{run_id: run_id} do
      options = %{
        identifier: "person@example.com",
        identifier_type: :person,
        agents: [:identity_intelligence_commander],
        priority: :urgent
      }

      {:ok, context} = MCPContextManager.create_context(run_id, options)

      :ok = MCPContextManager.broadcast_phase(run_id, :ir_analysis, :complete, context)

      # Verify global topic message
      assert_receive {:phase_change, ^run_id, :ir_analysis, :complete}, 500
    end

    test "works without explicit context parameter", %{run_id: run_id} do
      # Create context first
      options = %{
        identifier: "12345678",
        identifier_type: :ico,
        agents: [:czech_business_intelligence_specialist],
        priority: :high
      }

      {:ok, _context} = MCPContextManager.create_context(run_id, options)

      # Broadcast without passing context (should fetch from ETS)
      :ok = MCPContextManager.broadcast_phase(run_id, :init, :osint_collection)

      assert_receive {:phase_transition, _message}, 500
    end

    test "handles missing context gracefully", %{run_id: run_id} do
      # Don't create context, broadcast should still work
      :ok = MCPContextManager.broadcast_phase(run_id, :init, :osint_collection)

      # Should receive message even with empty context
      assert_receive {:phase_transition, message}, 500
      assert message.run_id == run_id
    end
  end

  describe "cleanup_context/1" do
    test "removes ETS fallback table", %{run_id: run_id} do
      options = %{
        identifier: "cleanup@test.com",
        identifier_type: :email,
        agents: [:osint_engines_specialist],
        priority: :normal
      }

      {:ok, _context} = MCPContextManager.create_context(run_id, options)

      # Verify table exists
      table_name = String.to_existing_atom("epistemic_run_context_#{run_id}")
      assert :ets.whereis(table_name) != :undefined

      # Cleanup
      :ok = MCPContextManager.cleanup_context(run_id)

      # Verify table deleted
      assert :ets.whereis(table_name) == :undefined
    end

    test "broadcasts cleanup notification", %{run_id: run_id} do
      options = %{
        identifier: "cleanup@test.com",
        identifier_type: :email,
        agents: [:email_intelligence_specialist],
        priority: :normal
      }

      {:ok, _context} = MCPContextManager.create_context(run_id, options)

      :ok = MCPContextManager.cleanup_context(run_id)

      # Verify cleanup broadcast
      assert_receive {:context_cleanup, message}, 500
      assert message.run_id == run_id
      assert %DateTime{} = message.timestamp
    end

    test "handles cleanup of non-existent context", %{run_id: run_id} do
      # Cleanup context that was never created
      assert :ok = MCPContextManager.cleanup_context(run_id)
    end

    test "handles double cleanup gracefully", %{run_id: run_id} do
      options = %{
        identifier: "double@cleanup.com",
        identifier_type: :email,
        agents: [:osint_engines_specialist],
        priority: :normal
      }

      {:ok, _context} = MCPContextManager.create_context(run_id, options)

      # First cleanup
      assert :ok = MCPContextManager.cleanup_context(run_id)

      # Second cleanup should succeed
      assert :ok = MCPContextManager.cleanup_context(run_id)
    end
  end

  describe "mcp_topic_for_phase/1" do
    test "returns correct topic for init phase" do
      assert MCPContextManager.mcp_topic_for_phase(:init) == "mcp:epistemic:init"
    end

    test "returns correct topic for osint_collection phase" do
      assert MCPContextManager.mcp_topic_for_phase(:osint_collection) ==
               "mcp:epistemic:osint_collection"
    end

    test "returns correct topic for ir_analysis phase" do
      assert MCPContextManager.mcp_topic_for_phase(:ir_analysis) == "mcp:epistemic:ir_analysis"
    end

    test "returns correct topic for quality_validation phase" do
      assert MCPContextManager.mcp_topic_for_phase(:quality_validation) ==
               "mcp:epistemic:quality_validation"
    end

    test "returns correct topic for report_synthesis phase" do
      assert MCPContextManager.mcp_topic_for_phase(:report_synthesis) ==
               "mcp:epistemic:report_synthesis"
    end

    test "returns correct topic for complete phase" do
      assert MCPContextManager.mcp_topic_for_phase(:complete) == "mcp:epistemic:complete"
    end
  end

  describe "concurrent context management" do
    test "handles multiple concurrent contexts", %{run_id: _run_id} do
      # Create multiple contexts concurrently
      run_ids = for _ <- 1..5, do: Ecto.UUID.generate()

      tasks =
        for run_id <- run_ids do
          Task.async(fn ->
            options = %{
              identifier: "concurrent_#{run_id}@test.com",
              identifier_type: :email,
              agents: [:email_intelligence_specialist],
              priority: :normal
            }

            MCPContextManager.create_context(run_id, options)
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All should succeed
      Enum.each(results, fn result ->
        assert {:ok, _context} = result
      end)

      # Cleanup all
      for run_id <- run_ids do
        MCPContextManager.cleanup_context(run_id)
      end
    end
  end
end
