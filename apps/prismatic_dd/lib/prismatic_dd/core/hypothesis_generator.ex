defmodule PrismaticDd.Core.HypothesisGenerator do
  @moduledoc """
  Deterministic hypothesis generation for the Decision Core.

  Generates 3-5 competing hypotheses from a decision input. Each hypothesis
  represents a different interpretation, route, or answer to the decision
  problem. Generation is deterministic — same input always produces same
  hypotheses.

  ## Strategy

  For every decision input, generates at minimum:
  1. **Most Likely** - The straightforward positive interpretation
  2. **Alternative** - A plausible alternative interpretation
  3. **Contrary / Risk** - The failure or negative scenario

  Additional hypotheses are generated when structured_data contains
  enough fields to derive domain-specific alternatives.

  ## Design

  - Pure function: no side effects, no database access
  - Deterministic: same input → same output
  - Returns hypothesis attribute maps ready for changeset insertion
  """

  @doc """
  Generates hypothesis attribute maps from a decision input.

  Returns a list of maps with `:ordinal`, `:claim`, `:reasoning_summary`,
  `:assumptions`, `:supporting_signals`, and `:contradictory_signals`.

  ## Examples

      iex> generate(%{title: "Should we invest?", problem_statement: "Evaluate X", structured_data: %{}, constraints: %{}})
      [%{ordinal: 1, claim: "Proceed with ...", ...}, ...]

  """
  @spec generate(map()) :: [map()]
  def generate(%{} = input) do
    title = Map.get(input, :title, "") || ""
    problem = Map.get(input, :problem_statement, "") || ""
    structured = Map.get(input, :structured_data, %{}) || %{}
    constraints = Map.get(input, :constraints, %{}) || %{}

    base_hypotheses = [
      build_positive(title, problem, structured),
      build_alternative(title, problem, structured),
      build_contrary(title, problem, structured)
    ]

    additional = build_conditional(structured, constraints)

    (base_hypotheses ++ additional)
    |> Enum.with_index(1)
    |> Enum.map(fn {h, idx} -> Map.put(h, :ordinal, idx) end)
  end

  defp build_positive(title, problem, structured) do
    signals = extract_positive_signals(structured)

    %{
      claim: "Proceed: #{truncate(title, 80)} is the correct course of action",
      reasoning_summary:
        "The available data supports moving forward. The problem statement suggests a favorable outcome given current conditions.",
      assumptions: [
        "Available data is accurate and current",
        "No undiscovered blocking factors exist",
        "Current conditions remain stable"
      ],
      supporting_signals: signals ++ extract_from_text(problem, :positive),
      contradictory_signals: []
    }
  end

  defp build_alternative(title, _problem, structured) do
    %{
      claim: "Defer: #{truncate(title, 80)} should be delayed pending more information",
      reasoning_summary:
        "While the direction may be correct, there is insufficient data to commit with confidence. A deferral reduces downside risk.",
      assumptions: [
        "More information can be obtained in reasonable time",
        "Deferral does not eliminate the opportunity",
        "Current data has gaps or ambiguities"
      ],
      supporting_signals: extract_missing_data_signals(structured),
      contradictory_signals: ["Time pressure may prevent deferral"]
    }
  end

  defp build_contrary(title, _problem, _structured) do
    %{
      claim: "Reject: #{truncate(title, 80)} should not be pursued",
      reasoning_summary:
        "The risk/reward balance does not favor proceeding. Potential downsides outweigh expected benefits given available evidence.",
      assumptions: [
        "Risk assessment is accurate",
        "Alternative opportunities exist",
        "Downside scenarios are plausible"
      ],
      supporting_signals: ["Uncertainty in available data"],
      contradictory_signals: ["Potential upside if assumptions are wrong"]
    }
  end

  defp build_conditional(structured, constraints) do
    cond do
      map_size(constraints) > 0 and map_size(structured) > 2 ->
        constraint_keys = Map.keys(constraints) |> Enum.take(3) |> Enum.map(&to_string/1)

        [
          %{
            claim: "Conditional proceed: viable only if constraints are met",
            reasoning_summary:
              "Proceeding is justified if specific constraints are satisfied: #{Enum.join(constraint_keys, ", ")}.",
            assumptions: [
              "Constraints can be verified before commitment",
              "Partial constraint satisfaction is insufficient"
            ],
            supporting_signals: Enum.map(constraint_keys, &"Constraint defined: #{&1}"),
            contradictory_signals: ["Constraint verification may be costly"]
          }
        ]

      map_size(structured) > 3 ->
        data_keys = Map.keys(structured) |> Enum.take(4) |> Enum.map(&to_string/1)

        [
          %{
            claim: "Partial proceed: act on high-confidence subset of data",
            reasoning_summary:
              "Rich structured data suggests a phased approach. Act on verified fields (#{Enum.join(data_keys, ", ")}), defer on unverified.",
            assumptions: [
              "Partial action is viable",
              "Phased approach is operationally feasible"
            ],
            supporting_signals: Enum.map(data_keys, &"Data field available: #{&1}"),
            contradictory_signals: ["Partial action may lock in suboptimal path"]
          }
        ]

      true ->
        []
    end
  end

  defp extract_positive_signals(structured) when map_size(structured) == 0, do: []

  defp extract_positive_signals(structured) do
    structured
    |> Map.keys()
    |> Enum.take(3)
    |> Enum.map(&"Structured data available: #{&1}")
  end

  defp extract_missing_data_signals(structured) when map_size(structured) == 0 do
    ["No structured data provided"]
  end

  defp extract_missing_data_signals(structured) do
    count = map_size(structured)

    if count < 3 do
      ["Limited structured data (#{count} fields)"]
    else
      []
    end
  end

  defp extract_from_text(text, :positive) do
    cond do
      String.contains?(String.downcase(text), "opportunity") -> ["Problem mentions opportunity"]
      String.contains?(String.downcase(text), "growth") -> ["Problem mentions growth"]
      String.contains?(String.downcase(text), "benefit") -> ["Problem mentions benefit"]
      true -> []
    end
  end

  defp truncate(str, max) do
    if String.length(str) > max do
      [String.slice(str, 0, max), "..."] |> IO.iodata_to_binary()
    else
      str
    end
  end
end
