defmodule Prismatic.E2ECase.InvestigationFactory do
  @moduledoc """
  Factory functions for creating test investigation data in E2E tests.

  Provides pre-configured test scenarios with realistic data for:
  - Email investigations
  - IČO (Czech business) investigations
  - Phone number investigations
  - Domain investigations

  ## Usage

      alias Prismatic.E2ECase.InvestigationFactory, as: Factory

      # Get a pre-configured email investigation scenario
      scenario = Factory.email_investigation_scenario()
      {:ok, case_record} = Investigations.create_case(scenario.case_params)

      # Get mock agent responses for the scenario
      osint_results = Factory.mock_osint_results(scenario, run.id)

  ## Benefits

  - **Realistic Data**: Scenarios use realistic test data
  - **Consistency**: Same scenarios across different tests
  - **Maintainability**: Centralized test data management
  - **Flexibility**: Easy to add new scenarios
  """

  @doc """
  Returns a complete email investigation scenario.

  ## Returns

  A map with:
  - `:case_params` - Parameters for creating the case
  - `:identifier` - Investigation target
  - `:expected_agents` - List of agents that should be invoked
  - `:expected_results` - Expected result counts

  ## Example

      scenario = email_investigation_scenario()
      assert scenario.identifier == "jan.hladik@example.com"
      assert :email in scenario.expected_agents
  """
  def email_investigation_scenario do
    %{
      case_params: %{
        identifier: "jan.hladik@example.com",
        identifier_type: :email,
        priority: :high,
        title: "E2E Test - Email Investigation",
        description: "Complete email investigation with breach detection",
        tags: ["e2e-test", "email", "breach-detection"]
      },
      identifier: "jan.hladik@example.com",
      expected_agents: [:email, :social, :business],
      expected_results: %{
        osint_count: 3,
        analysis_count: 2,
        total_count: 5
      },
      expected_risk_level: :medium
    }
  end

  @doc """
  Returns a Czech business (IČO) investigation scenario.

  ## Example

      scenario = ico_investigation_scenario()
      assert scenario.identifier == "12345678"
      assert :business in scenario.expected_agents
  """
  def ico_investigation_scenario do
    %{
      case_params: %{
        identifier: "12345678",
        identifier_type: :ico,
        priority: :normal,
        title: "E2E Test - IČO Investigation",
        description: "Czech business registry investigation",
        tags: ["e2e-test", "ico", "czech-business"]
      },
      identifier: "12345678",
      expected_agents: [:business],
      expected_results: %{
        osint_count: 1,
        analysis_count: 2,
        total_count: 3
      },
      expected_risk_level: :low
    }
  end

  @doc """
  Returns a high-risk email investigation scenario.

  This scenario includes:
  - Multiple data breaches
  - Court cases
  - Insolvency records
  - High risk score

  ## Example

      scenario = high_risk_investigation_scenario()
      assert scenario.expected_risk_level == :high
  """
  def high_risk_investigation_scenario do
    %{
      case_params: %{
        identifier: "suspicious@example.com",
        identifier_type: :email,
        priority: :urgent,
        title: "E2E Test - High Risk Investigation",
        description: "High-risk investigation with multiple red flags",
        tags: ["e2e-test", "high-risk", "urgent"]
      },
      identifier: "suspicious@example.com",
      expected_agents: [:email, :social, :business],
      expected_results: %{
        osint_count: 3,
        analysis_count: 2,
        total_count: 5
      },
      expected_risk_level: :high,
      mock_overrides: %{
        email_breaches: [
          %{
            name: "MegaCorp 2024",
            severity: "critical",
            date: "2024-10-01",
            records: 500_000_000,
            compromised_data: ["emails", "passwords", "credit_cards", "ssn"]
          },
          %{
            name: "LinkedIn 2021",
            severity: "high",
            date: "2021-06-01",
            records: 700_000_000,
            compromised_data: ["emails", "passwords", "phone_numbers"]
          },
          %{
            name: "Adobe 2013",
            severity: "medium",
            date: "2013-10-01",
            records: 153_000_000,
            compromised_data: ["emails", "encrypted_passwords"]
          }
        ],
        business_issues: %{
          court_cases: [
            %{
              case_id: "123K 45/2023",
              type: "fraud",
              status: "pending",
              filed: "2023-09-15"
            }
          ],
          insolvency_records: [
            %{
              case_id: "KSPH 67 INS 12345/2022",
              status: "active",
              filed: "2022-03-20"
            }
          ]
        }
      }
    }
  end

  @doc """
  Returns a clean/low-risk investigation scenario.

  This scenario includes:
  - No data breaches
  - Clean business record
  - Good reputation
  - Low risk score

  ## Example

      scenario = low_risk_investigation_scenario()
      assert scenario.expected_risk_level == :low
  """
  def low_risk_investigation_scenario do
    %{
      case_params: %{
        identifier: "clean@example.com",
        identifier_type: :email,
        priority: :normal,
        title: "E2E Test - Low Risk Investigation",
        description: "Clean investigation with no red flags",
        tags: ["e2e-test", "low-risk", "clean"]
      },
      identifier: "clean@example.com",
      expected_agents: [:email, :business],
      expected_results: %{
        osint_count: 2,
        analysis_count: 2,
        total_count: 4
      },
      expected_risk_level: :low,
      mock_overrides: %{
        email_breaches: [],
        business_issues: %{
          court_cases: [],
          insolvency_records: []
        }
      }
    }
  end

  @doc """
  Returns a concurrent investigation scenario for testing multiple simultaneous runs.

  ## Example

      scenario = concurrent_investigation_scenario(count: 5)
      assert length(scenario.cases) == 5
  """
  def concurrent_investigation_scenario(opts \\ []) do
    count = Keyword.get(opts, :count, 3)

    cases =
      1..count
      |> Enum.map(fn i ->
        %{
          identifier: "concurrent-#{i}@example.com",
          identifier_type: :email,
          priority: :normal,
          title: "E2E Test - Concurrent Investigation #{i}",
          tags: ["e2e-test", "concurrent"]
        }
      end)

    %{
      cases: cases,
      count: count,
      expected_no_interference: true
    }
  end

  @doc """
  Returns a failed investigation scenario for error handling tests.

  ## Example

      scenario = failed_investigation_scenario()
      assert scenario.should_fail == true
  """
  def failed_investigation_scenario do
    %{
      case_params: %{
        identifier: "failure-test@example.com",
        identifier_type: :email,
        priority: :normal,
        title: "E2E Test - Failed Investigation",
        description: "Investigation designed to fail for testing error handling",
        tags: ["e2e-test", "failure-test"]
      },
      identifier: "failure-test@example.com",
      should_fail: true,
      failure_point: :osint_collection,
      error_message: "Agent timeout after 300s - network unavailable"
    }
  end

  @doc """
  Generates mock OSINT results for a scenario.

  ## Options

  - `:run_id` - The run ID to associate results with (required)
  - `:overrides` - Map of overrides for mock data

  ## Example

      results = mock_osint_results(scenario, run.id)
      assert length(results) == scenario.expected_results.osint_count
  """
  def mock_osint_results(scenario, run_id) do
    alias Prismatic.E2ECase.MockAgentServer

    scenario.expected_agents
    |> Enum.map(fn agent_type ->
      mock_data = MockAgentServer.osint_data(agent_type, scenario.identifier)

      # Apply overrides if present
      mock_data = apply_overrides(mock_data, Map.get(scenario, :mock_overrides))

      %{
        run_id: run_id,
        agent_id: agent_id_for_type(agent_type),
        artifact_type: :osint_data,
        confidence: mock_data.confidence,
        data: mock_data.data,
        source: mock_data.source
      }
    end)
  end

  @doc """
  Generates mock analysis results for a scenario.

  ## Example

      results = mock_analysis_results(scenario, run.id, osint_results)
      assert length(results) == scenario.expected_results.analysis_count
  """
  def mock_analysis_results(scenario, run_id, osint_results) do
    alias Prismatic.E2ECase.MockAgentServer

    # Risk analysis
    risk_data = MockAgentServer.analyze_risk(osint_results)

    risk_result = %{
      run_id: run_id,
      agent_id: "risk-intelligence-commander",
      artifact_type: :analysis,
      confidence: risk_data.confidence,
      data: risk_data.data
    }

    # Identity analysis
    identity_data = MockAgentServer.analyze_identity(osint_results)

    identity_result = %{
      run_id: run_id,
      agent_id: "identity-intelligence-commander",
      artifact_type: :analysis,
      confidence: identity_data.confidence,
      data: identity_data.data
    }

    [risk_result, identity_result]
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  defp agent_id_for_type(agent_type) do
    case agent_type do
      :email -> "email-intelligence-specialist"
      :business -> "czech-business-intelligence-specialist"
      :social -> "osint-engines-specialist"
      :risk -> "risk-intelligence-commander"
      :identity -> "identity-intelligence-commander"
      _ -> "unknown-agent"
    end
  end

  defp apply_overrides(mock_data, nil), do: mock_data

  defp apply_overrides(mock_data, overrides) do
    data = mock_data.data

    data =
      if Map.has_key?(overrides, :email_breaches) do
        Map.put(data, :breaches, overrides.email_breaches)
      else
        data
      end

    data =
      if Map.has_key?(overrides, :business_issues) do
        data
        |> Map.put(:court_cases, overrides.business_issues.court_cases)
        |> Map.put(:insolvency_records, overrides.business_issues.insolvency_records)
      else
        data
      end

    %{mock_data | data: data}
  end
end
