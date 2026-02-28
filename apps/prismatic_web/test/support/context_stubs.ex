defmodule PrismaticWeb.Test.ContextStubs do
  @moduledoc """
  Stub implementations of context modules for auto-generated tests.

  These stubs provide minimal implementations that prevent UndefinedFunctionError
  while allowing tests to run without requiring full context setup.
  """

  defmodule AgentRegistry do
    @moduledoc "Stub for PrismaticWeb.Contexts.AgentRegistry"

    def get_agent_stats do
      %{
        by_status: %{
          "ACTIVE" => 10,
          "INACTIVE" => 2,
          "OFFLINE" => 1
        },
        total: 13
      }
    end

    def list_agents(_opts \\ []) do
      [
        %{id: "agent_1", name: "Test Agent", status: "ACTIVE"},
        %{id: "agent_2", name: "Test Agent 2", status: "ACTIVE"}
      ]
    end
  end

  defmodule Osint do
    @moduledoc "Stub for PrismaticWeb.Contexts.Osint"

    def get_system_stats do
      %{
        total_reports: 42,
        active_investigations: 5,
        completed_investigations: 37
      }
    end

    def list_reports(_opts \\ []) do
      [
        %{id: "report_1", title: "Test Report", status: "completed"},
        %{id: "report_2", title: "Test Report 2", status: "active"}
      ]
    end
  end

  defmodule FraudInvestigation do
    @moduledoc "Stub for PrismaticWeb.Contexts.FraudInvestigation"

    def list_investigations(_opts \\ []) do
      [
        %{id: "fraud_1", target: "test@example.com", status: "active"}
      ]
    end

    def create_investigation(_attrs) do
      {:ok, %{id: "fraud_#{System.unique_integer([:positive])}", status: "created"}}
    end
  end

  defmodule InvestigationPlatform do
    @moduledoc "Stub for PrismaticWeb.Contexts.InvestigationPlatform"

    def get_platform_stats do
      %{
        total_cases: 25,
        active_cases: 8,
        solved_cases: 17
      }
    end

    def list_cases(_opts \\ []) do
      [
        %{id: "case_1", title: "Test Case", status: "active"}
      ]
    end
  end
end
