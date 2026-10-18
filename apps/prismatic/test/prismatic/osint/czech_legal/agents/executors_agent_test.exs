defmodule Prismatic.OSINT.CzechLegal.Agents.ExecutorsAgentTest do
  @moduledoc """
  GitLab #2094 (package E): `Clients.Executors` answers `{:error, :not_implemented}`.
  The agent must report that as a failed task ("not checked"), never as a result
  with zero proceedings. A client that answers (configured through the agent's
  `:client` option) is the positive control for the result path.

  These tests used to start the agent under other names while `execute_task/1`
  and `health_check/0` call the process registered as the module, so every call
  exited with `:noproc`; the module was tagged `:integration` and never ran in
  the default gate. The agent is now started under its module name and the
  tests are offline.
  """
  use ExUnit.Case, async: false

  alias Prismatic.OSINT.CzechLegal.Agents.ExecutorsAgent
  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher

  doctest ExecutorsAgent

  defmodule OneProceeding do
    @moduledoc false
    def search_debtor(_debtor) do
      {:ok,
       [
         %{
           case_number: "120 EX 1/24",
           debtor_name: "ACME s.r.o.",
           executor_name: "JUDr. Exekutor Smyšlený",
           amount_owed: 1_500,
           status: "active"
         }
       ]}
    end

    def health_check, do: {:ok, :healthy}
  end

  defmodule MixedAmounts do
    @moduledoc false
    def search_debtor(_debtor) do
      {:ok,
       [
         %{case_number: "120 EX 1/24", amount_owed: Decimal.new("1000.50"), status: "active"},
         %{case_number: "120 EX 2/24", amount_owed: 600, status: "active"}
       ]}
    end

    def health_check, do: {:ok, :healthy}
  end

  defmodule ConcludedWithoutDebt do
    @moduledoc false
    def search_debtor(_debtor) do
      {:ok, [%{case_number: "120 EX 3/24", amount_owed: Decimal.new(0), status: "concluded"}]}
    end

    def health_check, do: {:ok, :healthy}
  end

  @task %{investigation_id: nil, entity_id: "ACME s.r.o.", entity_type: :company}

  defp use_client(client) do
    previous = Application.fetch_env(:prismatic, ExecutorsAgent)
    Application.put_env(:prismatic, ExecutorsAgent, client: client)

    on_exit(fn ->
      case previous do
        {:ok, value} -> Application.put_env(:prismatic, ExecutorsAgent, value)
        :error -> Application.delete_env(:prismatic, ExecutorsAgent)
      end
    end)
  end

  describe "start_link/1" do
    test "starts the agent successfully" do
      pid = start_supervised!({ExecutorsAgent, name: :test_executors_agent})
      assert Process.alive?(pid)
    end
  end

  describe "with the production client (not implemented)" do
    setup do
      start_supervised!({ExecutorsAgent, name: ExecutorsAgent})
      :ok
    end

    test "a task fails with :not_implemented instead of reporting zero proceedings" do
      assert ExecutorsAgent.execute_task(@task) == {:error, :not_implemented}
    end

    test "search/1, used by the parallel coordinator, fails the same way" do
      assert ExecutorsAgent.search("25725882") == {:error, :not_implemented}
    end

    test "health is :unhealthy because the client cannot answer, with agent metadata" do
      assert {:ok, health} = ExecutorsAgent.health_check()
      assert health.status == :unhealthy
      assert health.client_status == :unhealthy
      assert health.agent_status == :healthy
      assert Map.has_key?(health, :tasks_processed)
      assert Map.has_key?(health, :last_task_at)
    end
  end

  describe "with a client that answers (positive control)" do
    setup do
      use_client(OneProceeding)
      start_supervised!({ExecutorsAgent, name: ExecutorsAgent})
      :ok
    end

    test "the proceedings the client returns are the proceedings the agent reports" do
      assert {:ok, %{source: :executors, data: data}} = ExecutorsAgent.execute_task(@task)

      assert [%{proceeding_number: "120 EX 1/24", status: "active", total_amount: 1_500}] =
               data.proceedings

      assert data.active_count == 1
      assert Decimal.equal?(data.total_debt, 1_500)
      assert %DateTime{} = data.retrieved_at
    end

    test "a Decimal amount followed by an integer is summed, not an ArithmeticError" do
      use_client(MixedAmounts)

      assert {:ok, %{data: %{total_debt: %Decimal{} = total}}} =
               ExecutorsAgent.execute_task(@task)

      assert Decimal.equal?(total, Decimal.new("1600.50"))
    end

    test "a task without an entity is rejected instead of crashing the agent" do
      assert ExecutorsAgent.execute_task(%{investigation_id: "test-456"}) ==
               {:error, :invalid_task}

      for bad <- [nil, "", 25_083_325] do
        assert ExecutorsAgent.execute_task(%{@task | entity_id: bad}) == {:error, :invalid_task}
      end

      assert {:ok, %{status: :healthy}} = ExecutorsAgent.health_check()
    end
  end

  describe "published confidence" do
    setup do
      if Process.whereis(Prismatic.MCP.Blackboard) == nil do
        start_supervised!(Prismatic.MCP.Blackboard)
      end

      start_supervised!({ExecutorsAgent, name: ExecutorsAgent})
      investigation_id = "executors_confidence_#{System.unique_integer([:positive])}"

      {:ok, _} =
        BlackboardPublisher.start_investigation(investigation_id, "x", agents: [:executors])

      on_exit(fn -> BlackboardPublisher.cleanup_investigation(investigation_id) end)
      {:ok, investigation_id: investigation_id}
    end

    defp published_confidence(investigation_id) do
      frame = BlackboardPublisher.investigation_frame(investigation_id)
      {:ok, %{value: entry}} = Prismatic.MCP.Blackboard.get(frame, "executors_agent_result")
      entry.confidence
    end

    # `data.total_debt > 0` compared a Decimal struct with an integer by term
    # order, which is always true, so a zero debt earned the debt bonus.
    test "a zero total debt earns no debt bonus", %{investigation_id: investigation_id} do
      use_client(ConcludedWithoutDebt)
      task = %{@task | investigation_id: investigation_id}

      assert {:ok, _} = ExecutorsAgent.execute_task(task)
      assert published_confidence(investigation_id) == 0.85
    end

    test "a positive total debt earns it", %{investigation_id: investigation_id} do
      use_client(OneProceeding)
      task = %{@task | investigation_id: investigation_id}

      assert {:ok, _} = ExecutorsAgent.execute_task(task)
      assert published_confidence(investigation_id) == 1.0
    end
  end

  describe "register_with_system/0" do
    test "generates unique agent ID" do
      {:ok, id1} = ExecutorsAgent.register_with_system()
      {:ok, id2} = ExecutorsAgent.register_with_system()

      assert is_binary(id1)
      assert is_binary(id2)
      assert id1 != id2
      assert String.starts_with?(id1, "executors_agent_")
    end
  end

  describe "telemetry" do
    setup do
      test = self()

      :telemetry.attach_many(
        "test-executors-agent-telemetry",
        [
          [:prismatic_osint, :agent, :task_started],
          [:prismatic_osint, :agent, :failed]
        ],
        fn event, measurements, metadata, _config ->
          send(test, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn -> :telemetry.detach("test-executors-agent-telemetry") end)
      start_supervised!({ExecutorsAgent, name: ExecutorsAgent})
      :ok
    end

    test "a task that cannot be answered emits :failed with the reason" do
      ExecutorsAgent.execute_task(@task)

      assert_receive {:telemetry_event, [:prismatic_osint, :agent, :task_started], _, _}
      assert_receive {:telemetry_event, [:prismatic_osint, :agent, :failed], _, metadata}
      assert metadata.error == :not_implemented
    end
  end
end
