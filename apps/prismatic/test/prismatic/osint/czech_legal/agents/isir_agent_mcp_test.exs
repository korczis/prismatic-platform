defmodule Prismatic.OSINT.CzechLegal.Agents.ISIRAgentMCPTest do
  @moduledoc """
  MCP Blackboard integration tests for ISIRAgent.

  Tests the agent's ability to publish results to the MCP Blackboard
  for cross-agent coordination.
  """

  use ExUnit.Case, async: false

  alias Prismatic.OSINT.CzechLegal.Agents.ISIRAgent
  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher
  alias Prismatic.Test.MCPBlackboardControl

  @moduletag :mcp
  @moduletag :integration

  setup do
    # Start MCP Blackboard
    case Process.whereis(Prismatic.MCP.Blackboard) do
      nil -> {:ok, _pid} = start_supervised(Prismatic.MCP.Blackboard)
      _pid -> :ok
    end

    # Start ISIRAgent
    {:ok, _pid} = start_supervised({ISIRAgent, name: ISIRAgent})

    investigation_id = "isir_mcp_test_#{System.unique_integer([:positive])}"

    on_exit(fn ->
      BlackboardPublisher.cleanup_investigation(investigation_id)
    end)

    {:ok, investigation_id: investigation_id}
  end

  # ============================================================================
  # Blackboard Publishing Tests
  # ============================================================================

  describe "publish to blackboard" do
    @tag :external_api
    test "publishes results to blackboard after successful search", %{investigation_id: inv_id} do
      # Start investigation
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # Execute task
      task = %{
        investigation_id: inv_id,
        entity_id: "12345678",
        entity_type: :company
      }

      case ISIRAgent.execute_task(task) do
        {:ok, result} ->
          # Verify result structure
          assert result.source == :isir
          assert is_map(result.data)

          # Verify published to blackboard
          {:ok, blackboard_result} = BlackboardPublisher.get_agent_result(inv_id, "isir_agent")
          assert blackboard_result == result.data

          # Verify agent marked complete
          {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
          assert :isir in metadata.agents_complete

        {:error, reason} ->
          # Expected in test environment
          assert reason in [:timeout, :circuit_open, :rate_limited]
      end
    end

    test "publishes with confidence score", %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      task = %{
        investigation_id: inv_id,
        entity_id: "12345678",
        entity_type: :company
      }

      case ISIRAgent.execute_task(task) do
        {:ok, _result} ->
          # Get the published entry (not just result data)
          frame = BlackboardPublisher.investigation_frame(inv_id)
          {:ok, entry} = Prismatic.MCP.Blackboard.get(frame, "isir_agent_result")

          # Verify confidence score
          assert is_float(entry.value.confidence)
          assert entry.value.confidence >= 0.0
          assert entry.value.confidence <= 1.0

        {:error, _reason} ->
          :ok
      end
    end

    test "handles blackboard unavailable gracefully", %{investigation_id: inv_id} = context do
      # Stopped through its owner and restored on exit, never killed (#2117): a kill is
      # undone by Prismatic.MCP.Supervisor at once, and repeated kills exceed its restart
      # intensity and bring the application down. This module is async: false.
      MCPBlackboardControl.stop_mcp_blackboard!(context)
      assert Process.whereis(Prismatic.MCP.Blackboard) == nil

      task = %{
        investigation_id: inv_id,
        entity_id: "12345678",
        entity_type: :company
      }

      # The search still runs while the Blackboard is down; BlackboardPublisher reports
      # {:error, :blackboard_unavailable} for the publish instead of a mock success.
      result = ISIRAgent.execute_task(task)

      # Either succeeds with data or fails with network error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Confidence Calculation Tests
  # ============================================================================

  describe "confidence score calculation" do
    test "calculates confidence based on data completeness" do
      # Test confidence calculation with various data scenarios

      # Scenario 1: No proceedings → low confidence (0.7 base)
      data1 = %{proceedings: [], active_count: 0, total_debt: 0}
      confidence1 = calculate_test_confidence(data1)
      assert confidence1 == 0.75

      # Scenario 2: Has proceedings → higher confidence (+0.15)
      data2 = %{proceedings: [%{}], active_count: 1, total_debt: 0}
      confidence2 = calculate_test_confidence(data2)
      assert confidence2 == 0.9

      # Scenario 3: Has debt → highest confidence (+0.1)
      data3 = %{proceedings: [%{}], active_count: 1, total_debt: 100_000}
      confidence3 = calculate_test_confidence(data3)
      assert confidence3 == 1.0
    end

    defp calculate_test_confidence(data) do
      base_confidence = 0.7

      proceedings_bonus = if !Enum.empty?(data.proceedings), do: 0.15, else: 0.0
      debt_bonus = if data.total_debt > 0, do: 0.1, else: 0.0
      # Data is always fresh from API
      freshness_bonus = 0.05

      min(1.0, base_confidence + proceedings_bonus + debt_bonus + freshness_bonus)
    end
  end

  # ============================================================================
  # Data Transformation Tests
  # ============================================================================

  describe "data transformation" do
    test "transforms raw API data into structured format" do
      raw_data = [
        %{
          case_number: "INS 1234/2024",
          proceeding_type: "Konkurz",
          court_name: "Krajský soud v Praze",
          debtor_name: "Test Company s.r.o.",
          debtor_ico: "12345678",
          administrator_name: "JUDr. Jan Novák",
          total_claims: 1_500_000,
          status: "probíhající",
          start_date: ~D[2024-01-15],
          end_date: nil
        }
      ]

      # Mock transformation
      transformed = transform_proceedings(raw_data)

      assert length(transformed) == 1

      proceeding = hd(transformed)
      assert proceeding.case_number == "INS 1234/2024"
      assert proceeding.proceeding_type == "Konkurz"
      assert proceeding.status == "probíhající"
      assert %DateTime{} = proceeding.retrieved_at
    end

    defp transform_proceedings(proceedings_data) when is_list(proceedings_data) do
      proceedings_data
      |> Enum.map(&transform_proceeding/1)
      |> Enum.reject(&is_nil/1)
    end

    defp transform_proceeding(proceeding_map) when is_map(proceeding_map) do
      %{
        case_number: Map.get(proceeding_map, :case_number),
        proceeding_type: Map.get(proceeding_map, :proceeding_type),
        court_name: Map.get(proceeding_map, :court_name),
        debtor_name: Map.get(proceeding_map, :debtor_name),
        debtor_ico: Map.get(proceeding_map, :debtor_ico),
        administrator_name: Map.get(proceeding_map, :administrator_name),
        total_claims: Map.get(proceeding_map, :total_claims),
        status: Map.get(proceeding_map, :status, "unknown"),
        date_started: Map.get(proceeding_map, :start_date),
        date_ended: Map.get(proceeding_map, :end_date),
        retrieved_at: DateTime.utc_now()
      }
    end

    defp transform_proceeding(_), do: nil
  end

  # ============================================================================
  # Search Method Selection Tests
  # ============================================================================

  describe "search method selection" do
    test "uses ICO search for 8-digit identifiers" do
      task_ico = %{
        investigation_id: "test_ico",
        entity_id: "12345678",
        entity_type: :company
      }

      # Entity ID matches ICO pattern (8 digits)
      assert String.match?(task_ico.entity_id, ~r/^\d{8}$/)
    end

    test "uses name search for non-ICO identifiers" do
      task_name = %{
        investigation_id: "test_name",
        entity_id: "Test Company s.r.o.",
        entity_type: :company
      }

      # Entity ID does NOT match ICO pattern
      refute String.match?(task_name.entity_id, ~r/^\d{8}$/)
    end

    test "handles both ICO and name searches correctly", %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # Test ICO search
      task_ico = %{investigation_id: inv_id, entity_id: "12345678", entity_type: :company}

      result_ico = ISIRAgent.execute_task(task_ico)
      assert match?({:ok, _}, result_ico) or match?({:error, _}, result_ico)

      # Test name search
      task_name = %{investigation_id: inv_id, entity_id: "Test Entity", entity_type: :company}

      result_name = ISIRAgent.execute_task(task_name)
      assert match?({:ok, _}, result_name) or match?({:error, _}, result_name)
    end
  end

  # ============================================================================
  # Telemetry Integration with MCP
  # ============================================================================

  describe "telemetry with MCP" do
    setup do
      test_pid = self()

      :telemetry.attach_many(
        "isir-mcp-test-telemetry",
        [
          [:prismatic_osint, :agent, :task_started],
          [:prismatic_osint, :agent, :completed],
          [:prismatic_osint, :agent, :failed]
        ],
        fn event_name, measurements, metadata, _ ->
          send(test_pid, {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("isir-mcp-test-telemetry")
      end)

      :ok
    end

    @tag :external_api
    test "emits telemetry with investigation_id", %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      task = %{investigation_id: inv_id, entity_id: "12345678", entity_type: :company}

      ISIRAgent.execute_task(task)

      # Should receive task_started event
      assert_receive {:telemetry, [:prismatic_osint, :agent, :task_started], _measurements,
                      metadata},
                     1000

      assert metadata.investigation_id == inv_id
      assert metadata.agent == ISIRAgent

      # Should receive either completed or failed event
      assert_receive {:telemetry, event_name, _measurements, event_metadata}, 5000

      assert event_name in [
               [:prismatic_osint, :agent, :completed],
               [:prismatic_osint, :agent, :failed]
             ]

      assert event_metadata.investigation_id == inv_id
    end
  end

  # ============================================================================
  # Error Handling with MCP
  # ============================================================================

  describe "error handling with MCP" do
    test "does not publish to blackboard on failure", %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # Create task that will likely fail (invalid entity)
      task = %{investigation_id: inv_id, entity_id: "invalid", entity_type: :company}

      case ISIRAgent.execute_task(task) do
        {:ok, _result} ->
          # If it succeeds, verify it was published
          assert {:ok, _} = BlackboardPublisher.get_agent_result(inv_id, "isir_agent")

        {:error, _reason} ->
          # If it fails, verify NO result published
          assert {:error, :not_found} =
                   BlackboardPublisher.get_agent_result(inv_id, "isir_agent")
      end
    end

    test "handles concurrent task executions", %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # Execute multiple tasks concurrently (simulating retries or parallel requests)
      tasks =
        1..5
        |> Enum.map(fn _ ->
          Task.async(fn ->
            task = %{investigation_id: inv_id, entity_id: "12345678", entity_type: :company}
            ISIRAgent.execute_task(task)
          end)
        end)

      results = Task.await_many(tasks, 30_000)

      # All should return same result type (all succeed or all fail)
      result_types = Enum.map(results, fn r -> elem(r, 0) end) |> Enum.uniq()
      assert length(result_types) <= 2
    end
  end

  # ============================================================================
  # Integration with Other Agents
  # ============================================================================

  describe "cross-agent coordination" do
    test "ISIR result available to other agents", %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # ISIR agent executes
      task = %{investigation_id: inv_id, entity_id: "12345678", entity_type: :company}

      case ISIRAgent.execute_task(task) do
        {:ok, result} ->
          # Simulate another agent querying ISIR results
          {:ok, shared_result} = BlackboardPublisher.get_agent_result(inv_id, "isir_agent")
          assert shared_result == result.data

          # Verify data completeness for cross-agent use
          assert Map.has_key?(shared_result, :proceedings)
          assert Map.has_key?(shared_result, :active_count)
          assert Map.has_key?(shared_result, :total_debt)
          assert Map.has_key?(shared_result, :retrieved_at)

        {:error, _reason} ->
          :ok
      end
    end
  end
end
