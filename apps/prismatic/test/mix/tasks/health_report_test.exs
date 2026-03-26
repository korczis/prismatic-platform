defmodule Mix.Tasks.Health.ReportTest do
  use ExUnit.Case, async: true

  @moduletag timeout: 300_000

  describe "run/1" do
    test "generates markdown and json report files" do
      root = Prismatic.NCLB.PlatformTruth.platform_root()
      md_path = Path.join([root, "docs", "reports", "system_health_score.md"])
      json_path = Path.join([root, "docs", "reports", "system_health_score.json"])

      # Run the report generator
      assert :ok == Mix.Tasks.Health.Report.run([])

      # Verify markdown was generated
      assert File.exists?(md_path)
      {:ok, md_content} = File.read(md_path)
      assert md_content =~ "# System Health Score"
      assert md_content =~ "Score Breakdown"
      assert md_content =~ "Claim Accuracy"
      assert md_content =~ "Doctrine Coverage"
      assert md_content =~ "Compilation Health"

      # Verify JSON was generated and is valid
      assert File.exists?(json_path)
      {:ok, json_content} = File.read(json_path)
      {:ok, parsed} = Jason.decode(json_content)
      assert is_number(parsed["score"])
      assert parsed["grade"] in ["A", "B", "C", "D", "F"]
      assert is_map(parsed["components"])
      assert Map.has_key?(parsed["components"], "claim_accuracy")
      assert Map.has_key?(parsed["components"], "doctrine_coverage")
    end
  end
end
