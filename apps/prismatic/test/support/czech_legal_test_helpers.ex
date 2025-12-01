defmodule Prismatic.Test.CzechLegalTestHelpers do
  @moduledoc """
  Test helpers for Czech Legal OSINT MCP Blackboard integration tests.

  Provides:
  - Mock blackboard behavior
  - Test data generators
  - Common test fixtures
  - Assertion helpers
  """

  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher

  # ============================================================================
  # Mock Blackboard
  # ============================================================================

  defmodule MockBlackboard do
    @moduledoc """
    Mock MCP Blackboard for testing without actual blackboard process.

    Stores data in process dictionary for test isolation.
    """

    def start_link do
      Agent.start_link(fn -> %{} end, name: __MODULE__)
    end

    def put(frame, key, value) do
      Agent.update(__MODULE__, fn state ->
        frame_data = Map.get(state, frame, %{})

        updated_frame =
          Map.put(frame_data, key, %{
            value: value,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          })

        Map.put(state, frame, updated_frame)
      end)

      {:ok, %{frame: frame, key: key, value: value}}
    end

    def get(frame, key) do
      result =
        Agent.get(__MODULE__, fn state ->
          frame_data = Map.get(state, frame, %{})
          Map.get(frame_data, key)
        end)

      case result do
        nil -> {:ok, nil}
        entry -> {:ok, entry}
      end
    end

    def update(frame, key, update_fn) do
      Agent.update(__MODULE__, fn state ->
        frame_data = Map.get(state, frame, %{})

        updated_frame =
          case Map.get(frame_data, key) do
            nil ->
              frame_data

            entry ->
              updated_value = update_fn.(entry.value)

              Map.put(frame_data, key, %{
                value: updated_value,
                timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
              })
          end

        Map.put(state, frame, updated_frame)
      end)

      {:ok, %{frame: frame, key: key}}
    end

    def query(frame) do
      entries =
        Agent.get(__MODULE__, fn state ->
          Map.get(state, frame, %{})
        end)

      {:ok, Map.to_list(entries)}
    end

    def list_frames do
      Agent.get(__MODULE__, fn state ->
        Map.keys(state)
      end)
    end

    def clear_frame(frame) do
      Agent.update(__MODULE__, fn state ->
        Map.delete(state, frame)
      end)

      :ok
    end

    def reset do
      Agent.update(__MODULE__, fn _ -> %{} end)
    end
  end

  # ============================================================================
  # Test Data Generators
  # ============================================================================

  @doc """
  Generate sample ISIR proceeding data.

  ## Options

  - `:count` - Number of proceedings to generate (default: 1)
  - `:active` - Whether proceedings are active (default: true)
  - `:total_debt` - Total debt amount (default: random)
  """
  def generate_isir_data(opts \\ []) do
    count = Keyword.get(opts, :count, 1)
    active = Keyword.get(opts, :active, true)
    total_debt = Keyword.get(opts, :total_debt, :rand.uniform(1_000_000))

    proceedings =
      Enum.map(1..count, fn i ->
        %{
          case_number: "INS #{i}/2024",
          proceeding_type: Enum.random(["Konkurz", "Reorganizace", "Oddlužení"]),
          court_name: "Krajský soud v Praze",
          debtor_name: "Test Entity #{i} s.r.o.",
          debtor_ico: "#{12_345_000 + i}",
          administrator_name: "JUDr. Test Administrator",
          total_claims: div(total_debt, count),
          status: if(active, do: "probíhající", else: "ukončeno"),
          start_date: Date.add(Date.utc_today(), -365),
          end_date: if(active, do: nil, else: Date.utc_today())
        }
      end)

    %{
      proceedings: proceedings,
      active_count: if(active, do: count, else: 0),
      total_debt: total_debt,
      retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Generate sample court cases data.

  ## Options

  - `:civil_count` - Number of civil cases (default: 1)
  - `:criminal_count` - Number of criminal cases (default: 0)
  - `:administrative_count` - Number of administrative cases (default: 0)
  """
  def generate_court_cases_data(opts \\ []) do
    civil_count = Keyword.get(opts, :civil_count, 1)
    criminal_count = Keyword.get(opts, :criminal_count, 0)
    admin_count = Keyword.get(opts, :administrative_count, 0)

    civil_cases =
      Enum.map(1..civil_count, fn i ->
        generate_court_case(:civil, i)
      end)

    criminal_cases =
      Enum.map(1..criminal_count, fn i ->
        generate_court_case(:criminal, i)
      end)

    admin_cases =
      Enum.map(1..admin_count, fn i ->
        generate_court_case(:administrative, i)
      end)

    %{
      civil: civil_cases,
      criminal: criminal_cases,
      administrative: admin_cases,
      total_cases: civil_count + criminal_count + admin_count,
      retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Generate sample executors (enforcement) data.

  ## Options

  - `:count` - Number of enforcement proceedings (default: 1)
  - `:total_debt` - Total debt amount (default: random)
  """
  def generate_executors_data(opts \\ []) do
    count = Keyword.get(opts, :count, 1)
    total_debt = Keyword.get(opts, :total_debt, :rand.uniform(500_000))

    proceedings =
      Enum.map(1..count, fn i ->
        %{
          proceeding_number: "EX #{i}/2024",
          executor_name: "Mgr. Test Executor #{i}",
          executor_office: "Exekutorský úřad Praha",
          debtor_name: "Test Entity s.r.o.",
          total_amount: div(total_debt, count),
          status: "active",
          date_started: Date.add(Date.utc_today(), -180),
          retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      end)

    %{
      proceedings: proceedings,
      active_count: count,
      total_debt: total_debt,
      retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Generate complete aggregated investigation result.

  ## Options

  - `:risk_level` - Risk level (:low, :medium, :high)
  - `:isir_data` - ISIR data (default: generated)
  - `:executors_data` - Executors data (default: generated)
  - `:court_cases_data` - Court cases data (default: generated)
  """
  def generate_aggregated_result(opts \\ []) do
    risk_level = Keyword.get(opts, :risk_level, :medium)

    isir_data = Keyword.get(opts, :isir_data, generate_isir_data())

    executors_data = Keyword.get(opts, :executors_data, generate_executors_data())

    court_cases_data =
      Keyword.get(opts, :court_cases_data, generate_court_cases_data(civil_count: 2))

    %{
      investigation_id: "test_inv_#{System.unique_integer([:positive])}",
      entity_profile: %{
        name: "Test Entity s.r.o.",
        ico: "12345678",
        registration_info: %{},
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
      },
      risk_assessment: %{
        overall_score: risk_score_for_level(risk_level),
        insolvency_risk: risk_level,
        litigation_exposure: court_cases_data.total_cases,
        enforcement_debt: executors_data.total_debt,
        breakdown: %{
          insolvency_score: if(isir_data.active_count > 0, do: 40, else: 0),
          enforcement_score: if(executors_data.active_count > 0, do: 30, else: 0),
          litigation_score: min(court_cases_data.total_cases * 10, 20),
          debt_score: if(executors_data.total_debt > 500_000, do: 10, else: 0)
        }
      },
      sources_checked: [:isir, :executors, :court_cases],
      summary: %{
        risk_level: risk_score_for_level(risk_level),
        risk_category: risk_level,
        active_enforcements: executors_data.active_count,
        total_debt: executors_data.total_debt,
        court_cases: court_cases_data.total_cases,
        insolvency_proceedings: isir_data.active_count,
        flags: generate_risk_flags(isir_data, executors_data, court_cases_data, risk_level)
      },
      raw_data: %{
        isir: isir_data,
        executors: executors_data,
        court_cases: court_cases_data
      },
      aggregated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # ============================================================================
  # Common Test Fixtures
  # ============================================================================

  @doc """
  Create a complete test investigation with all agents.

  Returns `{investigation_id, all_agent_results}`.
  """
  def create_complete_investigation do
    investigation_id = "fixture_inv_#{System.unique_integer([:positive])}"

    {:ok, _metadata} = BlackboardPublisher.start_investigation(investigation_id, "12345678")

    # Publish all agent results
    isir_data = generate_isir_data(count: 2, total_debt: 800_000)

    BlackboardPublisher.publish_agent_result(investigation_id, "isir_agent", isir_data,
      confidence: 0.9
    )

    court_data = generate_court_cases_data(civil_count: 3, criminal_count: 1)

    BlackboardPublisher.publish_agent_result(investigation_id, "court_cases_agent", court_data,
      confidence: 0.85
    )

    executors_data = generate_executors_data(count: 1, total_debt: 300_000)

    BlackboardPublisher.publish_agent_result(investigation_id, "executors_agent", executors_data,
      confidence: 0.88
    )

    commercial_data = %{company_name: "Test Entity s.r.o.", ico: "12345678", active: true}

    BlackboardPublisher.publish_agent_result(
      investigation_id,
      "commercial_register_agent",
      commercial_data,
      confidence: 1.0
    )

    {investigation_id,
     %{
       isir: isir_data,
       court_cases: court_data,
       executors: executors_data,
       commercial_register: commercial_data
     }}
  end

  @doc """
  Create a partial investigation (some agents incomplete).

  Returns `{investigation_id, completed_agents}`.
  """
  def create_partial_investigation do
    investigation_id = "partial_inv_#{System.unique_integer([:positive])}"

    {:ok, _metadata} = BlackboardPublisher.start_investigation(investigation_id, "12345678")

    # Only complete ISIR and Executors
    isir_data = generate_isir_data(count: 1)

    BlackboardPublisher.publish_agent_result(investigation_id, "isir_agent", isir_data,
      confidence: 0.9
    )

    executors_data = generate_executors_data(count: 2)

    BlackboardPublisher.publish_agent_result(investigation_id, "executors_agent", executors_data,
      confidence: 0.85
    )

    {investigation_id, %{isir: isir_data, executors: executors_data}}
  end

  # ============================================================================
  # Assertion Helpers
  # ============================================================================

  @doc """
  Assert investigation is in expected state.

  ## Options

  - `:status` - Expected status
  - `:agents_complete` - List of expected complete agents
  - `:agents_pending` - List of expected pending agents
  """
  def assert_investigation_state(investigation_id, opts) do
    import ExUnit.Assertions

    {:ok, metadata} = BlackboardPublisher.get_metadata(investigation_id)

    if expected_status = Keyword.get(opts, :status) do
      assert metadata.status == expected_status,
             "Expected status #{expected_status}, got #{metadata.status}"
    end

    if expected_complete = Keyword.get(opts, :agents_complete) do
      assert Enum.sort(metadata.agents_complete) == Enum.sort(expected_complete),
             "Expected complete agents #{inspect(expected_complete)}, got #{inspect(metadata.agents_complete)}"
    end

    if expected_pending = Keyword.get(opts, :agents_pending) do
      assert Enum.sort(metadata.agents_pending) == Enum.sort(expected_pending),
             "Expected pending agents #{inspect(expected_pending)}, got #{inspect(metadata.agents_pending)}"
    end

    metadata
  end

  @doc """
  Assert agent result has expected structure and data.
  """
  def assert_valid_agent_result(result, agent_type) do
    import ExUnit.Assertions

    case agent_type do
      :isir ->
        assert Map.has_key?(result, :proceedings)
        assert Map.has_key?(result, :active_count)
        assert Map.has_key?(result, :total_debt)
        assert Map.has_key?(result, :retrieved_at)
        assert is_list(result.proceedings)
        assert is_integer(result.active_count)

      :court_cases ->
        assert Map.has_key?(result, :civil)
        assert Map.has_key?(result, :criminal)
        assert Map.has_key?(result, :administrative)
        assert Map.has_key?(result, :total_cases)
        assert is_list(result.civil)
        assert is_list(result.criminal)
        assert is_list(result.administrative)

      :executors ->
        assert Map.has_key?(result, :proceedings)
        assert Map.has_key?(result, :active_count)
        assert Map.has_key?(result, :total_debt)
        assert is_list(result.proceedings)

      :aggregator ->
        assert Map.has_key?(result, :investigation_id)
        assert Map.has_key?(result, :entity_profile)
        assert Map.has_key?(result, :risk_assessment)
        assert Map.has_key?(result, :summary)
        assert Map.has_key?(result, :sources_checked)
    end

    result
  end

  @doc """
  Assert risk assessment is valid and within expected ranges.
  """
  def assert_valid_risk_assessment(risk_assessment) do
    import ExUnit.Assertions

    assert Map.has_key?(risk_assessment, :overall_score)
    assert Map.has_key?(risk_assessment, :insolvency_risk)
    assert Map.has_key?(risk_assessment, :litigation_exposure)
    assert Map.has_key?(risk_assessment, :enforcement_debt)

    # Score should be 0-100
    assert risk_assessment.overall_score >= 0
    assert risk_assessment.overall_score <= 100

    # Risk level should be valid
    assert risk_assessment.insolvency_risk in [:low, :medium, :high]

    risk_assessment
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  defp generate_court_case(type, index) do
    %{
      case_number: "#{case_type_prefix(type)} #{index}/2024",
      case_type: type,
      court_name: "Obvodní soud pro Prahu 1",
      filing_date: Date.add(Date.utc_today(), -200),
      status: "active",
      participants: [
        %{name: "Test Plaintiff", role: "plaintiff"},
        %{name: "Test Defendant", role: "defendant"}
      ],
      subject: "Test case subject",
      judge: "JUDr. Test Judge",
      last_update: Date.utc_today(),
      retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp case_type_prefix(:civil), do: "C"
  defp case_type_prefix(:criminal), do: "K"
  defp case_type_prefix(:administrative), do: "A"

  defp risk_score_for_level(:low), do: 25
  defp risk_score_for_level(:medium), do: 55
  defp risk_score_for_level(:high), do: 85

  defp generate_risk_flags(isir_data, executors_data, court_data, risk_level) do
    flags = []

    flags = if risk_level == :high, do: ["HIGH_RISK" | flags], else: flags

    flags =
      if isir_data.active_count > 0, do: ["ACTIVE_INSOLVENCY" | flags], else: flags

    flags =
      if executors_data.active_count > 0,
        do: ["ACTIVE_ENFORCEMENT" | flags],
        else: flags

    flags =
      if executors_data.total_debt > 1_000_000, do: ["HIGH_DEBT" | flags], else: flags

    flags =
      if court_data.total_cases > 5, do: ["FREQUENT_LITIGATION" | flags], else: flags

    flags
  end
end
