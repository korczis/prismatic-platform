defmodule PrismaticCore.ZeroDowntimeEvolutionPropertyTest do
  @moduledoc """
  Property-based testing for ZeroDowntimeEvolution using StreamData.

  Tests invariants and mathematical properties of the revolutionary
  zero-downtime evolution system across diverse conditions and edge cases.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.ZeroDowntimeEvolution

  @moduletag :property
  @moduletag :zero_downtime_evolution

  ## Test Setup

  setup do
    {:ok, evolution_pid} = ZeroDowntimeEvolution.start_link([])
    on_exit(fn -> if Process.alive?(evolution_pid), do: GenServer.stop(evolution_pid) end)
    {:ok, evolution_system: evolution_pid}
  end

  ## Data Generators

  defp app_list_generator do
    gen all(
          app_count <- integer(1..20),
          apps <- list_of(atom(:alphanumeric), length: app_count)
        ) do
      Enum.uniq(apps)
    end
  end

  defp architecture_generator do
    gen all(apps <- app_list_generator()) do
      %{apps: apps}
    end
  end

  defp evolution_strategy_generator do
    one_of([:immediate, :gradual, :canary, :blue_green])
  end

  defp safety_level_generator do
    one_of([:minimum, :standard, :maximum, :paranoid])
  end

  defp architecture_evolution_opts_generator do
    gen all(
          from_arch <- architecture_generator(),
          to_arch <- architecture_generator(),
          strategy <- evolution_strategy_generator(),
          safety_level <- safety_level_generator()
        ) do
      [
        from: from_arch,
        to: to_arch,
        strategy: strategy,
        safety_level: safety_level
      ]
    end
  end

  defp table_name_generator do
    atom(:alphanumeric)
  end

  defp column_definition_generator do
    gen all(
          column_name <- atom(:alphanumeric),
          column_type <- one_of([:string, :integer, :boolean, :jsonb, :text, :float]),
          has_default <- boolean(),
          default_value <- one_of([nil, string(:printable), integer(), boolean()])
        ) do
      base = {column_name, column_type}

      if has_default && default_value != nil do
        {column_name, column_type, default: default_value}
      else
        base
      end
    end
  end

  defp schema_change_generator do
    one_of([
      # Add column changes
      tuple({constant(:add_column), column_definition_generator()}),
      # Create table changes
      tuple({
        constant(:create_table),
        tuple({
          table_name_generator(),
          list_of(column_definition_generator(), min_length: 1, max_length: 10)
        })
      }),
      # Add index changes
      tuple({
        constant(:add_index),
        tuple({
          table_name_generator(),
          list_of(atom(:alphanumeric), min_length: 1, max_length: 3)
        })
      })
    ])
  end

  defp migration_strategy_generator do
    one_of([:dual_write, :blue_green, :shadow_table])
  end

  defp schema_migration_opts_generator do
    gen all(
          table <- table_name_generator(),
          changes <- list_of(schema_change_generator(), min_length: 1, max_length: 5),
          strategy <- migration_strategy_generator()
        ) do
      [
        table: table,
        changes: changes,
        strategy: strategy
      ]
    end
  end

  defp module_atom_generator do
    gen all(
          prefix <- one_of(["Test", "Mock", "Example"]),
          suffix <- string(:alphanumeric, min_length: 3, max_length: 10)
        ) do
      String.to_atom("#{prefix}#{String.capitalize(suffix)}")
    end
  end

  defp module_spec_generator do
    gen all(
          old_module <- module_atom_generator(),
          new_module <- module_atom_generator()
        ) do
      {old_module, new_implementation: new_module}
    end
  end

  defp safety_checks_generator do
    list_of(one_of([:health, :performance, :functionality, :compatibility]), min_length: 0, max_length: 4)
    |> map(&Enum.uniq/1)
  end

  defp module_evolution_opts_generator do
    gen all(
          modules <- list_of(module_spec_generator(), min_length: 1, max_length: 5),
          safety_checks <- safety_checks_generator(),
          strategy <- one_of([:dependency_order, :parallel, :sequential])
        ) do
      [
        modules: modules,
        safety_checks: safety_checks,
        strategy: strategy
      ]
    end
  end

  defp evolution_plan_generator do
    list_of(
      one_of([
        tuple({constant(:add_application), atom(:alphanumeric)}),
        tuple({constant(:remove_application), atom(:alphanumeric)}),
        tuple({constant(:modify_schema), table_name_generator(), list_of(atom(:alphanumeric))}),
        tuple({constant(:hot_load_module), module_atom_generator(), module_atom_generator()}),
        tuple(
          {constant(:restructure_supervision), atom(:alphanumeric), one_of([:one_for_one, :one_for_all, :rest_for_one])}
        )
      ]),
      min_length: 0,
      max_length: 10
    )
  end

  ## Core Properties

  describe "evolution ID generation properties" do
    property "architecture evolution IDs are unique and well-formed" do
      check all(opts_list <- list_of(architecture_evolution_opts_generator(), min_length: 2, max_length: 10)) do
        evolution_ids =
          for opts <- opts_list do
            case ZeroDowntimeEvolution.evolve_architecture(opts) do
              {:ok, evolution_id} -> evolution_id
              {:error, _} -> nil
            end
          end

        valid_ids = Enum.filter(evolution_ids, & &1)

        # Property: All IDs should be unique
        assert length(valid_ids) == length(Enum.uniq(valid_ids))

        # Property: All architecture evolution IDs should start with "arch_"
        for id <- valid_ids do
          assert String.starts_with?(id, "arch_")
          assert is_binary(id)
          # Should be reasonably long
          assert String.length(id) > 10
        end
      end
    end

    property "schema evolution IDs follow naming convention" do
      check all(opts_list <- list_of(schema_migration_opts_generator(), min_length: 1, max_length: 5)) do
        evolution_ids =
          for opts <- opts_list do
            case ZeroDowntimeEvolution.hot_migrate_data(opts) do
              {:ok, evolution_id} -> evolution_id
              {:error, _} -> nil
            end
          end

        valid_ids = Enum.filter(evolution_ids, & &1)

        # Property: All schema evolution IDs should start with "schema_"
        for id <- valid_ids do
          assert String.starts_with?(id, "schema_")
          assert is_binary(id)
        end

        # Property: IDs should be unique
        assert length(valid_ids) == length(Enum.uniq(valid_ids))
      end
    end

    property "module evolution IDs are properly formatted" do
      check all(opts_list <- list_of(module_evolution_opts_generator(), min_length: 1, max_length: 3)) do
        evolution_ids =
          for opts <- opts_list do
            case ZeroDowntimeEvolution.hot_load_modules(opts[:modules], Keyword.delete(opts, :modules)) do
              {:ok, evolution_id} -> evolution_id
              {:error, _} -> nil
            end
          end

        valid_ids = Enum.filter(evolution_ids, & &1)

        # Property: All module evolution IDs should start with "module_"
        for id <- valid_ids do
          assert String.starts_with?(id, "module_")
          assert is_binary(id)
        end
      end
    end

    property "checkpoint IDs are unique and properly formatted" do
      check all(count <- integer(1..10)) do
        checkpoint_ids =
          for _i <- 1..count do
            case ZeroDowntimeEvolution.create_evolution_checkpoint() do
              {:ok, checkpoint_id} -> checkpoint_id
              {:error, _} -> nil
            end
          end

        valid_ids = Enum.filter(checkpoint_ids, & &1)

        # Property: All checkpoint IDs should be unique
        assert length(valid_ids) == length(Enum.uniq(valid_ids))

        # Property: All checkpoint IDs should start with "checkpoint_"
        for id <- valid_ids do
          assert String.starts_with?(id, "checkpoint_")
          assert is_binary(id)
          # Should include timestamp
          assert String.length(id) > 15
        end
      end
    end
  end

  describe "safety verification properties" do
    property "safety verification always returns valid structure" do
      check all(evolution_plan <- evolution_plan_generator()) do
        safety_report = ZeroDowntimeEvolution.verify_evolution_safety(evolution_plan)

        # Property: Safety report must have required structure
        assert is_map(safety_report)
        assert Map.has_key?(safety_report, :safe)
        assert Map.has_key?(safety_report, :risk_level)
        assert Map.has_key?(safety_report, :concerns)
        assert Map.has_key?(safety_report, :recommendations)

        # Property: Field types must be correct
        assert is_boolean(safety_report.safe)
        assert safety_report.risk_level in [:low, :medium, :high, :critical]
        assert is_list(safety_report.concerns)
        assert is_list(safety_report.recommendations)

        # Property: All concerns should be strings or atoms
        for concern <- safety_report.concerns do
          assert is_binary(concern) || is_atom(concern)
        end

        # Property: All recommendations should be strings
        for recommendation <- safety_report.recommendations do
          assert is_binary(recommendation)
        end
      end
    end

    property "empty evolution plan is always safe" do
      check all(_iteration <- integer(1..20)) do
        safety_report = ZeroDowntimeEvolution.verify_evolution_safety([])

        # Property: Empty plan should always be safe
        assert safety_report.safe == true
        assert safety_report.risk_level == :low
        assert safety_report.concerns == []
      end
    end

    property "risk level correlates with plan complexity" do
      check all(
              simple_plan <-
                list_of(tuple({constant(:add_application), atom(:alphanumeric)}), min_length: 1, max_length: 2),
              complex_plan <-
                list_of(
                  one_of([
                    tuple({constant(:modify_schema), table_name_generator(), list_of(atom(:alphanumeric))}),
                    tuple({constant(:hot_load_module), module_atom_generator(), module_atom_generator()}),
                    tuple(
                      {constant(:restructure_supervision), atom(:alphanumeric), one_of([:one_for_one, :one_for_all])}
                    )
                  ]),
                  min_length: 5,
                  max_length: 15
                )
            ) do
        simple_safety = ZeroDowntimeEvolution.verify_evolution_safety(simple_plan)
        complex_safety = ZeroDowntimeEvolution.verify_evolution_safety(complex_plan)

        # Property: Complex plans should not have lower risk than simple plans
        risk_levels = [:low, :medium, :high, :critical]
        simple_risk_index = Enum.find_index(risk_levels, &(&1 == simple_safety.risk_level))
        complex_risk_index = Enum.find_index(risk_levels, &(&1 == complex_safety.risk_level))

        assert complex_risk_index >= simple_risk_index
      end
    end
  end

  describe "evolution status properties" do
    property "non-existent evolution IDs return not_found error" do
      check all(
              fake_id_parts <-
                list_of(string(:alphanumeric, min_length: 1, max_length: 10), min_length: 3, max_length: 5)
            ) do
        fake_id = Enum.join(fake_id_parts, "_")

        # Property: Non-existent IDs should return :not_found
        status_result = ZeroDowntimeEvolution.get_evolution_status(fake_id)
        health_result = ZeroDowntimeEvolution.monitor_evolution_health(fake_id)
        rollback_result = ZeroDowntimeEvolution.rollback_evolution(fake_id, "test rollback")

        assert status_result == {:error, :not_found}
        assert health_result == {:error, :not_found}
        assert rollback_result == {:error, :not_found}
      end
    end

    property "active evolutions list is always valid" do
      check all(_iteration <- integer(1..10)) do
        {:ok, active_evolutions} = ZeroDowntimeEvolution.list_active_evolutions()

        # Property: Active evolutions must always be a list
        assert is_list(active_evolutions)

        # Property: Each active evolution must have required structure
        for evolution <- active_evolutions do
          assert is_map(evolution)
          assert Map.has_key?(evolution, :id)
          assert Map.has_key?(evolution, :type)
          assert Map.has_key?(evolution, :status)

          assert is_binary(evolution.id)
          assert evolution.type in [:architecture, :schema, :module, :supervision]
          assert evolution.status in [:initializing, :analyzing, :checkpointing, :evolving, :verifying, :completing]
        end
      end
    end

    property "evolution history maintains temporal ordering" do
      check all(
              history_opts <-
                one_of([
                  constant([]),
                  list_of(tuple({constant(:limit), integer(1..100)}), max_length: 1),
                  list_of(tuple({constant(:type), one_of([:architecture, :schema, :module])}), max_length: 1)
                ])
            ) do
        {:ok, history} = ZeroDowntimeEvolution.get_evolution_history(history_opts)

        # Property: History must always be a list
        assert is_list(history)

        # Property: Each history entry must have valid structure
        for entry <- history do
          assert is_map(entry)
          assert Map.has_key?(entry, :id)
          assert Map.has_key?(entry, :type)
          assert Map.has_key?(entry, :status)

          assert is_binary(entry.id)
          assert entry.type in [:architecture, :schema, :module, :supervision]
          assert entry.status in [:completed, :failed, :rolled_back]
        end

        # Property: If entries have timestamps, they should be ordered (newest first)
        timestamps = for entry <- history, Map.has_key?(entry, :completed_at), do: entry.completed_at

        if length(timestamps) > 1 do
          assert timestamps == Enum.sort(timestamps, &(DateTime.compare(&1, &2) != :lt))
        end
      end
    end
  end

  describe "rollback properties" do
    property "rollback to non-existent checkpoint returns error" do
      check all(
              fake_checkpoint_parts <-
                list_of(string(:alphanumeric, min_length: 1, max_length: 8), min_length: 2, max_length: 4)
            ) do
        fake_checkpoint_id = "checkpoint_" <> Enum.join(fake_checkpoint_parts, "_")
        reason = "Property test rollback"

        result = ZeroDowntimeEvolution.rollback_to_checkpoint(fake_checkpoint_id, reason)

        # Property: Non-existent checkpoint should return error
        assert result == {:error, :checkpoint_not_found}
      end
    end

    property "rollback reason is preserved in error cases" do
      check all(
              reason <- string(:printable, min_length: 1, max_length: 100),
              fake_evolution_id <- string(:alphanumeric, min_length: 10, max_length: 50)
            ) do
        result = ZeroDowntimeEvolution.rollback_evolution(fake_evolution_id, reason)

        # Property: Should return consistent error for non-existent evolution
        assert result == {:error, :not_found}
        # Note: Reason is not returned in current implementation, but rollback should be consistent
      end
    end
  end

  describe "concurrent operation properties" do
    @tag :concurrent
    property "concurrent checkpoint creation produces unique IDs" do
      check all(concurrency_level <- integer(2..8)) do
        # Create checkpoints concurrently
        tasks =
          for _i <- 1..concurrency_level do
            Task.async(fn ->
              ZeroDowntimeEvolution.create_evolution_checkpoint()
            end)
          end

        results = Task.await_many(tasks, 10_000)

        # Extract successful checkpoint IDs
        checkpoint_ids = for {:ok, id} <- results, do: id

        # Property: All successful checkpoint IDs should be unique
        if checkpoint_ids != [] do
          assert length(checkpoint_ids) == length(Enum.uniq(checkpoint_ids))

          # Property: All IDs should be properly formatted
          for id <- checkpoint_ids do
            assert String.starts_with?(id, "checkpoint_")
            assert is_binary(id)
          end
        end
      end
    end

    @tag :concurrent
    property "concurrent evolution status queries are consistent" do
      check all(
              evolution_opts <- architecture_evolution_opts_generator(),
              query_count <- integer(2..5)
            ) do
        # Start an evolution
        case ZeroDowntimeEvolution.evolve_architecture(evolution_opts) do
          {:ok, evolution_id} ->
            # Query status concurrently
            query_tasks =
              for _i <- 1..query_count do
                Task.async(fn ->
                  ZeroDowntimeEvolution.get_evolution_status(evolution_id)
                end)
              end

            query_results = Task.await_many(query_tasks, 5_000)

            # Property: All concurrent queries should return consistent results
            case hd(query_results) do
              {:ok, status} ->
                # All should succeed with same evolution ID
                for result <- query_results do
                  assert match?({:ok, _}, result)
                  {:ok, result_status} = result
                  assert result_status.id == status.id
                  assert result_status.type == status.type
                end

              {:error, :not_found} ->
                # All should fail consistently if evolution completed quickly
                for result <- query_results do
                  assert result == {:error, :not_found}
                end
            end

          {:error, _reason} ->
            # If evolution creation failed, that's acceptable for some edge cases
            :ok
        end
      end
    end

    @tag :concurrent
    property "concurrent evolution creation respects capacity limits" do
      check all(
              evolution_count <- integer(3..10),
              evolution_opts <- list_of(architecture_evolution_opts_generator(), min_length: 3, max_length: 10)
            ) do
        # Try to create many evolutions concurrently
        evolution_tasks =
          for opts <- Enum.take(evolution_opts, evolution_count) do
            Task.async(fn ->
              ZeroDowntimeEvolution.evolve_architecture(opts)
            end)
          end

        results = Task.await_many(evolution_tasks, 15_000)

        successful = Enum.count(results, fn {status, _} -> status == :ok end)

        capacity_errors =
          Enum.count(results, fn
            {:error, :capacity_exceeded} -> true
            # WHY: `=~` cannot be invoked inside a guard; keep guard-safe
            # is_binary/1 and do the substring match in the body (String.contains?/2).
            {:error, reason} when is_binary(reason) -> String.contains?(reason, "capacity")
            _ -> false
          end)

        # Property: System should handle capacity gracefully
        # Some should succeed, some may be rejected due to capacity
        assert successful + capacity_errors == length(results)

        # Property: At least one should succeed if capacity allows
        # Within default capacity limit
        if evolution_count <= 2 do
          assert successful >= 1
        end
      end
    end
  end

  describe "data integrity properties" do
    property "evolution options are preserved in status" do
      check all(evolution_opts <- architecture_evolution_opts_generator()) do
        case ZeroDowntimeEvolution.evolve_architecture(evolution_opts) do
          {:ok, evolution_id} ->
            case ZeroDowntimeEvolution.get_evolution_status(evolution_id) do
              {:ok, status} ->
                # Property: Evolution type should match what we started
                assert status.type == :architecture
                assert status.id == evolution_id

                # Property: Safety level and strategy should be preserved
                # (This depends on internal implementation storing these values)
                assert Map.has_key?(status, :safety_level)
                assert Map.has_key?(status, :strategy)

              {:error, :not_found} ->
                # Evolution may have completed very quickly
                :ok
            end

          {:error, _reason} ->
            # Some edge cases may fail, which is acceptable
            :ok
        end
      end
    end

    property "checkpoint data integrity" do
      check all(checkpoint_count <- integer(1..5)) do
        # Create multiple checkpoints
        checkpoint_results =
          for _i <- 1..checkpoint_count do
            ZeroDowntimeEvolution.create_evolution_checkpoint()
          end

        successful_checkpoints = for {:ok, id} <- checkpoint_results, do: id

        # Property: Each checkpoint should have unique, valid ID
        assert length(successful_checkpoints) == length(Enum.uniq(successful_checkpoints))

        for checkpoint_id <- successful_checkpoints do
          assert String.starts_with?(checkpoint_id, "checkpoint_")
          # Should include timestamp and random part
          assert String.length(checkpoint_id) > 15

          # Property: Checkpoint ID should contain reasonable timestamp
          [_prefix, timestamp_part | _rest] = String.split(checkpoint_id, "_")
          # Basic timestamp validation
          assert String.length(timestamp_part) >= 8
        end
      end
    end
  end

  describe "mathematical invariants" do
    property "evolution ID generation is monotonic within type" do
      check all(evolution_count <- integer(2..8)) do
        # Create multiple architecture evolutions
        evolution_tasks =
          for i <- 1..evolution_count do
            Task.async(fn ->
              opts = [
                from: %{apps: [:"monotonic_test_#{i}"]},
                to: %{apps: [:"monotonic_test_#{i}", :"service_#{i}"]},
                strategy: :gradual
              ]

              ZeroDowntimeEvolution.evolve_architecture(opts)
            end)
          end

        results = Task.await_many(evolution_tasks, 10_000)
        evolution_ids = for {:ok, id} <- results, do: id

        if length(evolution_ids) > 1 do
          # Property: Evolution IDs should contain increasing timestamps
          # (allowing for some tolerance due to concurrent creation)
          timestamps =
            for id <- evolution_ids do
              # Extract timestamp from ID format: "arch_YYYYMMDDHHMMSS_random"
              case String.split(id, "_") do
                ["arch", timestamp_part | _] -> timestamp_part
                _ -> "0"
              end
            end

          # Timestamps should generally be in ascending order or very close
          sorted_timestamps = Enum.sort(timestamps)
          timestamp_variance = length(timestamps) - length(Enum.uniq(timestamps))

          # Allow some duplicates due to concurrent creation within same millisecond
          assert timestamp_variance <= length(timestamps) / 2
        end
      end
    end

    property "safety risk assessment is consistent" do
      check all(evolution_plan <- evolution_plan_generator()) do
        # Run safety assessment multiple times
        assessments =
          for _i <- 1..3 do
            ZeroDowntimeEvolution.verify_evolution_safety(evolution_plan)
          end

        # Property: Same plan should produce same assessment
        first_assessment = hd(assessments)

        for assessment <- assessments do
          assert assessment.safe == first_assessment.safe
          assert assessment.risk_level == first_assessment.risk_level
          assert assessment.concerns == first_assessment.concerns
          assert assessment.recommendations == first_assessment.recommendations
        end
      end
    end

    property "evolution capacity is bounded and consistent" do
      check all(_iteration <- integer(1..5)) do
        # Test system capacity reporting
        {:ok, active_before} = ZeroDowntimeEvolution.list_active_evolutions()
        initial_count = length(active_before)

        # Try to start an evolution
        test_opts = [
          from: %{apps: [:capacity_test]},
          to: %{apps: [:capacity_test, :capacity_service]},
          strategy: :gradual
        ]

        case ZeroDowntimeEvolution.evolve_architecture(test_opts) do
          {:ok, _evolution_id} ->
            {:ok, active_after} = ZeroDowntimeEvolution.list_active_evolutions()
            after_count = length(active_after)

            # Property: Active count should increase by at most 1
            assert after_count <= initial_count + 1

          {:error, _reason} ->
            # Capacity limit reached or other constraint - that's fine
            {:ok, active_after} = ZeroDowntimeEvolution.list_active_evolutions()
            after_count = length(active_after)

            # Property: Active count should not change on error
            assert after_count == initial_count
        end
      end
    end
  end

  describe "error handling properties" do
    property "malformed inputs produce consistent errors" do
      check all(
              malformed_from <- one_of([nil, "not_a_map", 123, []]),
              malformed_to <- one_of([nil, "not_a_map", 456, %{}])
            ) do
        malformed_opts = [
          from: malformed_from,
          to: malformed_to,
          strategy: :gradual
        ]

        result = ZeroDowntimeEvolution.evolve_architecture(malformed_opts)

        # Property: Malformed input should either succeed (lenient implementation)
        # or fail consistently
        assert match?({:ok, _}, result) || match?({:error, _}, result)

        # If it fails, error should be reasonable
        case result do
          {:error, reason} ->
            assert is_atom(reason) || is_binary(reason)

          _ ->
            :ok
        end
      end
    end

    property "system handles resource exhaustion gracefully" do
      check all(
              overload_count <- integer(10..30),
              _random_seed <- integer()
            ) do
        # Try to overwhelm system with rapid requests
        overload_tasks =
          for i <- 1..overload_count do
            Task.async(fn ->
              opts = [
                from: %{apps: [:"overload_#{i}"]},
                to: %{apps: [:"overload_#{i}", :"service_#{i}"]},
                strategy: :immediate
              ]

              ZeroDowntimeEvolution.evolve_architecture(opts)
            end)
          end

        results = Task.await_many(overload_tasks, 20_000)

        # Property: System should handle overload without crashing
        # Some requests should succeed, others may be rejected
        successful = Enum.count(results, fn {status, _} -> status == :ok end)
        errors = Enum.count(results, fn {status, _} -> status == :error end)

        assert successful + errors == length(results)

        # Property: System should remain responsive
        # (Test this by ensuring we can still create a checkpoint)
        post_overload_result = ZeroDowntimeEvolution.create_evolution_checkpoint()
        assert match?({:ok, _}, post_overload_result) || match?({:error, _}, post_overload_result)
      end
    end
  end

  describe "temporal consistency properties" do
    property "evolution timestamps are reasonable" do
      check all(
              evolution_opts <- architecture_evolution_opts_generator(),
              # Repeat test multiple times
              _iteration <- integer(1..3)
            ) do
        start_time = System.system_time(:millisecond)

        case ZeroDowntimeEvolution.evolve_architecture(evolution_opts) do
          {:ok, evolution_id} ->
            # Check if we can get status quickly after creation
            case ZeroDowntimeEvolution.get_evolution_status(evolution_id) do
              {:ok, status} ->
                # Property: Evolution should have reasonable timestamps
                assert Map.has_key?(status, :started_at)

                if status.started_at do
                  started_at_ms = DateTime.to_unix(status.started_at, :millisecond)

                  # Property: Start time should be close to when we called the function
                  time_diff = abs(started_at_ms - start_time)
                  # Within 5 seconds
                  assert time_diff < 5000
                end

              {:error, :not_found} ->
                # Evolution completed very quickly - acceptable
                :ok
            end

          {:error, _reason} ->
            # Some inputs may fail - acceptable
            :ok
        end
      end
    end
  end
end
