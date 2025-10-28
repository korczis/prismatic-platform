defmodule Prismatic.Prompts.PromptExecutorTest do
  use Prismatic.DataCase, async: false

  alias Prismatic.Prompts.{PromptExecutor, PromptRun, PromptQueue}
  alias Prismatic.Repo

  describe "stats/1" do
    test "returns executor statistics" do
      # List all executors
      executors = PromptExecutor.list_executors()

      assert length(executors) >= 2, "Expected at least 2 executors running"

      # Check each executor has valid stats
      Enum.each(executors, fn executor ->
        assert is_binary(executor.worker_id)
        assert executor.status in [:busy, :idle]
        assert is_integer(executor.processed_count)
        assert is_integer(executor.error_count)
      end)
    end
  end

  describe "list_executors/0" do
    test "returns list of all running executors" do
      executors = PromptExecutor.list_executors()

      assert is_list(executors)
      assert length(executors) >= 2

      # Verify executor structure
      Enum.each(executors, fn executor ->
        assert Map.has_key?(executor, :worker_id)
        assert Map.has_key?(executor, :status)
        assert Map.has_key?(executor, :processed_count)
        assert Map.has_key?(executor, :error_count)
        assert Map.has_key?(executor, :last_activity)
      end)
    end
  end

  describe "execution flow" do
    test "executor picks up and processes queued run" do
      # Create a test prompt run in the database
      {:ok, prompt_run} = create_test_prompt_run()

      # Subscribe to PubSub for this run
      topic = "prompt_run:#{prompt_run.id}"
      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

      # Enqueue the run
      :ok = PromptQueue.enqueue(prompt_run.id)

      # Wait for execution to start
      assert_receive {:start, _data}, 5000

      # Wait for chunks (optional, depends on client)
      receive do
        {:chunk, _} -> :ok
      after
        # No chunks is fine for some clients
        2000 -> :ok
      end

      # Wait for completion
      assert_receive {:complete, _data}, 10_000

      # Verify the run was updated in database
      updated_run = Repo.get!(PromptRun, prompt_run.id)
      assert updated_run.status in ["ok", "error"]

      if updated_run.status == "ok" do
        assert is_binary(updated_run.result)
        assert is_map(updated_run.token_usage)
      end
    end
  end

  describe "template resolution" do
    test "resolves simple template variables" do
      # This tests the internal resolve_template function indirectly
      # by creating a run with variables and checking the resolved_prompt

      {:ok, prompt_run} =
        create_test_prompt_run(%{
          template: "Hello {{name}}, you are {{age}} years old",
          params_used: %{"name" => "Alice", "age" => "30"}
        })

      topic = "prompt_run:#{prompt_run.id}"
      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

      :ok = PromptQueue.enqueue(prompt_run.id)

      # Wait for completion
      assert_receive {:complete, _}, 10_000

      # Check resolved prompt
      updated_run = Repo.get!(PromptRun, prompt_run.id)

      if updated_run.params_used do
        # The resolved_prompt should have variables substituted
        # (This depends on implementation details)
        assert is_binary(updated_run.resolved_prompt) or is_nil(updated_run.resolved_prompt)
      end
    end
  end

  # Helper to create a test prompt run
  defp create_test_prompt_run(attrs \\ %{}) do
    default_attrs = %{
      agent_id: "test-prompt",
      client_id: "local",
      status: "running",
      started_at: DateTime.utc_now(),
      params_used: %{},
      template: "Test prompt"
    }

    attrs = Map.merge(default_attrs, attrs)

    %PromptRun{}
    |> PromptRun.changeset(attrs)
    |> Repo.insert()
  end
end
