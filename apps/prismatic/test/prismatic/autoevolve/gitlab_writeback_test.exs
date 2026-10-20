defmodule Prismatic.Autoevolve.GitLabWritebackTest do
  use ExUnit.Case, async: true

  alias Prismatic.Autoevolve.GitLabWriteback

  defp context(quality_before, quality_after) do
    %{
      cycle_id: "cycle-1",
      issue: %{id: 7, title: "Autonomous Evolution Cycle"},
      decision: :terminate,
      commits: [],
      pipeline_url: nil,
      evidence_hash: "0123456789abcdef",
      quality_before: quality_before,
      quality_after: quality_after
    }
  end

  defp quality_line(context) do
    {:ok, body} = GitLabWriteback.build_comment_body(context)
    body |> String.split("\n") |> Enum.find(&String.starts_with?(&1, "- Quality score:"))
  end

  # Regression (#2125 review): the engine sent a fabricated 90.0 for an unmeasured score, and
  # the comment body computed the delta unconditionally, so a nil raised ArithmeticError.
  describe "build_comment_body/1 quality line" do
    test "reports an unmeasured score as not measured, never as a number" do
      assert quality_line(context(nil, nil)) ==
               "- Quality score: not measured → not measured"

      assert quality_line(context(nil, 87.5)) == "- Quality score: not measured → 87.5"
    end

    test "shows the improvement only between two measured scores" do
      assert quality_line(context(85.0, 87.5)) == "- Quality score: 85.0 → 87.5 (+2.5)"
      assert quality_line(context(87.5, 85.0)) == "- Quality score: 87.5 → 85.0"
    end

    # :erlang.float_to_binary/2 raised ArgumentError on the integer delta of integer scores.
    test "formats the improvement of integer scores" do
      assert quality_line(context(85, 87)) == "- Quality score: 85 → 87 (+2.0)"
    end
  end
end
