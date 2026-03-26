defmodule Mix.Tasks.Incident.DetectTest do
  use ExUnit.Case, async: true

  @moduletag timeout: 300_000

  describe "run/1" do
    test "produces output without crashing" do
      # Capture output - the task should not raise
      assert :ok = Mix.Tasks.Incident.Detect.run(["--json"])
    end

    test "json output is valid JSON" do
      output =
        ExUnit.CaptureIO.capture_io(fn ->
          Mix.shell(Mix.Shell.IO)
          Mix.Tasks.Incident.Detect.run(["--json"])
        end)

      assert {:ok, decoded} = Jason.decode(output)
      assert Map.has_key?(decoded, "summary")
      assert Map.has_key?(decoded, "incidents")
      assert is_list(decoded["incidents"])
    end

    test "does not fail with --fail when no critical incidents" do
      # Should not raise since there are no critical incidents currently
      assert :ok = Mix.Tasks.Incident.Detect.run(["--fail"])
    end
  end
end
