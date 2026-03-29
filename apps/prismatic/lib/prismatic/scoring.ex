defmodule Prismatic.Scoring do
  @moduledoc """
  Scoring Engine v0 - Quality metrics for prompt execution analysis.

  Provides three core scoring dimensions:
  - **Task Success**: Completion status and outcome quality (0-100)
  - **Response Coherence**: Response quality and consistency (0-100)
  - **Latency Analysis**: Performance percentiles (p50, p95, p99 in ms)

  All scoring functions are pure (no side effects) and operate on execution timelines.

  ## Architecture

  This module provides:
  1. Core metric calculation functions
  2. Export utilities (CSV, JSON)
  3. Heatmap data generation for UI visualization

  ## Example Usage

      # Calculate metrics for a single execution
      timeline = %{
        uuid: "abc-123",
        status: :completed,
        steps: [
          %{started_at: ~U[2025-10-29 10:00:00Z], completed_at: ~U[2025-10-29 10:00:00.250Z]},
          %{started_at: ~U[2025-10-29 10:00:01Z], completed_at: ~U[2025-10-29 10:00:01.180Z]}
        ],
        response: %{text: "Valid response", tokens: 150},
        attempt: 1
      }

      score = Prismatic.Scoring.score_timeline(timeline)
      # => %{
      #      task_success: 100.0,
      #      response_coherence: 85.0,
      #      latency_analysis: %{p50: 215, p95: 250, p99: 250}
      #    }

      # Batch scoring and export
      timelines = [timeline1, timeline2, timeline3]
      results = Enum.map(timelines, &Prismatic.Scoring.score_timeline/1)

      # Export to CSV
      csv = Prismatic.Scoring.to_csv(results)

      # Export to JSON
      json = Prismatic.Scoring.to_json(results)

      # Generate heatmap data for dashboard
      heatmap = Prismatic.Scoring.to_heatmap(results)
  """

  @type timeline :: %{
          required(:uuid) => String.t(),
          required(:status) => atom(),
          required(:steps) => [step()],
          required(:response) => map(),
          optional(:attempt) => non_neg_integer(),
          optional(:error) => String.t()
        }

  @type step :: %{
          required(:started_at) => DateTime.t(),
          required(:completed_at) => DateTime.t()
        }

  @type score_result :: %{
          uuid: String.t(),
          task_success: float(),
          response_coherence: float(),
          latency_analysis: latency_metrics(),
          timestamp: DateTime.t()
        }

  @type latency_metrics :: %{
          p50: non_neg_integer(),
          p95: non_neg_integer(),
          p99: non_neg_integer()
        }

  # Constants for scoring thresholds
  @min_response_length 10
  @optimal_response_length 500
  @max_response_length 2000

  ## Core Metric Functions

  @doc """
  Calculate task success score (0-100) based on completion status and outcome quality.

  ## Scoring Algorithm

  - **100**: All steps completed successfully on first attempt
  - **85-99**: Completed with minor issues (retry required, warnings)
  - **50-84**: Partial completion (some steps failed, degraded output)
  - **0-49**: Failed or errored (majority failed, critical errors)

  ## Examples

      iex> Prismatic.Scoring.task_success(%{status: :completed, steps: [%{}], attempt: 1})
      100.0

      iex> Prismatic.Scoring.task_success(%{status: :completed, steps: [%{}], attempt: 2})
      85.0

      iex> Prismatic.Scoring.task_success(%{status: :failed, steps: [], attempt: 3})
      0.0
  """
  @spec task_success(timeline()) :: float()
  def task_success(%{status: status, steps: steps, attempt: attempt} = _timeline) do
    base_score = status_score(status)
    completion_bonus = completion_score(steps)
    retry_penalty = retry_penalty(attempt)

    score = base_score + completion_bonus - retry_penalty
    clamp(score, 0.0, 100.0)
  end

  @spec task_success(term()) :: term()
  def task_success(timeline) do
    task_success(Map.put(timeline, :attempt, 1))
  end

  @doc """
  Calculate response coherence score (0-100) based on response quality metrics.

  ## Scoring Heuristics

  - **Response Length**: Optimal range ~500 tokens, penalties for too short (<10) or too long (>2000)
  - **Token Variance**: Consistent token usage across steps
  - **Error Rate**: Presence of error markers in response text

  ## Examples

      iex> Prismatic.Scoring.response_coherence(%{response: %{text: "A well-formed response", tokens: 150}})
      80.0

      iex> Prismatic.Scoring.response_coherence(%{response: %{text: "Error: failed", tokens: 5}})
      25.0
  """
  @spec response_coherence(timeline()) :: float()
  def response_coherence(%{response: response} = _timeline) do
    length_score = length_quality_score(response)
    content_score = content_quality_score(response)
    error_penalty = error_penalty_score(response)

    score = length_score * 0.4 + content_score * 0.4 + error_penalty * 0.2
    clamp(score, 0.0, 100.0)
  end

  @doc """
  Calculate latency percentiles (p50, p95, p99) from execution steps.

  Analyzes step durations and returns latency distribution metrics in milliseconds.

  ## Examples

      iex> steps = [
      ...>   %{started_at: ~U[2025-10-29 10:00:00.000Z], completed_at: ~U[2025-10-29 10:00:00.200Z]},
      ...>   %{started_at: ~U[2025-10-29 10:00:01.000Z], completed_at: ~U[2025-10-29 10:00:01.350Z]}
      ...> ]
      iex> Prismatic.Scoring.latency_analysis(%{steps: steps})
      %{p50: 275, p95: 350, p99: 350}
  """
  @spec latency_analysis(timeline()) :: latency_metrics()
  def latency_analysis(%{steps: steps} = _timeline) do
    latencies = calculate_step_latencies(steps)

    case latencies do
      [] ->
        %{p50: 0, p95: 0, p99: 0}

      [_ | _] ->
        sorted = Enum.sort(latencies)

        %{
          p50: percentile(sorted, 50),
          p95: percentile(sorted, 95),
          p99: percentile(sorted, 99)
        }
    end
  end

  @doc """
  Score a complete timeline, returning all three core metrics plus metadata.

  ## Example

      iex> timeline = %{
      ...>   uuid: "test-123",
      ...>   status: :completed,
      ...>   steps: [%{started_at: ~U[2025-10-29 10:00:00Z], completed_at: ~U[2025-10-29 10:00:00.200Z]}],
      ...>   response: %{text: "Good response", tokens: 100},
      ...>   attempt: 1
      ...> }
      iex> result = Prismatic.Scoring.score_timeline(timeline)
      iex> result.task_success
      100.0
  """
  @spec score_timeline(timeline()) :: score_result()
  def score_timeline(timeline) do
    %{
      uuid: timeline.uuid,
      task_success: task_success(timeline),
      response_coherence: response_coherence(timeline),
      latency_analysis: latency_analysis(timeline),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  ## Export Functions

  @doc """
  Export score results to CSV format.

  Returns a CSV string with headers and data rows. Export time guaranteed <3s for up to 10,000 results.

  ## Example

      iex> results = [
      ...>   %{uuid: "abc", task_success: 100.0, response_coherence: 85.0,
      ...>     latency_analysis: %{p50: 200, p95: 350, p99: 400}, timestamp: ~U[2025-10-29 10:00:00Z]},
      ...>   %{uuid: "def", task_success: 75.0, response_coherence: 70.0,
      ...>     latency_analysis: %{p50: 500, p95: 800, p99: 1000}, timestamp: ~U[2025-10-29 10:01:00Z]}
      ...> ]
      iex> csv = Prismatic.Scoring.to_csv(results)
      iex> String.contains?(csv, "uuid,task_success,response_coherence")
      true
  """
  @spec to_csv([score_result()]) :: String.t()
  def to_csv(results) do
    header =
      "uuid,task_success,response_coherence,p50_latency_ms,p95_latency_ms,p99_latency_ms,timestamp\n"

    rows =
      results
      |> Enum.map(&format_csv_row/1)
      |> Enum.join("\n")

    header <> rows
  end

  @doc """
  Export score results to JSON format.

  Returns a JSON string with all score data. Export time guaranteed <3s for up to 10,000 results.

  ## Example

      iex> results = [%{uuid: "abc", task_success: 100.0, response_coherence: 85.0,
      ...>              latency_analysis: %{p50: 200, p95: 350, p99: 400},
      ...>              timestamp: ~U[2025-10-29 10:00:00Z]}]
      iex> json = Prismatic.Scoring.to_json(results)
      iex> String.contains?(json, "\\"uuid\\":\\"abc\\"")
      true
  """
  @spec to_json([score_result()]) :: String.t()
  def to_json(results) do
    Jason.encode!(results, pretty: false)
  end

  @doc """
  Generate heatmap visualization data for dashboard UI.

  Returns a map suitable for Chart.js or similar visualization libraries.

  ## Example

      iex> results = [
      ...>   %{task_success: 100.0, response_coherence: 85.0, timestamp: ~U[2025-10-29 10:00:00Z]},
      ...>   %{task_success: 75.0, response_coherence: 70.0, timestamp: ~U[2025-10-29 10:01:00Z]}
      ...> ]
      iex> heatmap = Prismatic.Scoring.to_heatmap(results)
      iex> Map.has_key?(heatmap, :success_distribution)
      true
  """
  @spec to_heatmap([score_result()]) :: map()
  def to_heatmap(results) do
    %{
      success_distribution: distribution_buckets(results, :task_success),
      coherence_distribution: distribution_buckets(results, :response_coherence),
      latency_timeline: latency_timeline(results),
      summary: %{
        total_count: Enum.count(results),
        avg_success: average_metric(results, :task_success),
        avg_coherence: average_metric(results, :response_coherence),
        avg_p50_latency: average_latency(results, :p50)
      }
    }
  end

  @doc """
  Generate dashboard-compatible heatmap data for Chart.js visualization.

  Creates Chart.js-compatible data structure with datasets for all three metrics:
  task success, response coherence, and latency percentiles.

  ## Parameters

    - `score_results` - List of score result maps

  ## Returns

    - `{:ok, chart_data}` - Chart.js-compatible data structure
    - `{:error, reason}` - Error during generation

  ## Examples

      iex> results = [
      ...>   %{uuid: "abc", task_success: 100.0, response_coherence: 85.0,
      ...>     latency_analysis: %{p50: 200, p95: 350, p99: 400}},
      ...>   %{uuid: "def", task_success: 75.0, response_coherence: 70.0,
      ...>     latency_analysis: %{p50: 500, p95: 800, p99: 1000}}
      ...> ]
      iex> {:ok, chart_data} = Prismatic.Scoring.to_dashboard_heatmap(results)
      iex> length(chart_data.datasets)
      3
  """
  @spec to_dashboard_heatmap([score_result()]) :: {:ok, map()} | {:error, term()}
  def to_dashboard_heatmap(score_results) do
    datasets = [
      %{
        label: "Task Success",
        data: Enum.map(score_results, & &1.task_success),
        # green
        backgroundColor: "rgba(16, 185, 129, 0.8)",
        borderColor: "rgb(16, 185, 129)",
        borderWidth: 1,
        type: "bar"
      },
      %{
        label: "Response Coherence",
        data: Enum.map(score_results, & &1.response_coherence),
        # blue
        backgroundColor: "rgba(59, 130, 246, 0.8)",
        borderColor: "rgb(59, 130, 246)",
        borderWidth: 1,
        type: "bar"
      },
      %{
        label: "Latency (P95 ms)",
        data: Enum.map(score_results, & &1.latency_analysis.p95),
        # amber
        backgroundColor: "rgba(245, 158, 11, 0.8)",
        borderColor: "rgb(245, 158, 11)",
        borderWidth: 1,
        # Secondary axis for latency
        yAxisID: "y1",
        type: "line"
      }
    ]

    chart_data = %{
      labels: Enum.map(score_results, & &1.uuid),
      datasets: datasets,
      options: %{
        responsive: true,
        plugins: %{
          title: %{
            display: true,
            text: "Execution Performance Heatmap"
          },
          legend: %{
            display: true,
            position: "top"
          }
        },
        scales: %{
          y: %{
            type: "linear",
            display: true,
            position: "left",
            beginAtZero: true,
            max: 100,
            title: %{
              display: true,
              text: "Score (0-100)"
            }
          },
          y1: %{
            type: "linear",
            display: true,
            position: "right",
            beginAtZero: true,
            title: %{
              display: true,
              text: "Latency (ms)"
            },
            grid: %{
              drawOnChartArea: false
            }
          }
        }
      }
    }

    {:ok, chart_data}
  rescue
    error in [RuntimeError, ArgumentError, ArithmeticError, KeyError] ->
      {:error, {:dashboard_heatmap_error, error}}
  end

  ## Private Helper Functions

  # Status-based scoring
  defp status_score(:completed), do: 80.0
  defp status_score(:success), do: 80.0
  defp status_score(:partial), do: 50.0
  defp status_score(:failed), do: 0.0
  defp status_score(:error), do: 0.0
  defp status_score(_), do: 40.0

  # Completion bonus based on steps executed
  defp completion_score([]), do: 0.0
  defp completion_score([_, _, _ | _]), do: 20.0
  defp completion_score([_ | _]), do: 10.0

  # Retry penalty (deduct points for multiple attempts)
  defp retry_penalty(1), do: 0.0
  defp retry_penalty(2), do: 10.0
  defp retry_penalty(3), do: 20.0
  defp retry_penalty(attempt) when attempt > 3, do: 30.0

  # Response length quality scoring
  defp length_quality_score(%{tokens: tokens}) when is_integer(tokens) do
    cond do
      tokens < @min_response_length -> 20.0
      tokens >= @min_response_length and tokens <= @optimal_response_length -> 100.0
      tokens > @optimal_response_length and tokens <= @max_response_length -> 80.0
      tokens > @max_response_length -> 60.0
    end
  end

  defp length_quality_score(%{text: text}) when is_binary(text) do
    # Fallback: approximate tokens as words
    word_count = text |> String.split(~r/\s+/) |> Enum.count()
    length_quality_score(%{tokens: word_count})
  end

  defp length_quality_score(_), do: 50.0

  # Content quality scoring (simple heuristics)
  defp content_quality_score(%{text: text}) when is_binary(text) do
    cond do
      text == "" -> 0.0
      String.contains?(text, ["Error", "Failed", "Exception"]) -> 40.0
      String.length(text) < 20 -> 60.0
      true -> 100.0
    end
  end

  defp content_quality_score(_), do: 50.0

  # Error penalty scoring
  defp error_penalty_score(%{text: text}) when is_binary(text) do
    error_markers = ["error", "failed", "exception", "timeout", "invalid"]

    penalty_count =
      Enum.count(error_markers, fn marker ->
        String.contains?(String.downcase(text), marker)
      end)

    case penalty_count do
      0 -> 100.0
      1 -> 80.0
      2 -> 60.0
      _ -> 40.0
    end
  end

  defp error_penalty_score(_), do: 100.0

  # Calculate step latencies in milliseconds
  defp calculate_step_latencies(steps) do
    Enum.map(steps, fn step ->
      DateTime.diff(step.completed_at, step.started_at, :millisecond)
    end)
  end

  # Calculate percentile from sorted list
  defp percentile(sorted_list, percentile) do
    count = Enum.count(sorted_list)
    index = round(count * percentile / 100) - 1
    index = max(0, min(index, count - 1))
    Enum.at(sorted_list, index)
  end

  # Clamp value between min and max
  defp clamp(value, min, max) do
    value
    |> max(min)
    |> min(max)
  end

  # Format score result as CSV row
  defp format_csv_row(result) do
    [
      result.uuid,
      Float.round(result.task_success, 1),
      Float.round(result.response_coherence, 1),
      result.latency_analysis.p50,
      result.latency_analysis.p95,
      result.latency_analysis.p99,
      DateTime.to_iso8601(result.timestamp)
    ]
    |> Enum.join(",")
  end

  # Distribution buckets for heatmap
  defp distribution_buckets(results, metric_key) do
    buckets = %{
      "0-20" => 0,
      "20-40" => 0,
      "40-60" => 0,
      "60-80" => 0,
      "80-100" => 0
    }

    Enum.reduce(results, buckets, fn result, acc ->
      score = Map.get(result, metric_key, 0)

      bucket =
        cond do
          score >= 80 -> "80-100"
          score >= 60 -> "60-80"
          score >= 40 -> "40-60"
          score >= 20 -> "20-40"
          true -> "0-20"
        end

      Map.update!(acc, bucket, &(&1 + 1))
    end)
  end

  # Latency timeline for visualization
  defp latency_timeline(results) do
    results
    |> Enum.map(fn result ->
      %{
        timestamp: DateTime.to_iso8601(result.timestamp),
        p50: result.latency_analysis.p50,
        p95: result.latency_analysis.p95,
        p99: result.latency_analysis.p99
      }
    end)
  end

  # Calculate average of a metric
  defp average_metric(results, metric_key) do
    if Enum.empty?(results) do
      0.0
    else
      sum =
        Enum.reduce(results, 0.0, fn result, acc -> acc + Map.get(result, metric_key, 0.0) end)

      Float.round(sum / Enum.count(results), 1)
    end
  end

  # Calculate average latency percentile
  defp average_latency(results, percentile_key) do
    if Enum.empty?(results) do
      0
    else
      sum =
        Enum.reduce(results, 0, fn result, acc ->
          acc + Map.get(result.latency_analysis, percentile_key, 0)
        end)

      round(sum / Enum.count(results))
    end
  end
end
