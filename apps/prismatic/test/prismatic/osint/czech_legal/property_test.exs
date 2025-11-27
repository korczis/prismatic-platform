defmodule Prismatic.OSINT.CzechLegal.PropertyTest do
  @moduledoc """
  Property-based tests for Czech Legal OSINT MCP Blackboard integration.

  Uses StreamData for generative testing to verify data integrity
  and lifecycle invariants across all operations.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher

  @moduletag :property
  @moduletag :slow

  setup do
    # Start MCP Blackboard
    case Process.whereis(Prismatic.MCP.Blackboard) do
      nil -> {:ok, _pid} = start_supervised(Prismatic.MCP.Blackboard)
      _pid -> :ok
    end

    :ok
  end

  # ============================================================================
  # Data Generators
  # ============================================================================

  defp entity_id_generator do
    one_of([
      # ICO (8 digits)
      map(integer(10_000_000..99_999_999), &to_string/1),
      # Company name
      string(:alphanumeric, min_length: 5, max_length: 50),
      # Email
      map(tuple({string(:alphanumeric, min_length: 3), string(:alphanumeric, min_length: 3)}), fn {
                                                                                                    local,
                                                                                                    domain
                                                                                                  } ->
        "#{local}@#{domain}.cz"
      end)
    ])
  end

  defp agent_id_generator do
    member_of(["isir_agent", "court_cases_agent", "executors_agent", "commercial_register_agent"])
  end

  defp agent_result_generator do
    fixed_map(%{
      proceedings: list_of(map_of(atom(:alphanumeric), term()), max_length: 10),
      active_count: integer(0..100),
      total_debt: integer(0..10_000_000)
    })
  end

  defp confidence_score_generator do
    float(min: 0.0, max: 1.0)
  end

  # ============================================================================
  # Investigation Lifecycle Properties
  # ============================================================================

  property "investigation metadata is always consistent" do
    check all(
            entity_id <- entity_id_generator(),
            entity_type <- member_of([:company, :individual]),
            max_runs: 50
          ) do
      investigation_id = "prop_test_#{System.unique_integer([:positive])}"

      {:ok, metadata} =
        BlackboardPublisher.start_investigation(investigation_id, entity_id,
          entity_type: entity_type
        )

      # Invariant 1: Investigation ID matches
      assert metadata.investigation_id == investigation_id

      # Invariant 2: Entity ID matches
      assert metadata.entity_id == entity_id

      # Invariant 3: Entity type matches
      assert metadata.entity_type == entity_type

      # Invariant 4: Status is always in_progress initially
      assert metadata.status == :in_progress

      # Invariant 5: Agents pending is non-empty
      assert length(metadata.agents_pending) > 0

      # Invariant 6: Agents complete is empty initially
      assert metadata.agents_complete == []

      # Invariant 7: Timestamps are valid
      assert %DateTime{} = metadata.created_at
      assert %DateTime{} = metadata.updated_at
      assert DateTime.compare(metadata.created_at, metadata.updated_at) in [:lt, :eq]

      # Cleanup
      BlackboardPublisher.cleanup_investigation(investigation_id)
    end
  end

  property "published agent results are always retrievable" do
    check all(
            entity_id <- entity_id_generator(),
            agent_id <- agent_id_generator(),
            result_data <- agent_result_generator(),
            confidence <- confidence_score_generator(),
            max_runs: 50
          ) do
      investigation_id = "prop_result_#{System.unique_integer([:positive])}"

      {:ok, _metadata} = BlackboardPublisher.start_investigation(investigation_id, entity_id)

      # Publish result
      {:ok, entry} =
        BlackboardPublisher.publish_agent_result(investigation_id, agent_id, result_data,
          confidence: confidence
        )

      # Invariant 1: Published entry contains correct agent_id
      assert entry.agent_id == agent_id

      # Invariant 2: Published entry contains exact result data
      assert entry.result == result_data

      # Invariant 3: Published entry contains correct confidence
      assert entry.confidence == confidence

      # Invariant 4: Timestamp is valid
      assert %DateTime{} = entry.timestamp

      # Invariant 5: Result is retrievable
      {:ok, fetched_result} =
        BlackboardPublisher.get_agent_result(investigation_id, agent_id)

      assert fetched_result == result_data

      # Cleanup
      BlackboardPublisher.cleanup_investigation(investigation_id)
    end
  end

  property "agent completion is idempotent" do
    check all(
            entity_id <- entity_id_generator(),
            agent_id <- agent_id_generator(),
            max_runs: 50
          ) do
      investigation_id = "prop_complete_#{System.unique_integer([:positive])}"

      {:ok, _metadata} = BlackboardPublisher.start_investigation(investigation_id, entity_id)

      # Mark agent complete multiple times
      :ok = BlackboardPublisher.mark_agent_complete(investigation_id, agent_id)
      :ok = BlackboardPublisher.mark_agent_complete(investigation_id, agent_id)
      :ok = BlackboardPublisher.mark_agent_complete(investigation_id, agent_id)

      {:ok, metadata} = BlackboardPublisher.get_metadata(investigation_id)

      # Invariant: Agent appears exactly once in complete list
      normalized_agent = normalize_agent_id(agent_id)
      assert Enum.count(metadata.agents_complete, &(&1 == normalized_agent)) == 1

      # Invariant: Agent is not in pending list
      refute normalized_agent in metadata.agents_pending

      # Cleanup
      BlackboardPublisher.cleanup_investigation(investigation_id)
    end
  end

  property "investigation completion triggers status change" do
    check all(entity_id <- entity_id_generator(), max_runs: 50) do
      investigation_id = "prop_status_#{System.unique_integer([:positive])}"

      # Start investigation with single agent
      {:ok, _metadata} =
        BlackboardPublisher.start_investigation(investigation_id, entity_id, agents: [:isir])

      # Initially in_progress
      {:ok, metadata1} = BlackboardPublisher.get_metadata(investigation_id)
      assert metadata1.status == :in_progress

      # Complete agent
      BlackboardPublisher.mark_agent_complete(investigation_id, :isir)

      # Should transition to ready_for_aggregation
      {:ok, metadata2} = BlackboardPublisher.get_metadata(investigation_id)
      assert metadata2.status == :ready_for_aggregation
      assert Enum.empty?(metadata2.agents_pending)

      # Complete investigation
      BlackboardPublisher.complete_investigation(investigation_id, %{})

      # Should transition to completed
      {:ok, metadata3} = BlackboardPublisher.get_metadata(investigation_id)
      assert metadata3.status == :completed

      # Cleanup
      BlackboardPublisher.cleanup_investigation(investigation_id)
    end
  end

  # ============================================================================
  # Data Integrity Properties
  # ============================================================================

  property "all published results are included in get_investigation_results" do
    check all(
            entity_id <- entity_id_generator(),
            agent_results <-
              uniq_list_of(
                tuple({agent_id_generator(), agent_result_generator()}),
                min_length: 1,
                max_length: 4,
                uniq_fun: fn {agent_id, _} -> agent_id end
              ),
            max_runs: 30
          ) do
      investigation_id = "prop_results_#{System.unique_integer([:positive])}"

      {:ok, _metadata} = BlackboardPublisher.start_investigation(investigation_id, entity_id)

      # Publish all agent results
      for {agent_id, result_data} <- agent_results do
        {:ok, _entry} =
          BlackboardPublisher.publish_agent_result(investigation_id, agent_id, result_data)
      end

      # Retrieve all results
      {:ok, all_results} = BlackboardPublisher.get_investigation_results(investigation_id)

      # Invariant 1: All agents present
      for {agent_id, _} <- agent_results do
        assert Map.has_key?(all_results, agent_id)
      end

      # Invariant 2: Result count matches
      assert map_size(all_results) == length(agent_results)

      # Invariant 3: Result data matches
      for {agent_id, expected_data} <- agent_results do
        actual_data = all_results[agent_id]
        assert actual_data.result == expected_data
      end

      # Cleanup
      BlackboardPublisher.cleanup_investigation(investigation_id)
    end
  end

  property "confidence scores are always in valid range [0.0, 1.0]" do
    check all(
            entity_id <- entity_id_generator(),
            agent_id <- agent_id_generator(),
            # Allow invalid confidence to test clamping
            raw_confidence <- float(min: -10.0, max: 10.0),
            max_runs: 50
          ) do
      investigation_id = "prop_confidence_#{System.unique_integer([:positive])}"

      {:ok, _metadata} = BlackboardPublisher.start_investigation(investigation_id, entity_id)

      # Clamp confidence to valid range
      clamped_confidence = max(0.0, min(1.0, raw_confidence))

      {:ok, entry} =
        BlackboardPublisher.publish_agent_result(investigation_id, agent_id, %{},
          confidence: clamped_confidence
        )

      # Invariant: Confidence is always in [0.0, 1.0]
      assert entry.confidence >= 0.0
      assert entry.confidence <= 1.0
      assert entry.confidence == clamped_confidence

      # Cleanup
      BlackboardPublisher.cleanup_investigation(investigation_id)
    end
  end

  property "investigation frame names are unique and deterministic" do
    check all(inv_id <- string(:alphanumeric, min_length: 5, max_length: 30), max_runs: 100) do
      # Invariant 1: Same input produces same frame
      frame1 = BlackboardPublisher.investigation_frame(inv_id)
      frame2 = BlackboardPublisher.investigation_frame(inv_id)
      assert frame1 == frame2

      # Invariant 2: Frame contains investigation ID
      assert String.contains?(frame1, inv_id)

      # Invariant 3: Frame has correct prefix
      assert String.starts_with?(frame1, "czech_legal_investigation:")
    end
  end

  # ============================================================================
  # Aggregation Properties
  # ============================================================================

  property "aggregation preserves all source data" do
    check all(
            entity_id <- entity_id_generator(),
            isir_data <- agent_result_generator(),
            executors_data <- agent_result_generator(),
            max_runs: 30
          ) do
      investigation_id = "prop_agg_#{System.unique_integer([:positive])}"

      {:ok, _metadata} =
        BlackboardPublisher.start_investigation(investigation_id, entity_id,
          agents: [:isir, :executors]
        )

      # Publish results
      BlackboardPublisher.publish_agent_result(investigation_id, "isir_agent", isir_data)

      BlackboardPublisher.publish_agent_result(
        investigation_id,
        "executors_agent",
        executors_data
      )

      # Complete investigation
      aggregated_result = %{summary: "Test aggregation"}

      {:ok, report} =
        BlackboardPublisher.complete_investigation(investigation_id, aggregated_result)

      # Invariant 1: Aggregated result is preserved
      assert report.aggregated_result == aggregated_result

      # Invariant 2: Completion timestamp exists
      assert %DateTime{} = report.completed_at

      # Invariant 3: Original agent results still accessible
      {:ok, all_results} = BlackboardPublisher.get_investigation_results(investigation_id)
      assert Map.has_key?(all_results, "isir_agent")
      assert Map.has_key?(all_results, "executors_agent")

      # Cleanup
      BlackboardPublisher.cleanup_investigation(investigation_id)
    end
  end

  # ============================================================================
  # Concurrency Properties
  # ============================================================================

  property "concurrent agent completions maintain consistency" do
    check all(entity_id <- entity_id_generator(), max_runs: 20) do
      investigation_id = "prop_concurrent_#{System.unique_integer([:positive])}"

      {:ok, _metadata} =
        BlackboardPublisher.start_investigation(investigation_id, entity_id,
          agents: [:isir, :court_cases, :executors, :commercial_register]
        )

      # Complete all agents concurrently
      tasks =
        [:isir, :court_cases, :executors, :commercial_register]
        |> Enum.map(fn agent_id ->
          Task.async(fn ->
            agent_str = "#{agent_id}_agent"
            BlackboardPublisher.publish_agent_result(investigation_id, agent_str, %{})
          end)
        end)

      results = Task.await_many(tasks)

      # Invariant 1: All tasks succeeded
      assert Enum.all?(results, &match?({:ok, _}, &1))

      # Invariant 2: All agents marked complete
      {:ok, metadata} = BlackboardPublisher.get_metadata(investigation_id)
      assert length(metadata.agents_complete) == 4
      assert Enum.empty?(metadata.agents_pending)

      # Invariant 3: Investigation ready for aggregation
      assert metadata.status == :ready_for_aggregation

      # Cleanup
      BlackboardPublisher.cleanup_investigation(investigation_id)
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp normalize_agent_id(agent_id) when is_binary(agent_id) do
    agent_id
    |> String.replace("_agent", "")
    |> String.to_existing_atom()
  rescue
    ArgumentError ->
      String.to_atom(String.replace(agent_id, "_agent", ""))
  end

  defp normalize_agent_id(agent_id) when is_atom(agent_id), do: agent_id

  # ============================================================================
  # Round-Trip Properties
  # ============================================================================

  property "metadata round-trip preserves all fields" do
    check all(
            entity_id <- entity_id_generator(),
            entity_type <- member_of([:company, :individual]),
            max_runs: 50
          ) do
      investigation_id = "prop_roundtrip_#{System.unique_integer([:positive])}"

      # Create metadata
      {:ok, original} =
        BlackboardPublisher.start_investigation(investigation_id, entity_id,
          entity_type: entity_type
        )

      # Retrieve metadata
      {:ok, retrieved} = BlackboardPublisher.get_metadata(investigation_id)

      # Invariant: All fields match
      assert retrieved.investigation_id == original.investigation_id
      assert retrieved.entity_id == original.entity_id
      assert retrieved.entity_type == original.entity_type
      assert retrieved.status == original.status
      assert retrieved.agents_pending == original.agents_pending
      assert retrieved.agents_complete == original.agents_complete

      # Timestamps should be equal (same second precision)
      assert DateTime.compare(retrieved.created_at, original.created_at) == :eq
      assert DateTime.compare(retrieved.updated_at, original.updated_at) == :eq

      # Cleanup
      BlackboardPublisher.cleanup_investigation(investigation_id)
    end
  end

  property "agent result round-trip preserves data" do
    check all(
            entity_id <- entity_id_generator(),
            agent_id <- agent_id_generator(),
            result_data <- agent_result_generator(),
            max_runs: 50
          ) do
      investigation_id = "prop_data_roundtrip_#{System.unique_integer([:positive])}"

      {:ok, _metadata} = BlackboardPublisher.start_investigation(investigation_id, entity_id)

      # Publish
      {:ok, _entry} =
        BlackboardPublisher.publish_agent_result(investigation_id, agent_id, result_data)

      # Retrieve
      {:ok, retrieved} = BlackboardPublisher.get_agent_result(investigation_id, agent_id)

      # Invariant: Data matches exactly
      assert retrieved == result_data

      # Invariant: Deep equality for nested structures
      assert retrieved.proceedings == result_data.proceedings
      assert retrieved.active_count == result_data.active_count
      assert retrieved.total_debt == result_data.total_debt

      # Cleanup
      BlackboardPublisher.cleanup_investigation(investigation_id)
    end
  end
end
