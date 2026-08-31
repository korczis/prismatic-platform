defmodule Mix.Tasks.Milestone.ValidateTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Milestone.Validate

  @fixture Path.expand("../../../fixtures/milestones/ares_rate_limiting.milestone.yaml", __DIR__)

  setup do
    previous_shell = Mix.shell()
    Mix.shell(Mix.Shell.IO)
    on_exit(fn -> Mix.shell(previous_shell) end)
    :ok
  end

  test "text report for a valid spec exits 0" do
    output = capture_io(fn -> assert :ok = Validate.run([@fixture]) end)
    assert output =~ "AUTONOMOUS EXECUTION: BLOCKED"
    assert output =~ "UNRESOLVED_DECISION"
  end

  test "a mistyped switch is an error, not a silent no-op" do
    assert_raise Mix.Error, ~r/--stricted/, fn -> Validate.run([@fixture, "--stricted"]) end
  end

  test "--strict fails when autonomy is blocked" do
    assert catch_exit(capture_io(fn -> Validate.run([@fixture, "--strict"]) end)) ==
             {:shutdown, 1}
  end

  test "--format json emits the validation map" do
    output = capture_io(fn -> Validate.run([@fixture, "--format", "json"]) end)
    assert {:ok, decoded} = Jason.decode(output)
    assert decoded["valid"] == true
    assert decoded["ready"] == ["adr"]
    assert decoded["autonomy"]["verdict"] == "blocked"
    assert Enum.any?(decoded["findings"], &(&1["code"] == "UNRESOLVED_DECISION"))
  end

  test "--doctrine prints the resolved applicability" do
    output = capture_io(fn -> Validate.run([@fixture, "--doctrine"]) end)
    assert output =~ "Doctrine applicability (milestone):"
    assert output =~ "fllm: not applicable — No UI change"
  end

  test "an invalid spec fails with a non-zero status" do
    tmp = Path.join(System.tmp_dir!(), "validate-#{System.unique_integer([:positive])}")
    File.mkdir_p!(tmp)
    on_exit(fn -> File.rm_rf!(tmp) end)
    path = Path.join(tmp, "broken.milestone.yaml")

    File.write!(
      path,
      "key: broken\nissues:\n  - key: a\n    requires: [b]\n  - key: b\n    requires: [a]\n"
    )

    output = capture_io(fn -> assert catch_exit(Validate.run([path])) == {:shutdown, 1} end)
    assert output =~ "DAG_CYCLE"
    assert output =~ "MISSING_TITLE"
  end

  test "missing argument raises a usage error" do
    assert_raise Mix.Error, ~r/usage/, fn -> Validate.run([]) end
  end
end
