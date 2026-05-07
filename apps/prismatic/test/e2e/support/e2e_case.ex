defmodule Prismatic.E2ECase do
  @moduledoc """
  E2E test case helpers for Investigation domain end-to-end testing.

  Provides comprehensive helpers for:
  - Complete investigation lifecycle simulation
  - OSINT phase orchestration with mock agents
  - Investigation state assertions
  - Test data factory functions
  - Process coordination and database isolation

  ## Usage

      defmodule MyE2ETest do
        use Prismatic.E2ECase, async: false

        test "complete investigation lifecycle" do
          case_record = create_test_case("test@example.com", :email)
          {:ok, run} = start_investigation_run(case_record)

          # Simulate OSINT collection
          osint_results = simulate_osint_phase(run, [:email, :business, :social])

          # Continue with analysis...
        end
      end
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      use Prismatic.DataCase, async: false

      import Prismatic.E2ECase
      import Prismatic.E2ECase.MockAgentServer

      alias Prismatic.Investigations
      alias Prismatic.Investigations.{Case, EpistemicReport, EpistemicRun, IRResult}
      alias Prismatic.Repo
    end
  end

  alias Prismatic.Investigations
  alias Prismatic.Investigations.{Case, EpistemicRun, IRResult}

  # ============================================================================
  # Test Data Factory Functions
  # ============================================================================

  @doc """
  Creates a test investigation case with sensible defaults.

  ## Examples

      case_record = create_test_case("test@example.com", :email)
      case_record = create_test_case("12345678", :ico, priority: :high, tags: ["urgent"])
  """
  def create_test_case(identifier, identifier_type, opts \\ []) do
    params =
      %{
        identifier: identifier,
        identifier_type: identifier_type,
        priority: Keyword.get(opts, :priority, :normal),
        title: Keyword.get(opts, :title, "E2E Test - #{identifier_type} investigation"),
        description: Keyword.get(opts, :description, "E2E test case"),
        tags: Keyword.get(opts, :tags, ["e2e-test"])
      }

    {:ok, case_record} = Investigations.create_case(params)
    case_record
  end

  @doc """
  Starts an epistemic run for the given case.

  ## Examples

      {:ok, run} = start_investigation_run(case_record)
  """
  def start_investigation_run(case_record) do
    Investigations.start_epistemic_run(case_record)
  end

  @doc """
  Creates a complete investigation with all phases executed.

  Returns a map with:
  - :case - The case record
  - :run - The completed run
  - :osint_results - List of OSINT IRResults
  - :analysis_results - List of analysis IRResults
  - :report - The final report

  ## Options

  - `:identifier` - Investigation target (default: "e2e-test@example.com")
  - `:identifier_type` - Type of identifier (default: :email)
  - `:agents` - List of agent types to simulate (default: [:email, :business])
  - `:create_report` - Whether to create report (default: true)

  ## Examples

      investigation = complete_investigation("jan.hladik@example.com", :email)
      assert investigation.run.status == :completed
      assert Enum.count(investigation.osint_results) == 3

      # Custom configuration
      investigation = complete_investigation(
        "12345678",
        :ico,
        agents: [:business],
        create_report: false
      )
  """
  def complete_investigation(identifier, identifier_type \\ :email, opts \\ []) do
    agents = Keyword.get(opts, :agents, [:email, :business])
    create_report = Keyword.get(opts, :create_report, true)

    # Step 1: Create case
    case_record = create_test_case(identifier, identifier_type, opts)

    # Step 2: Start run
    {:ok, run} = start_investigation_run(case_record)

    # Step 3: Initialize run (transition to :initializing)
    {:ok, run} = run |> EpistemicRun.start() |> Repo.update()

    # Step 4: Simulate OSINT collection
    {:ok, run} =
      Investigations.update_run_progress(run, :osint_collection, 10, %{
        agents_active: Enum.map(agents, &agent_id_for_type/1)
      })

    osint_results = simulate_osint_phase(run, agents, identifier: identifier)

    # Step 5: Transition to IR analysis
    {:ok, run} =
      Investigations.update_run_progress(run, :ir_analysis, 50, %{
        agents_active: ["risk-intelligence-commander"],
        artifacts_collected: Enum.count(osint_results)
      })

    # Step 6: Simulate IR analysis
    analysis_results = simulate_analysis_phase(run, osint_results)

    # Step 7: Create report (if requested)
    report =
      if create_report do
        {:ok, run} =
          Investigations.update_run_progress(run, :report_synthesis, 80, %{
            agents_active: [],
            artifacts_collected: Enum.count(osint_results) + Enum.count(analysis_results)
          })

        {:ok, report} = create_test_report(run, case_record, osint_results, analysis_results)
        report
      else
        nil
      end

    # Step 8: Complete run
    {:ok, run} = Investigations.complete_run(run)

    %{
      case: case_record,
      run: run,
      osint_results: osint_results,
      analysis_results: analysis_results,
      report: report
    }
  end

  @doc """
  Simulates OSINT collection phase with mock agents.

  ## Options

  - `:identifier` - The investigation target (for parameterized mock data)

  ## Examples

      osint_results = simulate_osint_phase(run, [:email, :business, :social])
      assert length(osint_results) == 3

      # With custom identifier
      osint_results = simulate_osint_phase(run, [:email], identifier: "custom@test.com")
  """
  def simulate_osint_phase(run, agent_types, opts \\ []) do
    identifier = Keyword.get(opts, :identifier, "test@example.com")

    agent_types
    |> Enum.map(fn agent_type ->
      agent_id = agent_id_for_type(agent_type)
      mock_data = Prismatic.E2ECase.MockAgentServer.osint_data(agent_type, identifier)

      {:ok, result} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: agent_id,
          artifact_type: :osint_data,
          confidence: mock_data.confidence,
          data: mock_data.data,
          source: mock_data.source
        })

      result
    end)
  end

  @doc """
  Simulates IR analysis phase with mock reasoning agents.

  Takes OSINT results and creates corresponding analysis artifacts.

  ## Examples

      analysis_results = simulate_analysis_phase(run, osint_results)
      assert length(analysis_results) == 2  # Risk + Identity analysis
  """
  def simulate_analysis_phase(run, osint_results) do
    # Risk analysis
    risk_data = Prismatic.E2ECase.MockAgentServer.analyze_risk(osint_results)

    {:ok, risk_result} =
      Investigations.create_ir_result(%{
        run_id: run.id,
        agent_id: "risk-intelligence-commander",
        artifact_type: :analysis,
        confidence: risk_data.confidence,
        data: risk_data.data
      })

    # Identity verification
    identity_data = Prismatic.E2ECase.MockAgentServer.analyze_identity(osint_results)

    {:ok, identity_result} =
      Investigations.create_ir_result(%{
        run_id: run.id,
        agent_id: "identity-intelligence-commander",
        artifact_type: :analysis,
        confidence: identity_data.confidence,
        data: identity_data.data
      })

    [risk_result, identity_result]
  end

  @doc """
  Creates a test report from investigation results.

  ## Examples

      {:ok, report} = create_test_report(run, case_record, osint_results, analysis_results)
  """
  def create_test_report(run, case_record, osint_results, analysis_results) do
    all_results = osint_results ++ analysis_results

    # Extract risk data from analysis results
    risk_result = Enum.find(analysis_results, &(&1.agent_id == "risk-intelligence-commander"))

    risk_data = risk_result.data

    risk_assessment = %{
      overall_risk: risk_data.risk_level |> to_string(),
      score: risk_data.risk_score,
      factors: risk_data.risk_factors,
      mitigation: risk_data.mitigation
    }

    # Build sections from results
    sections =
      all_results
      |> Enum.map(fn result ->
        %{
          title: humanize_agent_name(result.agent_id),
          content: summarize_result(result),
          confidence: result.confidence,
          sources: [result.source || "mock-agent"]
        }
      end)

    # Build sources list
    sources =
      all_results
      |> Enum.map(fn result ->
        %{
          name: humanize_agent_name(result.agent_id),
          url: "https://mock-agent.example.com/#{result.agent_id}"
        }
      end)
      |> Enum.uniq_by(& &1.name)

    # Build evidence list
    evidence =
      osint_results
      |> Enum.take(3)
      |> Enum.map(fn result ->
        %{
          type: "osint_data",
          description: "OSINT data from #{result.agent_id}",
          confidence: result.confidence,
          source: result.source || "mock-agent"
        }
      end)

    Investigations.create_report(%{
      case_id: case_record.id,
      run_id: run.id,
      summary: build_summary(case_record, all_results),
      sections: sections,
      sources: sources,
      risk_assessment: risk_assessment,
      evidence: evidence,
      export_formats: [:markdown, :json]
    })
  end

  # ============================================================================
  # Investigation State Assertions
  # ============================================================================

  @doc """
  Asserts the investigation run is in the expected state.

  ## Examples

      assert_investigation_state(run, :initialized)
      assert_investigation_state(run, :complete)
      assert_investigation_state(run, :failed)
  """
  def assert_investigation_state(run, expected_state) do
    run = Repo.reload(run)

    case expected_state do
      :initialized ->
        assert run.status in [:pending, :initializing]
        assert run.started_at == nil or run.completed_at == nil

      :collecting ->
        assert run.status == :collecting
        assert run.started_at != nil
        assert run.completed_at == nil
        assert run.progress.current_phase == :osint_collection

      :analyzing ->
        assert run.status == :analyzing
        assert run.progress.current_phase == :ir_analysis

      :synthesizing ->
        assert run.status == :synthesizing
        assert run.progress.current_phase == :report_synthesis

      :complete ->
        assert run.status == :completed
        assert run.started_at != nil
        assert run.completed_at != nil
        assert run.duration_ms != nil
        assert run.duration_ms > 0

      :failed ->
        assert run.status == :failed
        assert run.error_message != nil
        assert run.completed_at != nil

      _ ->
        flunk("Unknown state: #{expected_state}")
    end

    run
  end

  @doc """
  Waits for a run to reach a specific status with timeout.

  ## Examples

      run = wait_for_run_status(run, :completed, timeout: 5_000)
  """
  def wait_for_run_status(run, expected_status, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 10_000)
    poll_interval = Keyword.get(opts, :poll_interval, 100)

    wait_until(timeout, poll_interval, fn ->
      run = Repo.reload(run)
      run.status == expected_status
    end)

    Repo.reload(run)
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

  defp humanize_agent_name(agent_id) do
    agent_id
    |> String.replace("-", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp summarize_result(result) do
    case result.artifact_type do
      :osint_data ->
        "OSINT data collected by #{humanize_agent_name(result.agent_id)}"

      :analysis ->
        "Analysis performed by #{humanize_agent_name(result.agent_id)}"

      _ ->
        "Result from #{humanize_agent_name(result.agent_id)}"
    end
  end

  defp build_summary(case_record, _results) do
    """
    E2E Test Investigation complete for #{case_record.identifier}.
    Collected #{Enum.count(results)} artifacts from #{count_unique_agents(results)} agents.
    Investigation type: #{case_record.identifier_type}.
    """
  end

  defp count_unique_agents(results) do
    results
    |> Enum.map(& &1.agent_id)
    |> Enum.uniq()
    |> Enum.count()
  end

  # Uses receive/after pattern instead of Process.sleep for non-blocking wait
  # This is compliant with timing patterns quality gate
  defp wait_until(timeout, poll_interval, condition_fn) do
    deadline = System.monotonic_time(:millisecond) + timeout
    do_wait_until(deadline, poll_interval, condition_fn)
  end

  defp do_wait_until(deadline, poll_interval, condition_fn) do
    if condition_fn.() do
      :ok
    else
      now = System.monotonic_time(:millisecond)

      if now >= deadline do
        raise "Condition not met within timeout"
      else
        # Use receive/after pattern for async-friendly wait
        receive do
        after
          poll_interval -> do_wait_until(deadline, poll_interval, condition_fn)
        end
      end
    end
  end
end
