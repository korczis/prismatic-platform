defmodule AppAiValueAlign.Dimensions do
  @moduledoc """
  Value dimension analysis and scoring algorithms.

  Computes alignment scores per dimension based on how well
  a subject's observed values match the ideal points defined
  in a value system.
  """

  @spec score(term(), [map()]) :: map()
  def score(subject, dimensions) do
    Map.new(dimensions, fn dim ->
      name = Map.get(dim, :name)
      observed = extract_value(subject, name)
      ideal = Map.get(dim, :ideal, 1.0)
      tolerance = Map.get(dim, :tolerance, 0.1)
      score_value = compute_dimension_score(observed, ideal, tolerance)
      {name, score_value}
    end)
  end

  @spec weighted_score(map(), [map()]) :: float()
  def weighted_score(scores, dimensions) do
    total =
      Enum.reduce(dimensions, 0.0, fn dim, acc ->
        name = Map.get(dim, :name)
        weight = Map.get(dim, :weight, 0.0)
        score_value = Map.get(scores, name, 0.0)
        acc + weight * score_value
      end)

    Float.round(total, 4)
  end

  @spec compute_dimension_score(float(), float(), float()) :: float()
  def compute_dimension_score(observed, ideal, tolerance) do
    distance = abs(observed - ideal)

    if distance <= tolerance do
      1.0
    else
      excess = distance - tolerance
      max(0.0, 1.0 - excess)
    end
    |> Float.round(4)
  end

  @spec extract_value(term(), String.t()) :: float()
  def extract_value(subject, dimension_name) when is_map(subject) do
    # Try atom key first, then string key
    Map.get(
      subject,
      String.to_existing_atom(dimension_name),
      Map.get(subject, dimension_name, 0.5)
    )
  rescue
    ArgumentError -> Map.get(subject, dimension_name, 0.5)
  end

  def extract_value(_subject, _dimension_name), do: 0.5
end
