defmodule Credo.Check.Prismatic.AgentBehaviourComplianceTest do
  use Credo.Test.Case

  alias Credo.Check.Prismatic.AgentBehaviourCompliance

  @moduletag :prismatic_checks

  describe "agent behaviour compliance" do
    test "reports issue for agent module without behaviour" do
      source = """
      defmodule MyApp.Agents.DataAgent do
        def process(data) do
          {:ok, data}
        end
      end
      """

      issues = execute_check(source, AgentBehaviourCompliance)
      assert length(issues) == 1
      assert hd(issues).message =~ "missing @behaviour"
    end

    test "accepts agent with proper behaviour implementation" do
      source = """
      defmodule MyApp.Agents.DataAgent do
        @behaviour PrismaticAgents.Coordination.AgentBehaviour

        @impl true
        def capabilities do
          [:data_processing, :analysis]
        end

        @impl true
        def execute(task, context) do
          {:ok, process(task, context)}
        end
      end
      """

      issues = execute_check(source, AgentBehaviourCompliance)
      assert issues == []
    end

    test "ignores test modules" do
      source = """
      defmodule MyApp.Agents.DataAgentTest do
        use ExUnit.Case

        test "processes data" do
          assert {:ok, _} = DataAgent.process(%{})
        end
      end
      """

      issues =
        execute_check(source, AgentBehaviourCompliance, [], "test/agents/data_agent_test.exs")

      assert issues == []
    end

    test "ignores mock modules" do
      source = """
      defmodule MyApp.Agents.MockAgent do
        def process(data), do: {:ok, data}
      end
      """

      issues = execute_check(source, AgentBehaviourCompliance, [], "lib/agents/mock_agent.ex")
      assert issues == []
    end

    test "ignores behaviour definition modules" do
      source = """
      defmodule MyApp.Agents.AgentBehaviour do
        @callback execute(term(), term()) :: {:ok, term()} | {:error, term()}
      end
      """

      issues =
        execute_check(source, AgentBehaviourCompliance, [], "lib/agents/agent_behaviour.ex")

      assert issues == []
    end

    test "ignores non-agent modules" do
      source = """
      defmodule MyApp.Users do
        def list_users do
          []
        end
      end
      """

      issues = execute_check(source, AgentBehaviourCompliance, [], "lib/users.ex")
      assert issues == []
    end
  end

  defp execute_check(source, check, params \\ [], filename \\ "lib/agents/data_agent.ex") do
    source
    |> to_source_file(filename)
    |> check.run(params)
  end
end
