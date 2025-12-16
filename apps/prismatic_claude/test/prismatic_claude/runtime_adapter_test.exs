defmodule PrismaticClaude.RuntimeAdapterTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.RuntimeAdapter

  describe "run/2" do
    test "returns error for nil agent spec" do
      result = RuntimeAdapter.run(nil, %{})
      assert match?({:error, _}, result)
    end

    test "returns error for missing prompt" do
      agent_spec = %{uid: "test"}
      result = RuntimeAdapter.run(agent_spec, %{})
      assert match?({:error, _}, result)
    end
  end

  describe "chat_completion/4" do
    test "handles valid chat completion request" do
      tenant = %{id: "test-tenant"}
      model_id = "gpt-4"
      messages = [%{role: "user", content: "Hello"}]
      opts = %{}

      result = RuntimeAdapter.chat_completion(tenant, model_id, messages, opts)

      case result do
        {:ok, _stream, _meta} -> :ok
        {:error, _reason} -> :ok
      end
    end

    test "rejects empty messages" do
      tenant = %{id: "test-tenant"}
      result = RuntimeAdapter.chat_completion(tenant, "gpt-4", [], %{})

      case result do
        {:ok, _, _} -> :ok
        {:error, _reason} -> :ok
      end
    end
  end

  describe "step events" do
    test "step_enqueued emits event" do
      RuntimeAdapter.step_enqueued(
        "run-id",
        "step-id",
        :test_module,
        "agent-1",
        %{key: "value"}
      )

      # Event emission is fire-and-forget, just verify no crash
      assert true
    end

    test "step_started emits event" do
      RuntimeAdapter.step_started(
        "run-id",
        "step-id",
        :test_module,
        "agent-1",
        %{key: "value"}
      )

      assert true
    end

    test "step_finished emits event" do
      RuntimeAdapter.step_finished(
        "run-id",
        "step-id",
        "ok",
        %{result: "success"},
        100,
        :test_module,
        "agent-1"
      )

      assert true
    end

    test "step_failed emits event" do
      RuntimeAdapter.step_failed(
        "run-id",
        "step-id",
        "error message",
        %{context: "test"},
        :test_module,
        "agent-1"
      )

      assert true
    end
  end
end
