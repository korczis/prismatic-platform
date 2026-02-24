+++
title = "Learning Analytics"
weight = 50
[extra]
description = "Learning Analytics is the measurement, collection, analysis, and reporting of data about learners and their contexts to understand and optimize learning and the environments in which it occurs"
category = "learning"
related_terms = ["knowledge-check", "prerequisite", "progress", "learning-path", "kpi"]
tags = ["glossary", "learning-analytics", "education", "data-analysis", "academy", "learner-performance", "adaptive-learning"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "11 min"
difficulty = "intermediate"
quality_score = 84
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Learning analytics in Prismatic Academy uses real-time telemetry and knowledge check data to personalize learning paths and identify comprehension gaps"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["learning analytics", "educational data mining", "learner performance", "adaptive learning", "learning optimization", "educational metrics", "comprehension tracking"]
image = "/images/sections/glossary.png"
image_alt = "Learning Analytics - Prismatic Platform"
word_count = 920
see_also = ["academy", "capabilities", "architecture"]
+++

## Definition

Learning Analytics (LA) is the interdisciplinary field concerned with the measurement, collection, analysis, and reporting of data about learners and their contexts, with the purpose of understanding and optimizing learning and the environments in which it occurs. As defined by the Society for Learning Analytics Research (SoLAR), LA sits at the intersection of learning science, data science, and human-computer interaction. Unlike traditional educational assessment which measures outcomes at discrete points, LA operates continuously, capturing temporal patterns in learner behavior that reveal the process of learning, not just its results.

The core insight of learning analytics is that digital learning environments generate rich behavioral data -- click patterns, time on task, assessment responses, content navigation paths, collaboration patterns -- and this data, when properly analyzed, reveals actionable insights about learner engagement, comprehension, and risk of dropout that are invisible to instructors relying on periodic assessments alone.

## Technical Deep Dive

Learning analytics operates at four levels of increasing sophistication: descriptive (what happened -- completion rates, scores), diagnostic (why it happened -- correlation between time spent and performance), predictive (what will happen -- dropout risk models, performance forecasting), and prescriptive (what to do -- personalized recommendations, intervention triggers).

The technical infrastructure for LA requires event streaming, time-series storage, and real-time aggregation. Events are captured as structured telemetry: `{learner_id, topic_id, event_type, timestamp, metadata}`. Common metrics computed from raw events include: dwell time (time between page load and navigation away), interaction density (events per minute), revision patterns (repeated visits to the same content), assessment trajectory (score trends over sequential checks), and learning velocity (content units mastered per hour).

Predictive models in LA typically use logistic regression, decision trees, or neural networks trained on historical learner data to identify at-risk learners early. Feature engineering is domain-specific: in cybersecurity education, hands-on lab completion is a stronger predictor of certification success than lecture attendance; in programming education, compile frequency predicts grade better than time-on-task.

## Usage in Prismatic Platform

Prismatic Academy implements learning analytics through its ProgressTracker GenServer and Telemetry system. Every learner interaction generates telemetry events tagged with `[:prismatic_academy, :topic, :*]` namespaces. The ProgressTracker maintains per-learner state: completed topics, knowledge check scores, time spent per topic, and prerequisite satisfaction. The InterconnectionEngine (`:digraph`-based semantic linking GenServer) uses analytics data to weight recommendation edges -- topics that frequently follow successful completions of the current topic score higher in recommendations.

The Academy dashboard exposes analytics summaries: topic completion rates, average knowledge check scores, learner progression paths (visualized as Sankey diagrams), and content difficulty calibration (topics where average time exceeds expected reading time by more than 2x are flagged for content review). Session-level analytics track engagement decay curves to optimize topic length and knowledge check placement.

## Code Examples

```elixir
defmodule PrismaticAcademy.Analytics do
  @moduledoc "Learning analytics engine for Prismatic Academy."

  alias PrismaticAcademy.ProgressTracker

  @type learner_profile :: %{
    learner_id: String.t(),
    topics_completed: non_neg_integer(),
    avg_check_score: float(),
    total_time_minutes: non_neg_integer(),
    learning_velocity: float(),
    risk_level: :low | :medium | :high
  }

  @spec build_profile(String.t()) :: {:ok, learner_profile()} | {:error, :not_found}
  def build_profile(learner_id) do
    case ProgressTracker.get_progress(learner_id) do
      {:ok, progress} ->
        profile = %{
          learner_id: learner_id,
          topics_completed: length(progress.completed_topics),
          avg_check_score: compute_avg_score(progress.check_results),
          total_time_minutes: compute_total_time(progress.sessions),
          learning_velocity: compute_velocity(progress),
          risk_level: assess_risk(progress)
        }
        {:ok, profile}

      {:error, _} = error ->
        error
    end
  end

  @spec topic_difficulty_analysis(String.t()) :: map()
  def topic_difficulty_analysis(topic_id) do
    results = ProgressTracker.all_results_for_topic(topic_id)

    %{
      topic_id: topic_id,
      attempt_count: length(results),
      avg_score: compute_avg_score(results),
      avg_time_minutes: compute_avg_time(results),
      completion_rate: compute_completion_rate(results),
      difficulty_calibration: calibrate_difficulty(results)
    }
  end

  defp assess_risk(progress) do
    cond do
      progress.consecutive_failures >= 3 -> :high
      progress.days_since_last_activity > 14 -> :high
      progress.avg_score < 0.6 -> :medium
      true -> :low
    end
  end

  defp compute_avg_score([]), do: 0.0
  defp compute_avg_score(results) do
    results |> Enum.map(& &1.score) |> Enum.sum() |> Kernel./(length(results))
  end

  defp compute_velocity(progress), do: progress.topics_per_week
  defp compute_total_time(sessions), do: sessions |> Enum.map(& &1.duration_min) |> Enum.sum()
  defp compute_completion_rate(results), do: Enum.count(results, & &1.completed) / max(length(results), 1)
  defp calibrate_difficulty(results), do: if(compute_avg_score(results) < 0.5, do: :too_hard, else: :appropriate)
end
```

## Best Practices

Capture events at the finest granularity available and aggregate later -- you cannot reconstruct granular data from pre-aggregated metrics. Anonymize learner data for aggregate reporting while maintaining identifiable records only for personalized recommendations with consent. Use A/B testing on content variations and measure the impact through analytics rather than subjective feedback. Alert content authors when topic analytics show anomalies (completion rate below 40%, average time 3x expected). Store analytics events in append-only time-series storage for reproducible longitudinal analysis. Separate real-time dashboards (last 24 hours, approximate) from analytical reports (full history, exact) to balance latency and accuracy.

## Related Terms

- [Knowledge Check](@/glossary/knowledge-check.md) -- assessment mechanism that generates analytics data
- **Prerequisite** -- dependency that analytics helps optimize
- **Progress** -- learner advancement measured by analytics
- [KPI](@/glossary/kpi.md) -- key indicators derived from learning analytics

## See Also

- [Academy](/academy/) -- the learning platform generating analytics data
- [Capabilities](/capabilities/) -- platform analytical capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
