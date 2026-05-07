defmodule PrismaticAcademy.IntegrationHelpers do
  @moduledoc """
  Helper functions for Academy integration tests.

  Provides utilities for testing cross-system integrations between
  Academy, Labs, Glossary, and DD systems following NMND doctrine.
  """

  import ExUnit.Assertions
  alias PrismaticAcademy.{InterconnectionEngine, TopicRegistry}

  @doc """
  Creates a test topic for integration testing.
  """
  def create_test_topic(slug \\ "test-topic") do
    config = %{
      slug: slug,
      title: "Test Integration Topic",
      description: "A topic for testing integrations",
      category: :osint,
      difficulty: :intermediate,
      estimated_duration: 45,
      lab_type: "playbook",
      interconnections: %{
        labs: ["test-lab-1", "test-lab-2"],
        glossary: ["osint", "intelligence", "synthesis"],
        related_topics: ["related-topic-1"],
        prerequisites: ["prereq-topic-1"]
      },
      content_sections: ["overview", "methodology", "exercises"],
      learning_objectives: ["Understand integration patterns", "Apply cross-system workflows"],
      evidence_types: ["signal_correlation", "confidence_assessment"],
      success_criteria: %{
        min_confidence: 0.7,
        required_evidence: 3,
        completion_threshold: 0.8
      }
    }

    # Mock topic module for testing
    defmodule TestTopicModule do
      @moduledoc false
      @behaviour PrismaticAcademy.Topic

      @config config

      def get_config, do: @config

      def get_content do
        %{
          overview: "Test topic overview content",
          methodology: "Test methodology content",
          exercises: "Test exercises content"
        }
      end

      def get_exercises do
        [
          %{
            id: "exercise-1",
            title: "Test Exercise 1",
            type: "signal_analysis",
            description: "Analyze test signals"
          }
        ]
      end

      def get_interactive_components do
        %{
          signalMatrix: %{
            type: "alpine_js",
            config: %{signals: 3, thresholds: [0.5, 0.7, 0.9]}
          }
        }
      end

      def get_assessments do
        [
          %{
            id: "assessment-1",
            type: "confidence_rating",
            question: "Rate your confidence in the analysis"
          }
        ]
      end
    end

    {config, TestTopicModule}
  end

  @doc """
  Creates a test session for integration testing.
  """
  def create_test_session(user_id \\ "test-user-123", case_slug \\ "test-topic") do
    session_id = "academy_test_#{:rand.uniform(100_000)}"

    %{
      session_id: session_id,
      user_id: user_id,
      case_slug: case_slug,
      status: :active,
      started_at: DateTime.utc_now(),
      evidence: [],
      progress: %{
        completion_percentage: 0.0,
        current_step: 1,
        confidence_evolution: []
      }
    }
  end

  @doc """
  Creates test evidence for integration testing.
  """
  def create_test_evidence(type \\ "signal_correlation", confidence \\ 0.8) do
    %{
      type: type,
      confidence: confidence,
      data: %{
        source: "integration_test",
        timestamp: DateTime.utc_now(),
        findings: "Test evidence findings"
      },
      metadata: %{
        test_case: true,
        created_by: "integration_test"
      }
    }
  end

  @doc """
  Waits for a GenServer to be started and initialized.
  """
  def wait_for_genserver(name, timeout \\ 5_000) do
    start_time = System.monotonic_time(:millisecond)

    wait_loop = fn wait_fn ->
      if System.monotonic_time(:millisecond) - start_time > timeout do
        raise "Timeout waiting for GenServer #{inspect(name)}"
      end

      case GenServer.whereis(name) do
        nil ->
          Process.sleep(10)
          wait_fn.(wait_fn)

        pid when is_pid(pid) ->
          # Additional check to ensure it's actually responding
          try do
            GenServer.call(pid, :ping, 100)
          rescue
            _ ->
              Process.sleep(10)
              wait_fn.(wait_fn)
          else
            _ -> pid
          end
      end
    end

    wait_loop.(wait_loop)
  end

  @doc """
  Asserts that a topic is properly registered in the TopicRegistry.
  """
  def assert_topic_registered(slug) do
    case TopicRegistry.get_topic(slug) do
      {:ok, topic} ->
        assert topic.slug == slug
        topic

      {:error, :not_found} ->
        flunk("Topic #{slug} not found in registry")

      error ->
        flunk("Unexpected error getting topic #{slug}: #{inspect(error)}")
    end
  end

  @doc """
  Asserts that interconnections exist between topics.
  """
  def assert_interconnections_exist(source_slug, target_slug) do
    case InterconnectionEngine.get_connections(source_slug, 50) do
      connections when is_list(connections) ->
        found =
          Enum.any?(connections, fn conn ->
            Map.get(conn, :target_slug) == target_slug or
              Map.get(conn, :slug) == target_slug
          end)

        if not found do
          flunk("No interconnection found from #{source_slug} to #{target_slug}")
        end

        connections

      error ->
        flunk("Failed to get interconnections for #{source_slug}: #{inspect(error)}")
    end
  end

  @doc """
  Simulates Labs integration response.
  """
  def mock_labs_response(session_id) do
    %{
      session_id: session_id,
      status: "success",
      output_data: %{
        execution_type: "template_render",
        results: %{
          analysis_confidence: 0.85,
          findings: ["Finding 1", "Finding 2"],
          recommendations: ["Recommendation 1"]
        },
        metadata: %{
          execution_time: 1.5,
          resources_used: ["whois", "dns_lookup"]
        }
      },
      execution_time: 1.5
    }
  end

  @doc """
  Simulates Glossary integration response.
  """
  def mock_glossary_response(term) do
    %{
      term: term,
      definition: "Test definition for #{term}",
      category: "osint",
      related_terms: ["related-term-1", "related-term-2"],
      confidence: 0.9,
      sources: ["test-source-1"]
    }
  end

  @doc """
  Creates a minimal test environment for Academy components.
  """
  def setup_test_environment do
    # Ensure critical GenServers are running
    unless GenServer.whereis(TopicRegistry) do
      {:ok, _} = TopicRegistry.start_link([])
    end

    unless GenServer.whereis(InterconnectionEngine) do
      {:ok, _} = InterconnectionEngine.start_link([])
    end

    # Wait for initialization
    wait_for_genserver(TopicRegistry)
    wait_for_genserver(InterconnectionEngine)

    :ok
  end

  @doc """
  Cleans up test environment.
  """
  def cleanup_test_environment do
    # Clean up any test data in ETS tables if needed
    try do
      :ets.delete_all_objects(:academy_topics)
      :ets.delete_all_objects(:academy_interconnections)
      :ets.delete_all_objects(:academy_search_index)
    rescue
      _ -> :ok
    end

    :ok
  end

  @doc """
  Asserts that a chart update event was fired.
  """
  def assert_chart_update_event(test_pid, evidence) do
    assert_receive {:chart_update, ^test_pid, chart_evidence}, 5_000
    assert chart_evidence.confidence == evidence.confidence
    assert chart_evidence.type == evidence.type
  end

  @doc """
  Creates test chart.js hook data.
  """
  def create_test_chart_data(evidence_list \\ []) do
    %{
      labels: Enum.map(evidence_list, &DateTime.to_time(&1.timestamp || DateTime.utc_now())),
      datasets: [
        %{
          label: "Confidence Evolution",
          data: Enum.map(evidence_list, &(&1.confidence || 0.5)),
          borderColor: "rgb(75, 192, 192)",
          backgroundColor: "rgba(75, 192, 192, 0.2)",
          tension: 0.1
        }
      ]
    }
  end

  @doc """
  Simulates Alpine.js component interaction.
  """
  def simulate_alpine_interaction(component, action, data \\ %{}) do
    %{
      component: component,
      action: action,
      data: data,
      timestamp: DateTime.utc_now(),
      test_mode: true
    }
  end

  @doc """
  Validates NMND compliance for test data.
  """
  def assert_nmnd_compliance(data) do
    # No placeholders, stubs, or TODO items
    refute String.contains?(inspect(data), "TODO"), "NMND violation: TODO found in data"
    refute String.contains?(inspect(data), "FIXME"), "NMND violation: FIXME found in data"
    refute String.contains?(inspect(data), "stub"), "NMND violation: stub found in data"

    refute String.contains?(inspect(data), "mock"),
           "NMND violation: mock found in data (use real implementations)"

    # All required fields should be present
    if is_map(data) do
      refute Enum.any?(Map.values(data), &is_nil/1), "NMND violation: nil values found"
    end

    :ok
  end
end
