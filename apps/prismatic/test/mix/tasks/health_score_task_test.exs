defmodule Mix.Tasks.Health.ScoreTaskTest do
  use ExUnit.Case, async: true

  @moduletag timeout: 300_000

  describe "run/1 basic" do
    test "prints health report without error" do
      assert :ok == Mix.Tasks.Health.Score.run([])
    end

    test "prints JSON output with --json flag" do
      assert :ok == Mix.Tasks.Health.Score.run(["--json"])
    end
  end

  describe "run/1 --min flag" do
    test "passes when score is above threshold" do
      # Threshold of 0 should always pass
      assert :ok == Mix.Tasks.Health.Score.run(["--min", "0"])
    end

    test "raises when score is below threshold" do
      # Threshold of 101 should always fail (max score is 100)
      assert_raise Mix.Error, ~r/below minimum threshold/, fn ->
        Mix.Tasks.Health.Score.run(["--min", "101"])
      end
    end

    test "combines --json and --min" do
      assert :ok == Mix.Tasks.Health.Score.run(["--json", "--min", "0"])
    end
  end
end
