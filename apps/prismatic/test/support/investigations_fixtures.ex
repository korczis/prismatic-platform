defmodule Prismatic.InvestigationsFixtures do
  @moduledoc """
  Test fixtures for Investigations domain.

  Provides factory functions for creating test cases, runs, IR results, and reports.
  """

  alias Prismatic.Investigations

  # Convenience aliases for shorter function names
  def case_fixture(attrs \\ %{}), do: investigation_case_fixture(attrs)
  def run_fixture(case_record, attrs \\ %{}), do: epistemic_run_fixture(case_record, attrs)

  def result_fixture(run, agent_id \\ "default-agent", attrs \\ %{}),
    do: ir_result_fixture(run, agent_id, attrs)

  def report_fixture(run, attrs \\ %{}), do: epistemic_report_fixture(run, attrs)

  @doc """
  Generate a unique test case.

  ## Options
    * `:identifier` - Target identifier (default: random email)
    * `:identifier_type` - Type of identifier (default: :email)
    * `:priority` - Priority level (default: :normal)
    * `:status` - Case status (default: :initialized)

  ## Examples

      iex> case = investigation_case_fixture()
      iex> case.identifier_type
      :email

      iex> case = investigation_case_fixture(%{identifier: "12345678", identifier_type: :ico})
      iex> case.identifier_type
      :ico
  """
  @spec investigation_case_fixture(map()) :: Prismatic.Investigations.Case.t()
  def investigation_case_fixture(attrs \\ %{}) do
    default_attrs = %{
      identifier:
        Map.get(attrs, :identifier, "test_#{System.unique_integer([:positive])}@example.com"),
      identifier_type: Map.get(attrs, :identifier_type, :email),
      priority: Map.get(attrs, :priority, :normal),
      status: Map.get(attrs, :status, :initialized),
      metadata: %{test: true}
    }

    merged_attrs = Map.merge(default_attrs, attrs)

    {:ok, case_record} = Investigations.create_case(merged_attrs)
    case_record
  end

  @doc """
  Generate a test epistemic run for a case.

  ## Examples

      iex> case = investigation_case_fixture()
      iex> run = epistemic_run_fixture(case)
      iex> run.status
      :pending
  """
  @spec epistemic_run_fixture(Prismatic.Investigations.Case.t(), map()) ::
          Prismatic.Investigations.EpistemicRun.t()
  def epistemic_run_fixture(case_record, attrs \\ %{}) do
    default_attrs = %{
      status: :pending
    }

    merged_attrs =
      default_attrs
      |> Map.merge(attrs)
      |> Map.put(:case_id, case_record.id)

    {:ok, run} =
      %Prismatic.Investigations.EpistemicRun{}
      |> Prismatic.Investigations.EpistemicRun.changeset(merged_attrs)
      |> Prismatic.Repo.insert()

    run
  end

  @doc """
  Generate a test IR result for a run.

  ## Examples

      iex> case = investigation_case_fixture()
      iex> run = epistemic_run_fixture(case)
      iex> result = ir_result_fixture(run, "osint-1")
      iex> result.agent_id
      "osint-1"
  """
  @spec ir_result_fixture(Prismatic.Investigations.EpistemicRun.t(), String.t(), map()) ::
          Prismatic.Investigations.IRResult.t()
  def ir_result_fixture(run, agent_id, attrs \\ %{}) do
    default_attrs = %{
      agent_id: agent_id,
      result_type: :osint_data,
      osint_data: %{
        emails: ["test@example.com"],
        domains: ["example.com"]
      },
      confidence_score: 0.85,
      metadata: %{test: true}
    }

    merged_attrs =
      default_attrs
      |> Map.merge(attrs)
      |> Map.put(:run_id, run.id)

    {:ok, result} = Investigations.create_ir_result(merged_attrs)
    result
  end

  @doc """
  Generate a test epistemic report for a run.

  ## Examples

      iex> case = investigation_case_fixture()
      iex> run = epistemic_run_fixture(case)
      iex> report = epistemic_report_fixture(run)
      iex> report.summary
      "Test investigation report"
  """
  @spec epistemic_report_fixture(Prismatic.Investigations.EpistemicRun.t(), map()) ::
          Prismatic.Investigations.EpistemicReport.t()
  def epistemic_report_fixture(run, attrs \\ %{}) do
    case_record = Prismatic.Repo.get!(Prismatic.Investigations.Case, run.case_id)

    default_attrs = %{
      summary: "Test investigation report",
      sources: [
        %{
          type: "test_source",
          url: "https://example.com/test",
          timestamp:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
            |> DateTime.to_iso8601()
        }
      ],
      risk_assessment: %{
        level: :medium,
        factors: ["Test factor 1", "Test factor 2"],
        mitigation: ["Test mitigation 1"],
        score: 0.65
      },
      evidence: [
        %{
          type: "test_evidence",
          source: "test_source",
          data: %{test: true}
        }
      ],
      recommendations: [
        %{
          priority: "high",
          action: "Test recommendation"
        }
      ],
      confidence_score: 0.85
    }

    merged_attrs =
      default_attrs
      |> Map.merge(attrs)
      |> Map.put(:case_id, case_record.id)
      |> Map.put(:run_id, run.id)

    {:ok, report} = Investigations.create_report(merged_attrs)
    report
  end

  @doc """
  Generate a complete investigation scenario with case, run, results, and report.

  Returns a map with all components.

  ## Examples

      iex> scenario = complete_investigation_fixture()
      iex> scenario.case.identifier_type
      :email
      iex> length(scenario.ir_results)
      3
  """
  @spec complete_investigation_fixture(map()) :: map()
  def complete_investigation_fixture(attrs \\ %{}) do
    case_record = investigation_case_fixture(Map.get(attrs, :case, %{}))
    run = epistemic_run_fixture(case_record, Map.get(attrs, :run, %{}))

    # Create 3 IR results from different agents
    ir_results = [
      ir_result_fixture(run, "osint-engines-specialist"),
      ir_result_fixture(run, "email-intelligence-specialist", %{
        result_type: :osint_data,
        osint_data: %{breaches: ["linkedin-2021"]},
        confidence_score: 0.92
      }),
      ir_result_fixture(run, "risk-intelligence-commander", %{
        result_type: :analysis,
        analysis: %{risk_level: :medium, risk_score: 0.65},
        osint_data: nil,
        confidence_score: 0.88
      })
    ]

    report = epistemic_report_fixture(run, Map.get(attrs, :report, %{}))

    %{
      case: case_record,
      run: run,
      ir_results: ir_results,
      report: report
    }
  end
end
