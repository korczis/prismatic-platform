Code.require_file("test_helper.exs", __DIR__)

defmodule Phase5B.ToolingStatusScriptTest do
  @moduledoc """
  Integration test for `scripts/tooling-status.sh`.

  Scenario 1/5: Status check script must boot under `bash -n` (syntax),
  produce the canonical header and quick-metrics block when invoked,
  and report a non-zero `AIAD Commands` count derived from `*.md` glob.

  TACH: shells out to real bash, no mocking.
  """
  use ExUnit.Case, async: false

  alias Phase5B.TestHelper

  @script TestHelper.script_path("tooling-status.sh")

  setup_all do
    unless File.exists?(@script) do
      flunk("Phase 5B precondition: #{@script} missing. Cannot run TACH scenario 1/5.")
    end

    :ok
  end

  test "script passes `bash -n` syntax check" do
    {out, code} = System.cmd("bash", ["-n", @script], stderr_to_stdout: true)
    assert code == 0, "bash -n failed: #{out}"
  end

  test "script is executable" do
    %File.Stat{mode: mode} = File.stat!(@script)
    # Owner execute bit (0o100) must be set.
    assert Bitwise.band(mode, 0o100) == 0o100,
           "tooling-status.sh must be chmod +x (mode=#{Integer.to_string(mode, 8)})"
  end

  test "executing script emits canonical Quick Metrics block" do
    # Pass dummy arg because script references $1 under `set -u`.
    {out, code} = System.cmd("bash", [@script, "summary"], stderr_to_stdout: true,
                              cd: TestHelper.repo_root())

    assert code == 0, "tooling-status.sh exited #{code}: #{out}"
    assert out =~ "Prismatic Platform Tooling Status"
    assert out =~ "Quick Metrics:"
    assert out =~ ~r/AIAD Commands:\s+\d+/
    assert out =~ ~r/AIAD Agents:\s+\d+/
    assert out =~ ~r/Shell Scripts:\s+\d+/
  end

  test "AIAD Commands count reflects *.md glob in .aiad/commands" do
    {out, 0} = System.cmd("bash", [@script, "summary"], stderr_to_stdout: true,
                          cd: TestHelper.repo_root())

    [[_, reported]] = Regex.scan(~r/AIAD Commands:\s+(\d+)/, out)
    reported = String.to_integer(reported)

    actual =
      Path.join([TestHelper.repo_root(), ".aiad", "commands", "*.md"])
      |> Path.wildcard()
      |> length()

    assert reported == actual,
           "tooling-status reported #{reported} commands; glob shows #{actual}. " <>
             "If Phase 5B switched to *.cmd.md, update script accordingly."
  end
end
