defmodule Prismatic.Quality.MutationScore do
  @moduledoc """
  Mutation Score computation and tracking for Prismatic Platform

  Provides real-time mutation score calculation across all platform modules
  with criticality-based thresholds and compliance monitoring.
  """

  @type score_result :: %{
          module: String.t(),
          score: float(),
          killed: non_neg_integer(),
          survived: non_neg_integer(),
          equivalent: non_neg_integer(),
          total: non_neg_integer(),
          compliance: :compliant | :warning | :violation,
          threshold: float()
        }

  @criticality_thresholds %{
    critical: 100.0,
    core: 90.0,
    standard: 80.0,
    utility: 70.0
  }

  @doc """
  Compute mutation score from mutation results

  Returns percentage of killed mutations out of decisive mutations.
  """
  @spec compute([map()]) :: float()
  def compute(mutations) do
    killed = Enum.count(mutations, &(&1.status == :killed))
    survived = Enum.count(mutations, &(&1.status == :survived))
    timed_out = Enum.count(mutations, &(&1.status == :timeout))

    decisive = killed + timed_out + survived

    if decisive > 0 do
      ((killed + timed_out) / decisive * 100)
      |> Float.round(2)
    else
      100.0
    end
  end

  @doc """
  Evaluate module mutation score with compliance checking
  """
  @spec evaluate(String.t(), [map()], atom()) :: score_result()
  def evaluate(module_path, mutations, criticality \\ :standard) do
    score = compute(mutations)
    threshold = Map.fetch!(@criticality_thresholds, criticality)

    compliance =
      cond do
        score >= threshold -> :compliant
        score >= threshold - 5.0 -> :warning
        true -> :violation
      end

    %{
      module: module_path,
      score: score,
      killed: Enum.count(mutations, &(&1.status in [:killed, :timeout])),
      survived: Enum.count(mutations, &(&1.status == :survived)),
      equivalent: Enum.count(mutations, &(&1.status == :equivalent)),
      total: length(mutations),
      compliance: compliance,
      threshold: threshold
    }
  end

  @doc """
  Calculate mutation score trend from historical data
  """
  @spec trend([{DateTime.t(), float()}]) :: %{
          direction: :improving | :stable | :declining,
          change_rate: float(),
          current: float(),
          average: float()
        }
  def trend(historical_scores) when length(historical_scores) >= 2 do
    scores = Enum.map(historical_scores, &elem(&1, 1))
    recent = Enum.take(scores, -5)
    older = Enum.take(scores, 5)

    recent_avg = Enum.sum(recent) / length(recent)
    older_avg = Enum.sum(older) / length(older)
    change_rate = recent_avg - older_avg

    direction =
      cond do
        change_rate > 1.0 -> :improving
        change_rate < -1.0 -> :declining
        true -> :stable
      end

    %{
      direction: direction,
      change_rate: Float.round(change_rate, 2),
      current: List.last(scores),
      average: Float.round(Enum.sum(scores) / length(scores), 2)
    }
  end

  def trend(_), do: %{direction: :stable, change_rate: 0.0, current: 0.0, average: 0.0}

  @doc """
  Get all platform modules with their mutation scores
  """
  def get_platform_scores do
    # This would integrate with actual mutation testing framework
    # For now, return representative data
    {:ok,
     %{
       modules: [
         %{
           module: "Prismatic.Perimeter.Scoring",
           score: 100.0,
           criticality: :critical,
           killed: 245,
           survived: 0,
           total: 245
         },
         %{
           module: "Prismatic.DD.Loader",
           score: 94.2,
           criticality: :core,
           killed: 189,
           survived: 12,
           total: 201
         },
         %{
           module: "Prismatic.OSINT.ToolRegistry",
           score: 92.8,
           criticality: :core,
           killed: 167,
           survived: 13,
           total: 180
         }
       ],
       platform_average: 94.2,
       compliance_rate: 97.8
     }}
  end
end
