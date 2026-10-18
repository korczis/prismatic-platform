defmodule Prismatic.OSINT.CzechLegal.Agents.CourtCasesAgentTest do
  @moduledoc """
  GitLab #2094 (package E): `Clients.CourtCases` answers `{:error, :not_implemented}`.
  The agent must report that as a failed task ("not checked"), never as a result
  with zero cases. A client that answers (configured through the agent's `:client`
  option) is the positive control for the result path.
  """
  use ExUnit.Case, async: false

  alias Prismatic.OSINT.CzechLegal.Agents.CourtCasesAgent

  doctest CourtCasesAgent

  defmodule OneCivilCase do
    @moduledoc false
    def search_civil(_party),
      do: {:ok, [%{case_number: "5 C 1/2024", court: "Okresní soud v Kladně", status: "pending"}]}

    def search_criminal(_party), do: {:ok, []}
    def search_administrative(_party), do: {:ok, []}
    def health_check, do: {:ok, :healthy}
  end

  defmodule CriminalSearchUnreadable do
    @moduledoc false
    def search_civil(_party), do: {:ok, []}
    def search_criminal(_party), do: {:error, {:parse_error, :no_result_container}}
    def search_administrative(_party), do: {:ok, []}
    def health_check, do: {:ok, :healthy}
  end

  @task %{investigation_id: nil, entity_id: "ACME s.r.o.", entity_type: :company}

  defp use_client(client) do
    previous = Application.fetch_env(:prismatic, CourtCasesAgent)
    Application.put_env(:prismatic, CourtCasesAgent, client: client)

    on_exit(fn ->
      case previous do
        {:ok, value} -> Application.put_env(:prismatic, CourtCasesAgent, value)
        :error -> Application.delete_env(:prismatic, CourtCasesAgent)
      end
    end)
  end

  setup do
    start_supervised!({CourtCasesAgent, name: CourtCasesAgent})
    :ok
  end

  describe "with the production client (not implemented)" do
    test "a task fails with :not_implemented instead of reporting zero cases" do
      assert CourtCasesAgent.execute_task(@task) == {:error, :not_implemented}
    end

    test "search/2, used by the parallel coordinator, fails the same way" do
      assert CourtCasesAgent.search("25725882", "ACME s.r.o.") == {:error, :not_implemented}
    end

    test "health is :unhealthy because the client cannot answer" do
      assert {:ok, %{status: :unhealthy, client_status: :unhealthy}} =
               CourtCasesAgent.health_check()
    end
  end

  describe "with a client that answers (positive control)" do
    test "the cases the client returns are the cases the agent reports" do
      use_client(OneCivilCase)

      assert {:ok, %{source: :court_cases, data: data}} = CourtCasesAgent.execute_task(@task)
      assert data.total_cases == 1
      assert [%{case_number: "5 C 1/2024", case_type: :civil, status: "active"}] = data.civil
      assert data.criminal == []
      assert data.administrative == []
    end

    test "one unreadable search fails the whole task, not just that part" do
      use_client(CriminalSearchUnreadable)

      assert CourtCasesAgent.execute_task(@task) ==
               {:error, {:parse_error, :no_result_container}}
    end

    test "a task without an entity is rejected instead of crashing the agent" do
      use_client(OneCivilCase)

      assert CourtCasesAgent.execute_task(%{investigation_id: nil}) ==
               {:error, :invalid_task}

      for bad <- [nil, "", 25_083_325] do
        assert CourtCasesAgent.execute_task(%{@task | entity_id: bad}) == {:error, :invalid_task}
      end

      assert {:ok, %{status: :healthy}} = CourtCasesAgent.health_check()
    end
  end
end
