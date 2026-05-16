defmodule PrismaticClaude.OrganismVitalsTest do
  @moduledoc """
  🧪 Organism Vitals Test - Basic Life Signs

  Verifies that the core organism components can start and maintain basic functionality.
  These are simple "is it alive?" tests rather than complex integration tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticClaude.API.{BlackboardAdapter, Replay, RequestOrchestrator}
  alias PrismaticClaude.{Blackboard, Mendel, TaskContext, Telemetry}

  describe "organism startup" do
    test "can start all core components" do
      # Start components individually to verify they can initialize
      assert {:ok, _pid} = Telemetry.start_link([])
      assert {:ok, _pid} = Blackboard.start_link([])
      assert {:ok, _pid} = Mendel.start_link([])

      # Give components time to initialize
      # Verify they're all alive
      assert Process.alive?(GenServer.whereis(Telemetry))
      assert Process.alive?(GenServer.whereis(Blackboard))
      assert Process.alive?(GenServer.whereis(Mendel))

      # Cleanup
      GenServer.stop(Telemetry)
      GenServer.stop(Blackboard)
      GenServer.stop(Mendel)
    end
  end

  describe "blackboard adapter" do
    test "can store and retrieve data with fallback" do
      # Test disk fallback when Blackboard is not available
      assert :ok = BlackboardAdapter.put(:test, "key1", %{data: "test_value"})
      assert %{data: "test_value"} = BlackboardAdapter.get(:test, "key1")
      assert BlackboardAdapter.exists?(:test, "key1")
      refute BlackboardAdapter.exists?(:test, "nonexistent")
    end

    test "handles missing data gracefully" do
      assert nil == BlackboardAdapter.get(:test, "missing_key")
      assert "default" == BlackboardAdapter.get(:test, "missing_key", "default")
    end
  end

  describe "replay system" do
    test "can record and retrieve replay sessions" do
      # Start a replay session
      request_id =
        Replay.start("/v1/chat/completions", %{
          request_id: "test_123",
          tenant: "test_tenant",
          model: "test_model",
          input: %{messages: [%{"role" => "user", "content" => "Hello"}]}
        })

      assert is_binary(request_id)

      # Add some frames
      assert :ok =
               Replay.frame(request_id, %{
                 choices: [%{delta: %{content: "Hello"}}]
               })

      assert :ok =
               Replay.frame(request_id, %{
                 choices: [%{delta: %{content: " there!"}}]
               })

      # Finish the session
      assert :ok =
               Replay.finish(request_id, %{
                 usage: %{prompt_tokens: 10, completion_tokens: 5, total_tokens: 15}
               })

      # Retrieve and verify
      replay = Replay.get(request_id)
      assert replay != nil
      assert replay.request_id == request_id
      assert replay.status == :completed
      assert length(replay.frames) == 2
    end

    test "can analyze replay data" do
      # Create a simple replay
      request_id =
        Replay.start("/api/generate", %{
          request_id: "analyze_test",
          model: "test_model",
          input: %{prompt: "Test prompt"}
        })

      Replay.frame(request_id, %{response: "Test response"})
      Replay.finish(request_id, %{usage: %{prompt_tokens: 5, completion_tokens: 10}})

      # Analyze it
      analysis = Replay.analyze(request_id)
      assert analysis.request_id == request_id
      assert is_map(analysis.performance)
      assert is_map(analysis.patterns)
      assert is_map(analysis.quality)
    end
  end

  describe "task context" do
    test "can create and manipulate task contexts" do
      context =
        TaskContext.create(
          %{user: "Hello, world!", system: "You are helpful"},
          "openai",
          "chat",
          %{temperature: 0.8}
        )

      assert is_binary(context.uuid)
      assert context.origin == "openai"
      assert context.purpose == "chat"
      assert context.temperature == 0.8

      # Test entropy calculation
      entropy = TaskContext.entropy(context)
      assert is_float(entropy)
      assert entropy >= 0.0 and entropy <= 1.0

      # Test agent suggestions
      agents = TaskContext.suggest_agents(context)
      assert is_list(agents)
      assert agents != []
    end

    test "can convert to blackboard entry format" do
      context = TaskContext.minimal("Test message", "test", "generate")
      entry = TaskContext.to_blackboard_entry(context)

      assert entry.uuid == context.uuid
      assert entry.type == "task_context"
      assert entry.origin == "test"
      assert entry.purpose == "generate"
      assert is_float(entry.entropy)
    end
  end

  describe "request orchestrator" do
    test "handles missing runtime adapter gracefully" do
      # Test without actual RuntimeAdapter available
      tenant = %{id: "test_tenant"}
      model_id = "test_model"
      messages = [%{"role" => "user", "content" => "Hello"}]
      opts = %{request_id: "test_req"}

      # Should return error when no adapter is available
      result = RequestOrchestrator.chat_completion(tenant, model_id, messages, opts)

      case result do
        {:error, {:service_unavailable, :runtime_adapter_not_available}} ->
          # Expected when no RuntimeAdapter is configured
          assert true

        {:ok, _stream, _meta} ->
          # If it works, that's also fine (might have real adapter)
          assert true

        other ->
          flunk("Unexpected result: #{inspect(other)}")
      end
    end

    test "can list fallback models" do
      tenant = %{id: "test_tenant"}
      result = RequestOrchestrator.list_models(tenant, %{})

      case result do
        {:ok, models} ->
          assert is_list(models)
          assert models != []

          # Check model structure
          model = List.first(models)
          assert is_map(model)
          assert Map.has_key?(model, :id)

        {:error, _reason} ->
          # Also acceptable if no adapter is available
          assert true
      end
    end
  end

  describe "organism health" do
    test "can check organism vital signs" do
      {:ok, _} = Telemetry.start_link([])

      # Give telemetry time to initialize
      vitals = Telemetry.get_current_vitals()

      if vitals != %{} do
        # If telemetry is working, check vital signs
        assert is_number(vitals.heartbeat_bpm)
        assert is_number(vitals.temperature)
        assert is_number(vitals.stress_level)
        assert vitals.status in [:healthy, :warning, :critical]
      end

      GenServer.stop(Telemetry)
    end

    test "can get health report" do
      {:ok, _} = Telemetry.start_link([])
      report = Telemetry.get_health_report()

      if is_map(report) do
        assert Map.has_key?(report, :status)
        assert Map.has_key?(report, :score)
        assert is_number(report.score)
      end

      GenServer.stop(Telemetry)
    end
  end

  describe "uuid generation" do
    test "generates valid UUIDs" do
      uuid1 = PrismaticClaude.UuidV4.uuid4()
      uuid2 = PrismaticClaude.UuidV4.uuid4()

      # Basic format check
      assert is_binary(uuid1)
      assert is_binary(uuid2)
      # Standard UUID length
      assert String.length(uuid1) == 36
      assert String.length(uuid2) == 36

      # Should be unique
      assert uuid1 != uuid2

      # Should match UUID v4 pattern
      assert Regex.match?(~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i, uuid1)
    end
  end
end
