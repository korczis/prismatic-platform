Code.require_file("test_helper.exs", __DIR__)

defmodule Phase5B.ValidateAiadReferencesTest do
  @moduledoc """
  Integration test for `scripts/validate-aiad-references.sh`.

  Scenario 2/5: Reference validation script must distinguish canonical
  `*.cmd.md` from legacy `*.md`, resolve `primary` agent references to
  actual `*.agent.md` files, and exit non-zero when references are
  unresolved.

  Strategy: copy fixtures into a tmp `.aiad/` workspace, run the script
  with `--root=<tmp>` (or `AIAD_ROOT=<tmp>`), assert exit code + output.
  Tagged `:phase5b_pending` until the script lands (Phase 5B WIP).

  TACH: shells to real script when present; otherwise verifies the
  fixture-level invariants the script must implement.
  """
  use ExUnit.Case, async: false

  alias Phase5B.TestHelper

  @script TestHelper.script_path("validate-aiad-references.sh")

  setup do
    tmp = Path.join(System.tmp_dir!(), "phase5b-refs-#{System.unique_integer([:positive])}")
    File.mkdir_p!(Path.join([tmp, ".aiad", "commands"]))
    File.mkdir_p!(Path.join([tmp, ".aiad", "agents"]))

    for f <- TestHelper.list_cmd_md(TestHelper.fixture_commands()) do
      File.cp!(f, Path.join([tmp, ".aiad", "commands", Path.basename(f)]))
    end

    for f <- TestHelper.list_bare_md(TestHelper.fixture_commands()) do
      File.cp!(f, Path.join([tmp, ".aiad", "commands", Path.basename(f)]))
    end

    for f <- Path.wildcard(Path.join(TestHelper.fixture_agents(), "*.agent.md")) do
      File.cp!(f, Path.join([tmp, ".aiad", "agents", Path.basename(f)]))
    end

    on_exit(fn -> File.rm_rf!(tmp) end)
    {:ok, tmp: tmp}
  end

  @tag :phase5b_pending
  test "happy path: all canonical references resolve to existing agents", %{tmp: tmp} do
    unless File.exists?(@script) do
      flunk("validate-aiad-references.sh not yet implemented (Phase 5B WIP). " <>
              "When landed, this test exercises the resolver against tmp=#{tmp}.")
    end

    {out, code} = System.cmd("bash", [@script], stderr_to_stdout: true,
                              env: [{"AIAD_ROOT", tmp}])
    assert code == 0, "expected clean resolve; got exit=#{code}\n#{out}"
    assert out =~ "sample-alpha"
    assert out =~ "sample-beta"
  end

  @tag :phase5b_pending
  test "unresolved reference exits non-zero", %{tmp: tmp} do
    # Remove the alpha coordinator agent — alpha.cmd.md now dangles.
    File.rm!(Path.join([tmp, ".aiad", "agents", "sample-alpha-coordinator.agent.md"]))

    unless File.exists?(@script), do: flunk("validate-aiad-references.sh pending Phase 5B.")

    {out, code} = System.cmd("bash", [@script], stderr_to_stdout: true,
                              env: [{"AIAD_ROOT", tmp}])
    assert code != 0, "expected non-zero exit on dangling reference; got 0\n#{out}"
    assert out =~ "sample-alpha-coordinator", "error must name unresolved ref"
  end

  test "legacy .md files are not promoted to commands by fixture invariant", %{tmp: tmp} do
    # Sanity invariant the script must respect: bare .md != .cmd.md.
    cmd_dir = Path.join([tmp, ".aiad", "commands"])
    canonical = TestHelper.list_cmd_md(cmd_dir)
    legacy = TestHelper.list_bare_md(cmd_dir)

    refute Enum.empty?(canonical), "fixture must ship at least one .cmd.md"
    refute Enum.empty?(legacy), "fixture must ship at least one bare .md to assert filtering"
    assert Enum.all?(canonical, &String.ends_with?(&1, ".cmd.md"))
    assert Enum.all?(legacy, fn p -> not String.ends_with?(p, ".cmd.md") end)
  end
end
