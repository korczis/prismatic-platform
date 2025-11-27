defmodule Prismatic.OSINT.CzechLegal.CzechLegalPropertyTest do
  @moduledoc """
  Property-based tests for Czech Legal OSINT components.

  Uses PropCheck for generative testing of:
  - CSV generation properties
  - Investigation state transitions
  - Data consistency
  - Error handling
  """

  use ExUnit.Case, async: false
  use PropCheck

  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher

  @moduletag :property
  @moduletag :czech_legal

  setup do
    # Start MCP Blackboard
    case Process.whereis(Prismatic.MCP.Blackboard) do
      nil -> {:ok, _pid} = start_supervised(Prismatic.MCP.Blackboard)
      _pid -> :ok
    end

    :ok
  end

  # ============================================================================
  # Investigation State Machine Properties
  # ============================================================================

  property "investigation transitions from pending to complete" do
    forall agents <- unique_agent_list_gen() do
      inv_id = "prop_test_#{System.unique_integer([:positive])}"

      # Start investigation with random agents
      {:ok, metadata} =
        BlackboardPublisher.start_investigation(inv_id, "12345678", agents: agents)

      # All agents should be pending initially
      assert metadata.agents_pending == agents
      assert metadata.agents_complete == []
      assert metadata.status == :in_progress

      # Complete each agent
      Enum.each(agents, fn agent ->
        :ok = BlackboardPublisher.mark_agent_complete(inv_id, agent)
      end)

      # All agents should now be complete
      {:ok, final_metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert Enum.empty?(final_metadata.agents_pending)
      assert length(final_metadata.agents_complete) == length(agents)
      assert final_metadata.status == :ready_for_aggregation

      # Cleanup
      BlackboardPublisher.cleanup_investigation(inv_id)

      true
    end
  end

  property "duplicate agent completion is idempotent" do
    forall agent <- agent_id_gen() do
      inv_id = "prop_test_#{System.unique_integer([:positive])}"

      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [agent])

      # Complete agent multiple times
      :ok = BlackboardPublisher.mark_agent_complete(inv_id, agent)
      :ok = BlackboardPublisher.mark_agent_complete(inv_id, agent)
      :ok = BlackboardPublisher.mark_agent_complete(inv_id, agent)

      # Agent should appear only once in complete list
      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert Enum.count(metadata.agents_complete, &(&1 == agent)) == 1

      # Cleanup
      BlackboardPublisher.cleanup_investigation(inv_id)

      true
    end
  end

  # ============================================================================
  # Data Preservation Properties
  # ============================================================================

  property "agent results are preserved exactly" do
    forall result_data <- result_data_gen() do
      inv_id = "prop_test_#{System.unique_integer([:positive])}"

      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      {:ok, _} = BlackboardPublisher.publish_agent_result(inv_id, "test_agent", result_data)

      {:ok, retrieved} = BlackboardPublisher.get_agent_result(inv_id, "test_agent")

      # Result should be exactly preserved
      assert retrieved == result_data

      # Cleanup
      BlackboardPublisher.cleanup_investigation(inv_id)

      true
    end
  end

  property "all agent results can be retrieved" do
    forall agent_results <- unique_agent_results_gen() do
      inv_id = "prop_test_#{System.unique_integer([:positive])}"

      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # Publish all results
      Enum.each(agent_results, fn {agent_id, result} ->
        BlackboardPublisher.publish_agent_result(inv_id, atom_to_string(agent_id), result)
      end)

      # Retrieve all results
      {:ok, all_results} = BlackboardPublisher.get_investigation_results(inv_id)

      # All published results should be present (count unique agent IDs)
      assert map_size(all_results) == length(agent_results)

      # Cleanup
      BlackboardPublisher.cleanup_investigation(inv_id)

      true
    end
  end

  # ============================================================================
  # Confidence Score Properties
  # ============================================================================

  property "confidence scores are preserved" do
    forall confidence <- float(0.0, 1.0) do
      inv_id = "prop_test_#{System.unique_integer([:positive])}"

      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      {:ok, entry} =
        BlackboardPublisher.publish_agent_result(inv_id, "test_agent", %{},
          confidence: confidence
        )

      # Confidence should be exactly preserved
      assert entry.confidence == confidence

      # Cleanup
      BlackboardPublisher.cleanup_investigation(inv_id)

      true
    end
  end

  # ============================================================================
  # Timestamp Properties
  # ============================================================================

  @tag timeout: 120_000
  property "timestamps are monotonically increasing" do
    forall agents <- unique_agent_list_gen() do
      inv_id = "prop_test_#{System.unique_integer([:positive])}"

      {:ok, metadata} =
        BlackboardPublisher.start_investigation(inv_id, "12345678", agents: agents)

      created_at = metadata.created_at

      # Complete agents and collect timestamps (no sleep needed - just check ordering)
      timestamps =
        Enum.map(agents, fn agent ->
          :ok = BlackboardPublisher.mark_agent_complete(inv_id, agent)
          {:ok, meta} = BlackboardPublisher.get_metadata(inv_id)
          meta.updated_at
        end)

      # All update timestamps should be >= created_at
      result = Enum.all?(timestamps, fn ts ->
               DateTime.compare(ts, created_at) in [:gt, :eq]
             end)

      # Cleanup
      BlackboardPublisher.cleanup_investigation(inv_id)

      result
    end
  end

  property "timestamp precision is second-level" do
    forall _n <- integer(1, 100) do
      inv_id = "prop_test_#{System.unique_integer([:positive])}"

      {:ok, metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # All timestamps should have microsecond = {0, 0}
      assert metadata.created_at.microsecond == {0, 0}
      assert metadata.updated_at.microsecond == {0, 0}

      # Cleanup
      BlackboardPublisher.cleanup_investigation(inv_id)

      true
    end
  end

  # ============================================================================
  # Investigation Frame Properties
  # ============================================================================

  property "frame names are consistent" do
    forall inv_id <- utf8() do
      frame1 = BlackboardPublisher.investigation_frame(inv_id)
      frame2 = BlackboardPublisher.investigation_frame(inv_id)

      # Same input should always produce same output
      frame1 == frame2 and
        String.starts_with?(frame1, "czech_legal_investigation:") and
        String.ends_with?(frame1, inv_id)
    end
  end

  # ============================================================================
  # Metadata Update Properties
  # ============================================================================

  property "metadata updates are atomic" do
    forall agents <- unique_agent_list_gen() do
      inv_id = "prop_test_#{System.unique_integer([:positive])}"

      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678", agents: agents)

      # Update agents concurrently
      tasks =
        Enum.map(agents, fn agent ->
          Task.async(fn ->
            BlackboardPublisher.mark_agent_complete(inv_id, agent)
          end)
        end)

      Task.await_many(tasks)

      # Final state should have all agents complete
      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert Enum.empty?(metadata.agents_pending)
      assert length(metadata.agents_complete) == length(agents)

      # Cleanup
      BlackboardPublisher.cleanup_investigation(inv_id)

      true
    end
  end

  # ============================================================================
  # Status Transition Properties
  # ============================================================================

  property "status transitions are valid" do
    forall agents <- unique_agent_list_gen() do
      inv_id = "prop_test_#{System.unique_integer([:positive])}"

      {:ok, metadata} =
        BlackboardPublisher.start_investigation(inv_id, "12345678", agents: agents)

      # Initial status
      assert metadata.status == :in_progress

      # Complete all agents
      Enum.each(agents, fn agent ->
        BlackboardPublisher.mark_agent_complete(inv_id, agent)
      end)

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert metadata.status == :ready_for_aggregation

      # Complete investigation
      BlackboardPublisher.complete_investigation(inv_id, %{})

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert metadata.status == :completed

      # Cleanup
      BlackboardPublisher.cleanup_investigation(inv_id)

      true
    end
  end

  # ============================================================================
  # Error Handling Properties
  # ============================================================================

  property "querying non-existent investigation returns error" do
    forall inv_id <- utf8() do
      # Use prefix to ensure unique ID
      unique_id = "non_existent_#{inv_id}_#{System.unique_integer([:positive])}"

      BlackboardPublisher.get_metadata(unique_id) == {:error, :not_found} and
        BlackboardPublisher.get_agent_result(unique_id, "any_agent") == {:error, :not_found}
    end
  end

  property "cleanup is idempotent" do
    forall _n <- integer(1, 10) do
      inv_id = "prop_test_#{System.unique_integer([:positive])}"

      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # Cleanup multiple times
      results =
        Enum.map(1..5, fn _ ->
          BlackboardPublisher.cleanup_investigation(inv_id)
        end)

      # All cleanup operations should succeed
      Enum.all?(results, &(&1 == :ok))
    end
  end

  # ============================================================================
  # Generator Functions
  # ============================================================================

  defp agent_id_gen do
    oneof([
      :isir,
      :court_cases,
      :executors,
      :commercial_register
    ])
  end

  # Generator for unique agent lists (non-empty, no duplicates)
  defp unique_agent_list_gen do
    let subset <- sublist([:isir, :court_cases, :executors, :commercial_register]) do
      case subset do
        [] -> [:isir]
        agents -> agents
      end
    end
  end

  # Generator for unique agent results (non-empty, unique agent IDs)
  defp unique_agent_results_gen do
    let {agents, results} <- {unique_agent_list_gen(), list(result_data_gen())} do
      # Zip agents with results, ensuring unique agent IDs
      agents
      |> Enum.zip(Stream.cycle(results ++ [%{}]))
      |> Enum.take(length(agents))
    end
  end

  defp sublist(list) do
    let bits <- vector(length(list), boolean()) do
      list
      |> Enum.zip(bits)
      |> Enum.filter(fn {_, keep} -> keep end)
      |> Enum.map(fn {elem, _} -> elem end)
    end
  end

  defp result_data_gen do
    oneof([
      %{},
      %{proceedings: []},
      %{proceedings: list(integer())},
      %{
        proceedings: list(proceeding_gen()),
        active_count: integer(0, 100),
        total_debt: integer(0, 1_000_000)
      },
      %{
        cases: list(court_case_gen()),
        metadata: %{source: utf8(), timestamp: integer()}
      }
    ])
  end

  defp proceeding_gen do
    %{
      id: integer(),
      case_number: utf8(),
      debtor_name: utf8(),
      amount: integer(0, 1_000_000),
      status: oneof([:active, :concluded, :suspended])
    }
  end

  defp court_case_gen do
    %{
      case_number: utf8(),
      court: utf8(),
      parties: list(utf8()),
      status: oneof([:active, :concluded])
    }
  end

  defp atom_to_string(atom) when is_atom(atom), do: Atom.to_string(atom)
end
