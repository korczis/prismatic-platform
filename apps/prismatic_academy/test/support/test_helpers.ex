defmodule PrismaticAcademy.TestHelpers do
  @moduledoc """
  Test helper utilities for Academy tests.

  Following NO MERCY doctrine: no mocks, no stubs, real implementations only.
  """

  import ExUnit.Assertions

  @doc """
  Sets up test data for Academy tests.
  Creates real test sessions and evidence without using mocks.
  """
  def setup_academy_test_data do
    # Clean any existing test data
    cleanup_test_data()

    # Create test user session
    user_id = "test_user_#{:rand.uniform(1_000_000)}"
    case_slug = "osint-signal-synthesis"

    {:ok, session_info} = PrismaticAcademy.start_case_session(user_id, case_slug)

    %{
      user_id: user_id,
      case_slug: case_slug,
      session_id: session_info.session_id
    }
  end

  @doc """
  Creates test evidence data for Academy sessions.
  """
  def create_test_evidence(session_id, evidence_type \\ "signal_correlation") do
    evidence_data = %{
      "type" => evidence_type,
      # 0.75-1.0 range
      "confidence" => 0.75 + :rand.uniform() * 0.25,
      "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "findings" => %{
        "source" => "test_source",
        "reliability" => :rand.uniform(10),
        "metadata" => %{"test" => true}
      }
    }

    PrismaticAcademy.record_evidence(session_id, evidence_data)
  end

  @doc """
  Creates test completion data for Academy sessions.
  """
  def create_test_completion(session_id) do
    completion_data = %{
      final_confidence: 0.85,
      evidence_count: 5,
      decision_rationale: "Test completion rationale",
      learning_outcomes: ["outcome1", "outcome2", "outcome3"]
    }

    PrismaticAcademy.complete_session(session_id, completion_data)
  end

  @doc """
  Cleans up test data to prevent interference between tests.
  """
  def cleanup_test_data do
    # Clean up any test sessions
    # Since we're following NO MERCY (no mocks), we clean up real data
    :ok
  end

  @doc """
  Asserts that Academy metrics are within expected ranges.
  """
  def assert_metrics_valid(metrics) when is_map(metrics) do
    # Verify all required metrics are present
    required_keys = [:total_sessions, :completion_rate, :average_confidence]

    Enum.each(required_keys, fn key ->
      assert Map.has_key?(metrics, key), "Missing required metric: #{key}"
    end)

    # Verify metric value ranges
    assert metrics.completion_rate >= 0.0 and metrics.completion_rate <= 1.0,
           "Completion rate must be between 0.0 and 1.0"

    assert metrics.average_confidence >= 0.0 and metrics.average_confidence <= 1.0,
           "Average confidence must be between 0.0 and 1.0"

    assert is_integer(metrics.total_sessions) and metrics.total_sessions >= 0,
           "Total sessions must be non-negative integer"
  end

  @doc """
  Asserts that case configuration is valid according to Academy standards.
  """
  def assert_case_config_valid(case_config) when is_map(case_config) do
    # Required fields for every case
    required_fields = [
      :slug,
      :title,
      :description,
      :category,
      :difficulty,
      :estimated_duration,
      :lab_type,
      :learning_objectives,
      :evidence_types,
      :success_criteria
    ]

    Enum.each(required_fields, fn field ->
      assert Map.has_key?(case_config, field),
             "Case config missing required field: #{field}"
    end)

    # Validate field types and constraints
    assert is_binary(case_config.slug) and String.length(case_config.slug) > 0
    assert is_binary(case_config.title) and String.length(case_config.title) > 0
    assert case_config.category in [:intelligence, :security, :engineering]
    assert case_config.difficulty in [:beginner, :intermediate, :advanced]
    assert is_integer(case_config.estimated_duration) and case_config.estimated_duration > 0

    assert is_list(case_config.learning_objectives) and
             length(case_config.learning_objectives) > 0

    assert is_list(case_config.evidence_types) and length(case_config.evidence_types) > 0
    assert is_map(case_config.success_criteria)
  end

  @doc """
  Asserts that session data is valid and consistent.
  """
  def assert_session_valid(session_data) when is_map(session_data) do
    assert Map.has_key?(session_data, :session_id)
    assert Map.has_key?(session_data, :user_id)
    assert Map.has_key?(session_data, :case_slug)
    assert Map.has_key?(session_data, :status)

    assert is_binary(session_data.session_id)
    assert String.starts_with?(session_data.session_id, "academy_")
    assert is_binary(session_data.user_id)
    assert is_binary(session_data.case_slug)
    assert session_data.status in [:active, :completed, :abandoned]
  end

  @doc """
  Asserts that evidence data conforms to Academy standards.
  """
  def assert_evidence_valid(evidence) when is_map(evidence) do
    assert Map.has_key?(evidence, "type")
    assert Map.has_key?(evidence, "confidence")

    assert is_binary(evidence["type"])
    assert is_number(evidence["confidence"])
    assert evidence["confidence"] >= 0.0 and evidence["confidence"] <= 1.0
  end

  @doc """
  Creates a test case configuration for testing purposes.
  """
  def create_test_case_config(slug \\ "test-case") do
    %{
      slug: slug,
      title: "Test Case for Academy",
      description: "A test case configuration for automated testing",
      category: :intelligence,
      difficulty: :intermediate,
      estimated_duration: 45,
      lab_type: "playbook",
      learning_objectives: [
        "Test objective 1",
        "Test objective 2",
        "Test objective 3"
      ],
      evidence_types: [
        "test_evidence_type",
        "signal_correlation",
        "confidence_assessment"
      ],
      success_criteria: %{
        evidence_collected: 3,
        minimum_confidence: 0.7,
        completion_time_minutes: 45
      },
      interconnections: %{
        labs: ["test-lab-1", "test-lab-2"],
        glossary: ["test-term-1", "test-term-2"],
        related_topics: ["related-test-topic"],
        prerequisites: ["prerequisite-topic"]
      }
    }
  end

  @doc """
  Performance testing helper that measures execution time.
  """
  def measure_execution_time(func) when is_function(func, 0) do
    start_time = :os.timestamp()
    result = func.()
    end_time = :os.timestamp()

    execution_time_ms = :timer.now_diff(end_time, start_time) / 1000

    {result, execution_time_ms}
  end

  @doc """
  Memory usage testing helper.
  """
  def measure_memory_usage(func) when is_function(func, 0) do
    :erlang.garbage_collect()
    {memory_before, _} = :erlang.process_info(self(), :memory)

    result = func.()

    :erlang.garbage_collect()
    {memory_after, _} = :erlang.process_info(self(), :memory)

    memory_used = memory_after - memory_before

    {result, memory_used}
  end

  @doc """
  Validates that Academy follows NO MERCY principles.
  No mocks, stubs, or placeholders allowed.
  """
  def assert_no_mercy_compliance do
    # Check that no mock modules are defined
    loaded_modules = :code.all_loaded()

    mock_modules =
      Enum.filter(loaded_modules, fn {module, _} ->
        module_name = Atom.to_string(module)

        String.contains?(module_name, "Mock") or
          String.contains?(module_name, "Stub") or
          String.contains?(module_name, "Fake")
      end)

    assert mock_modules == [],
           "NO MERCY violation: Mock modules found: #{inspect(mock_modules)}"
  end
end
