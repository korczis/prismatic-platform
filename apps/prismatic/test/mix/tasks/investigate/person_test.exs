defmodule Mix.Tasks.Investigate.PersonTest do
  @moduledoc """
  Regression (GitLab #2094): a person investigation can now report the risk
  level `:incomplete` and carry lookup errors as tuples. The task had no clause
  for `:incomplete` (FunctionClauseError) and `--format json` raised on a
  tuple, so every incomplete report crashed the task.
  """
  use ExUnit.Case, async: true

  alias Mix.Tasks.Investigate.Person

  doctest Mix.Tasks.Investigate.Person

  @levels [:minimal, :low, :incomplete, :medium, :high, :critical]

  describe "json_safe/1" do
    test "an incomplete report with tuple reasons encodes as JSON" do
      report = %{
        risk_assessment: %{
          level: :incomplete,
          complete: false,
          incomplete_reasons: [%{source: :isir, reason: {:unexpected_page, :no_result_count}}]
        },
        legal_history_gaps: [%{ico: "ABC123", error: {:invalid_ico, "ABC123"}}],
        generated_at: ~U[2026-10-18 10:00:00Z]
      }

      # Positive control: the raw report really cannot be encoded.
      assert_raise Protocol.UndefinedError, fn -> Jason.encode!(report) end

      assert {:ok, json} = report |> Person.json_safe() |> Jason.encode()
      assert json =~ "{:unexpected_page, :no_result_count}"
      assert json =~ "2026-10-18T10:00:00Z"
      assert json =~ "incomplete"
    end
  end

  describe "every risk level has an indicator and a decision line" do
    test "no level raises, :incomplete included" do
      for level <- @levels do
        assert is_binary(Person.risk_indicator(level)), "no indicator for #{level}"
        assert is_binary(Person.format_decision_recommendation(level)), "no decision for #{level}"
      end
    end
  end
end
