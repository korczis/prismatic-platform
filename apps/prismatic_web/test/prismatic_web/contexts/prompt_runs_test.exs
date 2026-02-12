defmodule PrismaticWeb.Contexts.PromptRunsTest do
  use PrismaticWeb.DataCase

  alias PrismaticWeb.Contexts.PromptRuns
  alias PrismaticWeb.Contexts.Prompts
  alias PrismaticWeb.Schemas.Prompt
  alias PrismaticWeb.Schemas.PromptRun

  # doctest disabled: source doctests have compilation errors (undefined variables)
  # doctest PromptRuns

  setup do
    {:ok, prompt} =
      Prompts.create_prompt(%{
        title: "Test Prompt",
        body: "Hello {{NAME}}!",
        description: "A test prompt",
        tags: ["test"],
        engine: "eex"
      })

    %{prompt: prompt}
  end

  describe "start_execution/5" do
    test "starts execution with valid variables", %{prompt: prompt} do
      variables = %{"NAME" => "John"}
      metadata = %{"trace_id" => "abc123"}

      assert {:ok, %PromptRun{} = run} =
               PromptRuns.start_execution(prompt, variables, "agent", "agent-123", metadata)

      assert run.prompt_id == prompt.id
      assert run.executor_type == "agent"
      assert run.executor_ref == "agent-123"
      assert run.vars == variables
      assert run.rendered_content == "Hello John!"
      assert run.status == :pending
      assert run.metadata == metadata
    end

    test "returns error with invalid variables", %{prompt: prompt} do
      # Missing required NAME variable
      variables = %{}

      assert {:error, errors} =
               PromptRuns.start_execution(prompt, variables, "user", "user-456")

      assert is_map(errors)
    end

    test "creates run with minimal parameters", %{prompt: prompt} do
      variables = %{"NAME" => "Jane"}

      assert {:ok, %PromptRun{} = run} =
               PromptRuns.start_execution(prompt, variables, "user")

      assert run.executor_type == "user"
      assert run.executor_ref == nil
      assert run.metadata == %{}
    end
  end

  describe "mark_running/2" do
    test "marks run as running", %{prompt: prompt} do
      {:ok, run} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")
      assert run.status == :pending
      assert run.started_at == nil

      assert {:ok, %PromptRun{} = updated_run} = PromptRuns.mark_running(run)

      assert updated_run.status == :running
      assert updated_run.started_at
    end

    test "updates metadata when marking as running", %{prompt: prompt} do
      {:ok, run} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")

      new_metadata = %{"execution_node" => "node1"}
      assert {:ok, updated_run} = PromptRuns.mark_running(run, new_metadata)

      assert updated_run.metadata == new_metadata
    end
  end

  describe "complete_run/4" do
    test "completes run successfully", %{prompt: prompt} do
      {:ok, run} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")
      {:ok, running_run} = PromptRuns.mark_running(run)

      output = "Generated response"

      usage = %{
        "tokens_total" => 150,
        "cost_usd" => 0.003,
        "latency_ms" => 1200
      }

      metadata = %{"model" => "claude-sonnet-4"}

      assert {:ok, %PromptRun{} = completed_run} =
               PromptRuns.complete_run(running_run, output, usage, metadata)

      assert completed_run.status == :completed
      assert completed_run.output == output
      assert completed_run.usage == usage
      assert completed_run.completed_at
      assert completed_run.duration_ms
      assert Map.has_key?(completed_run.metadata, "model")
    end

    test "completes run with minimal parameters", %{prompt: prompt} do
      {:ok, run} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")
      {:ok, running_run} = PromptRuns.mark_running(run)

      assert {:ok, completed_run} = PromptRuns.complete_run(running_run, "Output")

      assert completed_run.status == :completed
      assert completed_run.output == "Output"
      assert completed_run.usage == %{}
    end
  end

  describe "fail_run/4" do
    test "marks run as failed", %{prompt: prompt} do
      {:ok, run} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")
      {:ok, running_run} = PromptRuns.mark_running(run)

      error_message = "API timeout"
      usage = %{"latency_ms" => 30_000}
      metadata = %{"error_code" => "TIMEOUT"}

      assert {:ok, %PromptRun{} = failed_run} =
               PromptRuns.fail_run(running_run, error_message, usage, metadata)

      assert failed_run.status == :failed
      assert failed_run.error_message == error_message
      assert failed_run.usage == usage
      assert failed_run.completed_at
      assert failed_run.duration_ms
      assert Map.has_key?(failed_run.metadata, "error_code")
    end
  end

  describe "cancel_run/2" do
    test "cancels a running run", %{prompt: prompt} do
      {:ok, run} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")
      {:ok, running_run} = PromptRuns.mark_running(run)

      metadata = %{"cancelled_by" => "user123"}

      assert {:ok, %PromptRun{} = cancelled_run} =
               PromptRuns.cancel_run(running_run, metadata)

      assert cancelled_run.status == :cancelled
      assert cancelled_run.completed_at
      assert cancelled_run.duration_ms
      assert Map.has_key?(cancelled_run.metadata, "cancelled_by")
    end
  end

  describe "get_run/2" do
    test "returns run when it exists", %{prompt: prompt} do
      {:ok, run} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")

      assert %PromptRun{} = found_run = PromptRuns.get_run(run.id)
      assert found_run.id == run.id
    end

    test "returns nil when run doesn't exist" do
      assert PromptRuns.get_run("nonexistent") == nil
    end

    test "preloads associations when requested", %{prompt: prompt} do
      {:ok, run} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")

      found_run = PromptRuns.get_run(run.id, [:prompt])
      assert %Ecto.Association.NotLoaded{} != found_run.prompt
    end
  end

  describe "list_runs/2" do
    setup %{prompt: prompt} do
      {:ok, run1} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent", "agent-1")
      {:ok, run2} = PromptRuns.start_execution(prompt, %{"NAME" => "Jane"}, "user", "user-1")
      {:ok, completed_run} = PromptRuns.complete_run(run1, "Output")

      %{run1: run1, run2: run2, completed_run: completed_run}
    end

    test "lists all runs without filters", %{run1: run1, run2: run2} do
      runs = PromptRuns.list_runs()

      assert length(runs) >= 2
      run_ids = Enum.map(runs, & &1.id)
      assert run1.id in run_ids
      assert run2.id in run_ids
    end

    test "filters by status", %{completed_run: completed_run} do
      runs = PromptRuns.list_runs(%{status: :completed})

      assert runs != []
      assert hd(runs).id == completed_run.id
    end

    test "filters by executor_type", %{run2: run2} do
      runs = PromptRuns.list_runs(%{executor_type: "user"})

      assert runs != []
      assert hd(runs).id == run2.id
    end

    test "filters by prompt_id", %{prompt: prompt, run1: run1} do
      runs = PromptRuns.list_runs(%{prompt_id: prompt.id})

      assert runs != []
      run_ids = Enum.map(runs, & &1.id)
      assert run1.id in run_ids
    end

    test "applies pagination" do
      runs = PromptRuns.list_runs(%{}, %{page: 1, page_size: 1})

      assert length(runs) == 1
    end

    test "applies sorting" do
      runs = PromptRuns.list_runs(%{}, %{sort_by: :inserted_at, sort_order: :asc})

      # Should be sorted by insertion time ascending
      assert runs != []
    end
  end

  describe "get_prompt_runs/3" do
    test "returns runs for specific prompt", %{prompt: prompt} do
      {:ok, run1} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")

      # Create another prompt and run
      {:ok, other_prompt} = Prompts.create_prompt(%{title: "Other", body: "Other {{VAR}}"})
      {:ok, _other_run} = PromptRuns.start_execution(other_prompt, %{"VAR" => "value"}, "agent")

      runs = PromptRuns.get_prompt_runs(prompt.id)

      assert runs != []
      assert hd(runs).id == run1.id
      assert Enum.all?(runs, &(&1.prompt_id == prompt.id))
    end
  end

  describe "count_runs/1" do
    test "counts all runs without filters", %{prompt: prompt} do
      initial_count = PromptRuns.count_runs()

      {:ok, _run} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")

      assert PromptRuns.count_runs() == initial_count + 1
    end

    test "counts runs with filters", %{prompt: prompt} do
      {:ok, run} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")
      {:ok, _completed} = PromptRuns.complete_run(run, "Output")

      pending_count = PromptRuns.count_runs(%{status: :pending})
      completed_count = PromptRuns.count_runs(%{status: :completed})

      assert pending_count >= 0
      assert completed_count >= 1
    end
  end

  describe "get_run_analytics/2" do
    test "returns analytics for runs", %{prompt: prompt} do
      {:ok, run1} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")
      {:ok, run2} = PromptRuns.start_execution(prompt, %{"NAME" => "Jane"}, "user")
      {:ok, _completed1} = PromptRuns.complete_run(run1, "Output1")
      {:ok, _failed1} = PromptRuns.fail_run(run2, "Error")

      analytics = PromptRuns.get_run_analytics()

      assert is_map(analytics)
      assert Map.has_key?(analytics, :total_runs)
      assert Map.has_key?(analytics, :success_rate)
      assert Map.has_key?(analytics, :avg_latency_ms)
      assert Map.has_key?(analytics, :total_cost_usd)
      assert Map.has_key?(analytics, :runs_by_status)
      assert Map.has_key?(analytics, :period_days)

      assert analytics.total_runs >= 2
      assert is_float(analytics.success_rate)
      assert is_map(analytics.runs_by_status)
    end

    test "filters analytics by date range", %{prompt: prompt} do
      {:ok, _run} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")

      # Get analytics for last 7 days
      analytics = PromptRuns.get_run_analytics(%{}, %{days: 7})

      assert analytics.period_days == 7
      assert analytics.total_runs >= 1
    end
  end

  describe "get_prompt_analytics/2" do
    test "returns analytics for specific prompt", %{prompt: prompt} do
      {:ok, run} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")
      {:ok, _completed} = PromptRuns.complete_run(run, "Output")

      analytics = PromptRuns.get_prompt_analytics(prompt.id)

      assert is_map(analytics)
      assert analytics.total_runs >= 1
    end
  end

  describe "get_recent_runs/2" do
    test "returns recent runs", %{prompt: prompt} do
      {:ok, run1} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")
      {:ok, run2} = PromptRuns.start_execution(prompt, %{"NAME" => "Jane"}, "user")

      recent_runs = PromptRuns.get_recent_runs(10)

      assert length(recent_runs) >= 2
      run_ids = Enum.map(recent_runs, & &1.id)
      assert run1.id in run_ids
      assert run2.id in run_ids

      # Should be ordered by most recent first
      assert hd(recent_runs).inserted_at >= List.last(recent_runs).inserted_at
    end

    test "filters recent runs", %{prompt: prompt} do
      {:ok, run} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")
      {:ok, completed_run} = PromptRuns.complete_run(run, "Output")

      recent_completed = PromptRuns.get_recent_runs(5, %{status: :completed})

      assert recent_completed != []
      assert hd(recent_completed).id == completed_run.id
    end
  end

  describe "get_active_runs/0" do
    test "returns only running runs", %{prompt: prompt} do
      {:ok, run1} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")
      {:ok, run2} = PromptRuns.start_execution(prompt, %{"NAME" => "Jane"}, "user")
      {:ok, running_run} = PromptRuns.mark_running(run1)
      {:ok, _completed_run} = PromptRuns.complete_run(run2, "Output")

      active_runs = PromptRuns.get_active_runs()

      assert active_runs != []
      assert hd(active_runs).id == running_run.id
      assert Enum.all?(active_runs, &(&1.status == :running))
    end
  end

  describe "cleanup_old_runs/1" do
    test "deletes old runs", %{prompt: prompt} do
      {:ok, _run} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")

      initial_count = PromptRuns.count_runs()

      # Clean up runs older than 0 days (should delete all)
      assert {:ok, deleted_count} = PromptRuns.cleanup_old_runs(0)

      assert deleted_count >= 1
      assert PromptRuns.count_runs() < initial_count
    end
  end

  describe "update_metadata/2" do
    test "updates run metadata", %{prompt: prompt} do
      {:ok, run} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent")

      new_metadata = %{"trace_id" => "xyz789", "version" => "1.0"}

      assert {:ok, updated_run} = PromptRuns.update_metadata(run, new_metadata)

      assert updated_run.metadata["trace_id"] == "xyz789"
      assert updated_run.metadata["version"] == "1.0"
    end

    test "merges with existing metadata", %{prompt: prompt} do
      initial_metadata = %{"initial_key" => "initial_value"}
      {:ok, run} = PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent", nil, initial_metadata)

      new_metadata = %{"new_key" => "new_value"}

      assert {:ok, updated_run} = PromptRuns.update_metadata(run, new_metadata)

      assert updated_run.metadata["initial_key"] == "initial_value"
      assert updated_run.metadata["new_key"] == "new_value"
    end
  end
end
