defmodule PrismaticCompliance.IRContextTest do
  use ExUnit.Case, async: true

  alias PrismaticCompliance.IRContext.InMemoryImplementation

  setup do
    {:ok, pid} = InMemoryImplementation.start_link(name: :"test_ir_context_#{System.unique_integer()}")
    %{ir_context: pid}
  end

  describe "IRContext behavior contract" do
    test "get_investigation/1 returns investigation data for valid ID", %{ir_context: ctx} do
      # Use seeded test data
      assert {:ok, investigation} = InMemoryImplementation.get_investigation(ctx, "inv-001")

      assert investigation.id == "inv-001"
      assert investigation.status == :completed
      assert investigation.type == :person_investigation
      assert investigation.target == "john-doe"
      assert %DateTime{} = investigation.created_at
      assert %DateTime{} = investigation.updated_at
      assert is_map(investigation.metadata)
    end

    test "get_investigation/1 returns error for invalid ID", %{ir_context: ctx} do
      assert {:error, :not_found} = InMemoryImplementation.get_investigation(ctx, "nonexistent")
    end

    test "list_investigations/1 returns all investigations with empty criteria", %{ir_context: ctx} do
      assert {:ok, investigations} = InMemoryImplementation.list_investigations(ctx, %{})

      assert length(investigations) >= 3
      assert Enum.all?(investigations, fn inv ->
        is_binary(inv.id) and
        is_atom(inv.status) and
        is_atom(inv.type) and
        is_binary(inv.target)
      end)
    end

    test "list_investigations/1 filters by status", %{ir_context: ctx} do
      assert {:ok, completed_investigations} =
        InMemoryImplementation.list_investigations(ctx, %{status: :completed})

      assert !Enum.empty?(completed_investigations)
      assert Enum.all?(completed_investigations, &(&1.status == :completed))
    end

    test "list_investigations/1 filters by type", %{ir_context: ctx} do
      assert {:ok, person_investigations} =
        InMemoryImplementation.list_investigations(ctx, %{type: :person_investigation})

      assert !Enum.empty?(person_investigations)
      assert Enum.all?(person_investigations, &(&1.type == :person_investigation))
    end

    test "get_investigation_artifacts/1 returns artifacts for valid investigation", %{ir_context: ctx} do
      assert {:ok, artifacts} = InMemoryImplementation.get_investigation_artifacts(ctx, "inv-001")

      assert length(artifacts) >= 2
      assert Enum.all?(artifacts, fn artifact ->
        artifact.investigation_id == "inv-001" and
        is_binary(artifact.id) and
        is_atom(artifact.type) and
        is_atom(artifact.source)
      end)
    end

    test "get_investigation_artifacts/1 returns empty list for investigation with no artifacts", %{ir_context: ctx} do
      assert {:ok, []} = InMemoryImplementation.get_investigation_artifacts(ctx, "inv-003")
    end

    test "get_pvm_execution_data/1 returns execution data for valid investigation", %{ir_context: ctx} do
      assert {:ok, execution_data} = InMemoryImplementation.get_pvm_execution_data(ctx, "inv-001")

      assert execution_data.investigation_id == "inv-001"
      assert is_binary(execution_data.workflow_id)
      assert is_binary(execution_data.execution_id)
      assert is_atom(execution_data.status)
      assert %DateTime{} = execution_data.started_at
      assert execution_data.steps_completed > 0
      assert execution_data.steps_total > 0
      assert is_map(execution_data.performance_metrics)
    end

    test "get_pvm_execution_data/1 returns error for investigation without execution data", %{ir_context: ctx} do
      assert {:error, :not_found} = InMemoryImplementation.get_pvm_execution_data(ctx, "inv-003")
    end

    test "get_system_health/0 returns comprehensive health status", %{ir_context: ctx} do
      assert {:ok, health} = InMemoryImplementation.get_system_health(ctx)

      assert %DateTime{} = health.timestamp
      assert health.overall_status in [:healthy, :degraded, :unhealthy]
      assert is_map(health.components)
      assert Map.has_key?(health.components, :ir_system)
      assert Map.has_key?(health.components, :pvm_system)
      assert Map.has_key?(health.components, :database)
      assert is_map(health.metrics)
    end

    test "get_compliance_events/2 returns events since specified time", %{ir_context: ctx} do
      one_hour_ago = DateTime.add(DateTime.utc_now(), -1, :hour)

      assert {:ok, events} = InMemoryImplementation.get_compliance_events(ctx, one_hour_ago, %{})

      assert is_list(events)
      assert Enum.all?(events, fn event ->
        DateTime.compare(event.timestamp, one_hour_ago) == :gt and
        is_binary(event.id) and
        is_atom(event.type) and
        match?(%DateTime{}, event.timestamp)
      end)
    end

    test "get_compliance_events/2 filters events by type", %{ir_context: ctx} do
      one_day_ago = DateTime.add(DateTime.utc_now(), -24, :hour)

      assert {:ok, events} = InMemoryImplementation.get_compliance_events(
        ctx,
        one_day_ago,
        %{type: :critical_finding}
      )

      assert Enum.all?(events, &(&1.type == :critical_finding))
    end

    test "search_investigations/2 returns relevant search results", %{ir_context: ctx} do
      assert {:ok, results} = InMemoryImplementation.search_investigations(ctx, "john", [])

      assert is_list(results)
      assert Enum.all?(results, fn result ->
        is_binary(result.id) and
        is_float(result.relevance_score) and
        result.relevance_score >= 0 and
        result.relevance_score <= 1.0 and
        is_map(result.investigation)
      end)

      # Should find the john-doe investigation
      john_results = Enum.filter(results, fn result ->
        String.contains?(result.investigation.target, "john")
      end)
      assert !Enum.empty?(john_results)
    end

    test "search_investigations/2 with structured query", %{ir_context: ctx} do
      query = %{type: :person_investigation, status: :completed}
      assert {:ok, results} = InMemoryImplementation.search_investigations(ctx, query, [])

      assert is_list(results)
      matching_results = Enum.filter(results, fn result ->
        inv = result.investigation
        inv.type == :person_investigation and inv.status == :completed
      end)
      assert !Enum.empty?(matching_results)
    end
  end

  describe "InMemoryImplementation additional features" do
    test "reset/1 clears all data and reseeds", %{ir_context: ctx} do
      # Verify initial data exists
      assert {:ok, investigations} = InMemoryImplementation.list_investigations(ctx, %{})
      initial_count = length(investigations)
      assert initial_count >= 3

      # Reset should clear and reseed
      assert :ok = InMemoryImplementation.reset(ctx)

      # Should still have seeded data
      assert {:ok, investigations_after_reset} = InMemoryImplementation.list_investigations(ctx, %{})
      assert length(investigations_after_reset) >= 3
    end

    test "seed_test_data/2 adds custom test data", %{ir_context: ctx} do
      custom_investigation = %{
        id: "custom-inv-001",
        status: :in_progress,
        type: :custom_investigation,
        target: "custom-target",
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now(),
        metadata: %{custom: true}
      }

      assert :ok = InMemoryImplementation.seed_test_data(ctx, %{
        investigations: [custom_investigation]
      })

      assert {:ok, investigation} = InMemoryImplementation.get_investigation(ctx, "custom-inv-001")
      assert investigation.type == :custom_investigation
      assert investigation.metadata.custom == true
    end
  end

  describe "error handling and edge cases" do
    test "handles concurrent access gracefully", %{ir_context: ctx} do
      # Spawn multiple processes accessing the same data
      tasks = for i <- 1..10 do
        Task.async(fn ->
          {:ok, investigations} = InMemoryImplementation.list_investigations(ctx, %{})
          {i, length(investigations)}
        end)
      end

      results = Task.await_many(tasks)

      # All tasks should succeed and return consistent data
      assert length(results) == 10
      assert Enum.all?(results, fn {_i, count} -> count >= 3 end)
    end

    test "maintains data integrity during operations", %{ir_context: ctx} do
      # Get initial state
      {:ok, initial_investigations} = InMemoryImplementation.list_investigations(ctx, %{})
      initial_count = length(initial_investigations)

      # Perform multiple reads - should not change data
      for _i <- 1..5 do
        {:ok, _} = InMemoryImplementation.get_investigation(ctx, "inv-001")
        {:ok, _} = InMemoryImplementation.get_investigation_artifacts(ctx, "inv-001")
        {:ok, _} = InMemoryImplementation.get_pvm_execution_data(ctx, "inv-001")
      end

      # Data should remain unchanged
      {:ok, final_investigations} = InMemoryImplementation.list_investigations(ctx, %{})
      assert length(final_investigations) == initial_count
    end

    test "handles empty search results gracefully", %{ir_context: ctx} do
      assert {:ok, results} = InMemoryImplementation.search_investigations(ctx, "nonexistent-term-xyz", [])
      assert results == []
    end

    test "handles malformed criteria gracefully", %{ir_context: ctx} do
      # Should not crash with invalid criteria
      assert {:ok, investigations} = InMemoryImplementation.list_investigations(ctx, %{
        invalid_key: :invalid_value,
        another_invalid: "test"
      })

      # Should still return all investigations (criteria ignored)
      assert length(investigations) >= 3
    end
  end
end
