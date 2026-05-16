defmodule PrismaticClaude.API.RequestOrchestratorMycelialTest do
  @moduledoc """
  E2E test for RequestOrchestrator mycelial event integration.

  Verifies that RequestOrchestrator emits correct mycelial events during:
  - Chat completion requests
  - Embeddings requests
  - Error handling
  """

  use ExUnit.Case, async: true

  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter
  alias PrismaticClaude.API.RequestOrchestrator

  @moduletag :mycelial_integration
  @moduletag :e2e

  setup do
    # Subscribe to mycelial step events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "prismatic:step:enqueued")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "prismatic:step:started")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "prismatic:step:finished")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "prismatic:step:failed")

    # Clear any pending messages
    flush_messages()

    :ok
  end

  describe "chat_completion/4 mycelial events" do
    test "emits step_enqueued event when request enters" do
      tenant = %{id: "test-tenant"}
      model_id = "gpt-4"
      messages = [%{role: "user", content: "Hello"}]

      # Attempt to call chat_completion (will fail due to missing adapter, but should emit event)
      catch_error(RequestOrchestrator.chat_completion(tenant, model_id, messages, []))

      # Verify step_enqueued event was emitted (payload is the message)
      assert_receive payload, 1000

      assert payload["v"] == 1
      assert payload["run_id"]
      assert payload["step_id"]
      assert payload["agent_module"] == "api_request_orchestrator"
      assert String.starts_with?(payload["agent_id"], "api-request-")
      assert payload["route"] == "/v1/chat/completions"
      assert payload["model"] == "gpt-4"
      assert payload["message_count"] == 1
    end
  end

  describe "embeddings/3 mycelial events" do
    test "emits step_enqueued event when request enters" do
      tenant = %{id: "test-tenant"}
      model_id = "text-embedding-ada-002"
      inputs = ["Hello world", "Test input"]

      # Attempt to call embeddings (will fail due to missing adapter, but should emit event)
      catch_error(RequestOrchestrator.embeddings(tenant, model_id, inputs, []))

      # Verify step_enqueued event was emitted
      assert_receive {:runtime_event, event}, 1000

      assert event.event_type == :step_enqueued
      assert event.agent_module == :api_request_orchestrator
      assert String.starts_with?(event.agent_id, "api-request-")
      assert event.context.route == "/v1/embeddings"
      assert event.context.model == "text-embedding-ada-002"
      assert event.context.input_count == 2
    end
  end

  describe "delegate_chat_completion/4 mycelial events" do
    test "emits step_started event when delegation begins" do
      tenant = %{id: "test-tenant"}
      model_id = "gpt-4"
      messages = [%{role: "user", content: "Hello"}]
      request_id = PrismaticClaude.UuidV4.uuid4()

      # Clear enqueued event
      flush_messages()

      # Call internal delegation function (will fail but should emit step_started)
      catch_error(
        RequestOrchestrator.delegate_chat_completion(
          tenant,
          model_id,
          messages,
          request_id: request_id
        )
      )

      # Verify step_started event was emitted
      assert_receive {:runtime_event, event}, 1000

      assert event.event_type == :step_started
      assert event.agent_module == :api_request_orchestrator
      assert event.agent_id == "api-request-#{request_id}"
      assert event.run_id == request_id
      assert event.step_id == request_id
    end
  end

  describe "delegate_embeddings/4 mycelial events" do
    test "emits step_started event when delegation begins" do
      tenant = %{id: "test-tenant"}
      model_id = "text-embedding-ada-002"
      inputs = ["Test input"]
      request_id = PrismaticClaude.UuidV4.uuid4()

      # Clear enqueued event
      flush_messages()

      # Call internal delegation function (will fail but should emit step_started)
      catch_error(
        RequestOrchestrator.delegate_embeddings(
          tenant,
          model_id,
          inputs,
          request_id: request_id
        )
      )

      # Verify step_started event was emitted
      assert_receive {:runtime_event, event}, 1000

      assert event.event_type == :step_started
      assert event.agent_module == :api_request_orchestrator
      assert event.agent_id == "api-request-#{request_id}"
      assert event.run_id == request_id
      assert event.step_id == request_id
    end
  end

  describe "finish_request/5 mycelial events" do
    test "emits step_finished event on successful completion" do
      request_id = PrismaticClaude.UuidV4.uuid4()
      route = "/v1/chat/completions"

      result = %{
        choices: [%{message: %{content: "Response"}}]
      }

      meta = %{
        usage: %{prompt_tokens: 10, completion_tokens: 5},
        mcp_switches: []
      }

      start_time = System.monotonic_time(:millisecond)

      # Clear any previous events
      flush_messages()

      # Call finish_request
      RequestOrchestrator.finish_request(request_id, route, result, meta, start_time)

      # Verify step_finished event was emitted
      assert_receive {:runtime_event, event}, 1000

      assert event.event_type == :step_finished
      assert event.agent_module == :api_request_orchestrator
      assert event.agent_id == "api-request-#{request_id}"
      assert event.run_id == request_id
      assert event.step_id == request_id
      assert event.status == "ok"
      assert event.result.route == route
      assert event.result.usage == meta.usage
      assert event.latency_ms > 0
    end
  end

  describe "handle_delegation_error/4 mycelial events" do
    test "emits step_failed event on delegation failure" do
      request_id = PrismaticClaude.UuidV4.uuid4()
      route = "/v1/chat/completions"
      reason = {:error, :adapter_not_found}
      start_time = System.monotonic_time(:millisecond)

      # Clear any previous events
      flush_messages()

      # Call handle_delegation_error
      RequestOrchestrator.handle_delegation_error(request_id, route, reason, start_time)

      # Verify step_failed event was emitted
      assert_receive {:runtime_event, event}, 1000

      assert event.event_type == :step_failed
      assert event.agent_module == :api_request_orchestrator
      assert event.agent_id == "api-request-#{request_id}"
      assert event.run_id == request_id
      assert event.step_id == request_id
      assert String.contains?(event.error, "adapter_not_found")
      assert event.context.route == route
      assert event.context.duration_ms >= 0
    end
  end

  describe "event flow integration" do
    test "complete request lifecycle emits all expected events" do
      tenant = %{id: "test-tenant"}
      model_id = "gpt-4"
      messages = [%{role: "user", content: "Hello"}]

      # Attempt full request (will fail but should emit multiple events)
      catch_error(RequestOrchestrator.chat_completion(tenant, model_id, messages, []))

      # Collect all events within timeout
      events = collect_events([], 2000)

      # Verify we got at least step_enqueued
      assert Enum.any?(events, fn e -> e.event_type == :step_enqueued end)

      # Verify all events have correct agent_module
      assert Enum.all?(events, fn e ->
               e.agent_module == :api_request_orchestrator
             end)

      # Verify all events have request-based agent_id
      assert Enum.all?(events, fn e ->
               String.starts_with?(e.agent_id, "api-request-")
             end)
    end
  end

  describe "agent identification pattern" do
    test "uses constant agent_module :api_request_orchestrator" do
      tenant = %{id: "test-tenant"}
      model_id = "gpt-4"
      messages = [%{role: "user", content: "Hello"}]

      # Make multiple requests
      for _ <- 1..3 do
        catch_error(RequestOrchestrator.chat_completion(tenant, model_id, messages, []))
      end

      # Collect events
      events = collect_events([], 3000)

      # Verify all use the same constant agent_module
      assert Enum.all?(events, fn e ->
               e.agent_module == :api_request_orchestrator
             end)

      # But have unique agent_ids (request-based)
      agent_ids = Enum.map(events, & &1.agent_id) |> Enum.uniq()
      assert length(agent_ids) == 3
    end

    test "uses request_id for both run_id and step_id" do
      request_id = PrismaticClaude.UuidV4.uuid4()
      route = "/v1/chat/completions"
      start_time = System.monotonic_time(:millisecond)

      flush_messages()

      # Emit a step_finished event
      RequestOrchestrator.finish_request(
        request_id,
        route,
        %{},
        %{usage: %{}, mcp_switches: []},
        start_time
      )

      assert_receive {:runtime_event, event}, 1000

      # Verify run_id and step_id are both the request_id
      assert event.run_id == request_id
      assert event.step_id == request_id
    end
  end

  # Helper functions

  defp flush_messages do
    receive do
      _ -> flush_messages()
    after
      0 -> :ok
    end
  end

  defp collect_events(acc, timeout) do
    receive do
      {:runtime_event, event} ->
        collect_events([event | acc], timeout)
    after
      timeout -> Enum.reverse(acc)
    end
  end
end
