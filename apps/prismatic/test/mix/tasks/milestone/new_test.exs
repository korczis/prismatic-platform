defmodule Mix.Tasks.Milestone.NewTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Milestone.New
  alias Prismatic.Milestones.{Spec, Validator}

  setup do
    previous_shell = Mix.shell()
    Mix.shell(Mix.Shell.IO)
    on_exit(fn -> Mix.shell(previous_shell) end)
    tmp = Path.join(System.tmp_dir!(), "new-#{System.unique_integer([:positive])}")
    on_exit(fn -> File.rm_rf!(tmp) end)
    %{tmp: tmp}
  end

  test "writes a skeleton that loads, validates without errors and refuses overwrite", %{tmp: tmp} do
    output =
      capture_io(fn ->
        assert :ok = New.run(["demo-feature", "--title", "Demo feature", "--dir", tmp])
      end)

    path = Path.join(tmp, "demo-feature.milestone.yaml")
    assert output =~ "created #{path}"
    assert File.exists?(path)

    {:ok, spec, ^path} = Prismatic.Milestones.load(path)
    assert %Spec{key: "demo-feature", title: "Demo feature"} = spec
    assert spec.problems == []

    validation = Validator.validate(spec)
    assert Prismatic.Milestones.Validation.valid?(validation), inspect(validation.findings)
    assert Enum.map(spec.issues, & &1.key) == ["first-step", "converge"]

    assert_raise Mix.Error, ~r/refusing to overwrite/, fn ->
      New.run(["demo-feature", "--dir", tmp])
    end
  end

  test "rejects keys that are not slugs and a missing key", %{tmp: tmp} do
    assert_raise Mix.Error, ~r/lowercase slug/, fn -> New.run(["Not A Slug", "--dir", tmp]) end
    assert_raise Mix.Error, ~r/usage/, fn -> New.run([]) end
  end

  test "skeleton/2 documents every top-level section" do
    text = New.skeleton("k", "T")

    for section <-
          ~w(intent: scope: decisions: assumptions: risks: acceptance: evidence: doctrine: execution: issues: metadata:) do
      assert text =~ section
    end
  end
end
