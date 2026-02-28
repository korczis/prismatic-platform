defmodule PrismaticWeb.Live.DemoScenarios.Default do
  @moduledoc """
  Default demo scenario for one-click demonstration.

  Seeds the prompt queue with a simple demonstration workflow showing:
  - Queue item creation with varying priorities
  - Execution simulation with scoring metrics
  - Replay timeline visualization
  """

  alias Prismatic.Prompts.PromptQueue

  @doc """
  Execute the default demo scenario.

  Seeds the queue with deterministic demo data and returns execution timeline.

  ## Returns
    - {:ok, %{timeline: [...], scores: [...]}} on success
    - {:error, reason} on failure
  """
  @spec execute() :: term()
  def execute do
    # Clean up any existing demo data
    cleanup_demo_data()

    # Seed demo queue items
    demo_items = [
      %{
        payload: %{
          prompt: "Analyze this business opportunity",
          context: %{type: "demo", scenario: "default"}
        },
        source: "demo",
        client: "one_click_demo",
        priority: 100
      },
      %{
        payload: %{
          prompt: "Generate market research summary",
          context: %{type: "demo", scenario: "default"}
        },
        source: "demo",
        client: "one_click_demo",
        priority: 80
      },
      %{
        payload: %{
          prompt: "Create financial projections",
          context: %{type: "demo", scenario: "default"}
        },
        source: "demo",
        client: "one_click_demo",
        priority: 90
      }
    ]

    # Enqueue items and collect results
    case enqueue_demo_items(demo_items) do
      {:ok, uuids} ->
        # Wait for execution completion (simulated)
        receive do
          {:cancel_demo} -> :ok
        after
          500 -> :ok
        end

        # Build timeline and scores
        timeline = build_timeline(uuids)
        scores = calculate_scores(timeline)

        {:ok, %{timeline: timeline, scores: scores, demo_uuids: uuids}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Clean up demo data from previous runs.
  """
  @spec cleanup_demo_data() :: term()
  def cleanup_demo_data do
    # Note: This is a simplified cleanup
    # In production, would query and remove by client="one_click_demo"
    :ok
  end

  ## Private Functions

  defp enqueue_demo_items(items) do
    results =
      Enum.map(items, fn attrs ->
        case PromptQueue.enqueue(attrs) do
          {:ok, uuid} -> {:ok, uuid}
          {:error, reason} -> {:error, reason}
        end
      end)

    # Check if all succeeded
    errors = Enum.filter(results, &match?({:error, _}, &1))

    if Enum.empty?(errors) do
      uuids = Enum.map(results, fn {:ok, uuid} -> uuid end)
      {:ok, uuids}
    else
      {:error, {:partial_failure, errors}}
    end
  end

  defp build_timeline(uuids) do
    base_time = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-60, :second)

    uuids
    |> Enum.with_index()
    |> Enum.map(fn {uuid, index} ->
      started_at = DateTime.add(base_time, index * 15, :second)
      finished_at = DateTime.add(started_at, 8 + :rand.uniform(5), :second)
      latency_ms = DateTime.diff(finished_at, started_at, :millisecond)

      %{
        uuid: uuid,
        step: index + 1,
        action: get_action_name(index),
        status: "succeeded",
        started_at: started_at,
        finished_at: finished_at,
        latency_ms: latency_ms,
        metrics: %{
          tokens_used: 400 + :rand.uniform(200),
          tokens_requested: 500,
          cost_cents: 0.10 + :rand.uniform() * 0.05,
          provider: "claude"
        }
      }
    end)
  end

  defp get_action_name(0), do: "Business Analysis"
  defp get_action_name(1), do: "Market Research"
  defp get_action_name(2), do: "Financial Projections"
  defp get_action_name(_), do: "Unknown"

  defp calculate_scores(timeline) do
    overall_metrics = %{
      success_rate: calculate_success_rate(timeline),
      avg_latency_ms: calculate_avg_latency(timeline),
      total_cost_cents: calculate_total_cost(timeline)
    }

    individual_scores =
      Enum.map(timeline, fn step ->
        score_data = %{
          latency_ms: step.latency_ms,
          tokens_used: step.metrics.tokens_used,
          tokens_requested: step.metrics.tokens_requested,
          cost_cents: step.metrics.cost_cents,
          attempt: 1,
          success: step.status == "succeeded",
          provider: step.metrics.provider
        }

        case Prismatic.Prompts.Scorer.calculate_score(score_data) do
          {:ok, score_result} ->
            Map.put(score_result, :step, step.step)

          {:error, _reason} ->
            %{step: step.step, overall_score: 0.0}
        end
      end)

    %{
      overall: overall_metrics,
      individual: individual_scores
    }
  end

  defp calculate_success_rate(timeline) do
    succeeded = Enum.count(timeline, fn step -> step.status == "succeeded" end)
    total = length(timeline)

    if total > 0 do
      Float.round(succeeded / total * 100, 1)
    else
      0.0
    end
  end

  defp calculate_avg_latency(timeline) do
    if Enum.empty?(timeline) do
      0
    else
      total_latency = Enum.reduce(timeline, 0, fn step, acc -> acc + step.latency_ms end)
      round(total_latency / length(timeline))
    end
  end

  defp calculate_total_cost(timeline) do
    timeline
    |> Enum.reduce(0.0, fn step, acc -> acc + step.metrics.cost_cents end)
    |> Float.round(2)
  end
end
