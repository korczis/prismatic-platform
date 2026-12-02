defmodule Mix.Tasks.Dd.Cases.ValidateRunTest do
  @moduledoc """
  Drives `mix dd.cases.validate` through `run/1`: the fixture tree validates, a default case
  tree without index.yaml passes (cases are never committed, so CI has none), and a named root
  without one, or any other read error, fails instead of validating nothing.
  """

  # Some cases change the process working directory, which is global to the VM.
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Dd.Cases.Validate

  @fixtures Path.expand("../../fixtures/cases", __DIR__)

  setup do
    tmp = Path.join(System.tmp_dir!(), "dd-validate-run-#{System.unique_integer([:positive])}")
    File.mkdir_p!(tmp)
    on_exit(fn -> File.rm_rf!(tmp) end)
    %{tmp: tmp}
  end

  test "validates the fixture tree" do
    out = capture_io(fn -> assert :ok = Validate.run(["--cases-root", @fixtures]) end)
    assert out =~ "Validating 2 DD cases"
  end

  test "passes when the default cases/ directory does not exist", %{tmp: tmp} do
    out = in_dir(tmp, fn -> capture_io(fn -> assert :ok = Validate.run([]) end) end)
    assert out =~ "nothing to validate"
  end

  test "--quiet passes silently when the default cases/ directory does not exist", %{tmp: tmp} do
    assert in_dir(tmp, fn -> capture_io(fn -> assert :ok = Validate.run(["--quiet"]) end) end) ==
             ""
  end

  test "passes when the default cases/ holds cases but no index.yaml", %{tmp: tmp} do
    File.mkdir_p!(Path.join([tmp, "cases", "some-local-case"]))

    out = in_dir(tmp, fn -> capture_io(fn -> assert :ok = Validate.run([]) end) end)
    assert out =~ "No index.yaml in the local DD case tree"
  end

  test "fails when the default index.yaml is unreadable", %{tmp: tmp} do
    File.mkdir_p!(Path.join([tmp, "cases", "index.yaml"]))

    in_dir(tmp, fn ->
      assert_raise Mix.Error, ~r/illegal operation on a directory/, fn -> Validate.run([]) end
    end)
  end

  test "fails when a named --cases-root does not exist", %{tmp: tmp} do
    missing = Path.join(tmp, "typo")

    assert_raise Mix.Error, ~r/Cannot read .*typo\/index\.yaml/, fn ->
      Validate.run(["--cases-root", missing])
    end
  end

  test "fails when index.yaml is not a readable file", %{tmp: tmp} do
    File.mkdir_p!(Path.join(tmp, "index.yaml"))

    assert_raise Mix.Error, ~r/Cannot read .*index\.yaml: illegal operation on a directory/, fn ->
      Validate.run(["--cases-root", tmp])
    end
  end

  defp in_dir(dir, fun) do
    previous = File.cwd!()
    File.cd!(dir)

    try do
      fun.()
    after
      File.cd!(previous)
    end
  end
end
