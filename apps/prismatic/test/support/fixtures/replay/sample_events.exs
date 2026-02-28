# Test fixtures for Prismatic.Replay module
#
# Provides deterministic test data for event replay testing.

defmodule Prismatic.ReplayFixtures do
  @moduledoc """
  Test fixtures for Replay module doctests and integration tests.
  """

  @doc """
  Generate a sample successful execution timeline with 3 events.
  """
  def sample_successful_timeline do
    %{
      run_id: "run_abc123",
      queue_item_uuid: "550e8400-e29b-41d4-a716-446655440000",
      started_at: ~U[2025-10-29 10:00:00Z],
      completed_at: ~U[2025-10-29 10:00:05Z],
      status: :completed,
      steps: [
        %{
          state: :started,
          timestamp: ~U[2025-10-29 10:00:00Z],
          data: %{
            queue_item_uuid: "550e8400-e29b-41d4-a716-446655440000",
            worker_id: "worker-1",
            priority: :normal,
            attempt: 1
          },
          duration_ms: nil
        },
        %{
          state: :step,
          timestamp: ~U[2025-10-29 10:00:02Z],
          data: %{
            payload: %{prompt: "Test prompt"},
            client: "test_client",
            source: "api"
          },
          duration_ms: 2000
        },
        %{
          state: :result,
          timestamp: ~U[2025-10-29 10:00:05Z],
          data: %{
            result: %{text: "Success response", tokens: 150},
            status: :success,
            latency_ms: 250
          },
          duration_ms: 3000
        }
      ],
      metrics: %{
        duration_ms: 5000,
        tokens_used: 150
      },
      metadata: %{
        source: "api",
        client: "test_client",
        priority: :normal,
        attempt: 1
      }
    }
  end

  @doc """
  Generate a sample failed execution timeline.
  """
  def sample_failed_timeline do
    %{
      run_id: "run_failed_456",
      queue_item_uuid: "550e8400-e29b-41d4-a716-446655440001",
      started_at: ~U[2025-10-29 10:00:00Z],
      completed_at: ~U[2025-10-29 10:00:03Z],
      status: :failed,
      steps: [
        %{
          state: :started,
          timestamp: ~U[2025-10-29 10:00:00Z],
          data: %{
            queue_item_uuid: "550e8400-e29b-41d4-a716-446655440001",
            worker_id: "worker-2",
            priority: :high,
            attempt: 2
          },
          duration_ms: nil
        },
        %{
          state: :result,
          timestamp: ~U[2025-10-29 10:00:03Z],
          data: %{
            error: "Connection timeout",
            status: :failed
          },
          duration_ms: 3000
        }
      ],
      metrics: %{
        duration_ms: 3000
      },
      metadata: %{
        source: "cli",
        client: "admin_client",
        priority: :high,
        attempt: 2
      }
    }
  end

  @doc """
  Generate a sample running (incomplete) timeline.
  """
  def sample_running_timeline do
    %{
      run_id: "run_running_789",
      queue_item_uuid: "550e8400-e29b-41d4-a716-446655440002",
      started_at: ~U[2025-10-29 10:00:00Z],
      completed_at: nil,
      status: :running,
      steps: [
        %{
          state: :started,
          timestamp: ~U[2025-10-29 10:00:00Z],
          data: %{
            queue_item_uuid: "550e8400-e29b-41d4-a716-446655440002",
            worker_id: "worker-3",
            priority: :low,
            attempt: 1
          },
          duration_ms: nil
        }
      ],
      metrics: %{
        duration_ms: nil
      },
      metadata: %{
        source: "scheduler",
        client: "background_job",
        priority: :low,
        attempt: 1
      }
    }
  end

  @doc """
  Generate a list of sample events for testing from_events/1.
  """
  def sample_events do
    [
      %{
        type: :start,
        timestamp: ~U[2025-10-29 10:00:00Z],
        data: %{run_id: "run_abc123", worker_id: "worker-1"}
      },
      %{
        type: :step,
        timestamp: ~U[2025-10-29 10:00:01Z],
        data: %{step: 1, action: "prompt_processing"}
      },
      %{
        type: :step,
        timestamp: ~U[2025-10-29 10:00:03Z],
        data: %{step: 2, action: "llm_request"}
      },
      %{
        type: :complete,
        timestamp: ~U[2025-10-29 10:00:05Z],
        data: %{status: :success, result: %{text: "Done"}}
      }
    ]
  end

  @doc """
  Generate events with missing required fields (for error testing).
  """
  def invalid_events do
    [
      %{type: :start, data: %{run_id: "test"}},
      # Missing timestamp
      %{timestamp: ~U[2025-10-29 10:00:01Z], data: %{}}
      # Missing type
    ]
  end

  @doc """
  Generate out-of-order events for testing sort logic.
  """
  def unordered_events do
    [
      %{
        type: :complete,
        timestamp: ~U[2025-10-29 10:00:05Z],
        data: %{status: :success}
      },
      %{
        type: :start,
        timestamp: ~U[2025-10-29 10:00:00Z],
        data: %{run_id: "run_unordered"}
      },
      %{
        type: :step,
        timestamp: ~U[2025-10-29 10:00:02Z],
        data: %{step: 1}
      }
    ]
  end

  @doc """
  Generate timeline for scoring tests.
  """
  def scoring_timeline do
    %{
      uuid: "scoring_test_123",
      status: :completed,
      steps: [
        %{
          started_at: ~U[2025-10-29 10:00:00Z],
          completed_at: ~U[2025-10-29 10:00:00.250Z]
        },
        %{
          started_at: ~U[2025-10-29 10:00:01Z],
          completed_at: ~U[2025-10-29 10:00:01.180Z]
        }
      ],
      response: %{
        text: "This is a well-formed response with appropriate length",
        tokens: 150
      },
      attempt: 1
    }
  end
end
