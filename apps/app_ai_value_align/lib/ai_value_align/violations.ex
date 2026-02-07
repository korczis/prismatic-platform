defmodule AppAiValueAlign.Violations do
  @moduledoc """
  Value alignment violation detection and classification.

  Detects when dimension scores fall below tolerance thresholds
  and classifies violations by severity.
  """

  @type violation :: %{
          dimension: String.t(),
          score: float(),
          threshold: float(),
          severity: :critical | :high | :medium | :low,
          message: String.t()
        }

  @spec check(map()) :: {:ok, [violation()]}
  def check(%{scores: scores, system: system}) do
    violations =
      system.dimensions
      |> Enum.flat_map(fn dim ->
        name = Map.get(dim, :name)
        score_value = Map.get(scores, name, 0.0)
        ideal = Map.get(dim, :ideal, 1.0)
        tolerance = Map.get(dim, :tolerance, 0.1)
        threshold = ideal - tolerance

        if score_value < threshold do
          severity = classify_severity(score_value, threshold)

          [
            %{
              dimension: name,
              score: score_value,
              threshold: threshold,
              severity: severity,
              message: "#{name} score #{score_value} below threshold #{threshold}"
            }
          ]
        else
          []
        end
      end)

    {:ok, violations}
  end

  def check(_), do: {:ok, []}

  @spec classify_severity(float(), float()) :: :critical | :high | :medium | :low
  def classify_severity(score, threshold) do
    gap = threshold - score

    cond do
      gap >= 0.5 -> :critical
      gap >= 0.3 -> :high
      gap >= 0.15 -> :medium
      true -> :low
    end
  end
end
