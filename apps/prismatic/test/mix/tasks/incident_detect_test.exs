defmodule Mix.Tasks.Incident.DetectTest do
  use ExUnit.Case, async: true

  @moduletag timeout: 300_000

  describe "run/1" do
    test "produces JSON output without crashing" do
      # Mix tasks return :ok implicitly or whatever the last expression is
      # We just verify it doesn't raise
      Mix.Tasks.Incident.Detect.run(["--json"])
    end

    test "does not raise with --fail when no critical incidents" do
      # Should not raise since there are no critical incidents currently
      # (only doctrine_gap warnings, no critical)
      Mix.Tasks.Incident.Detect.run(["--fail"])
    end
  end
end
