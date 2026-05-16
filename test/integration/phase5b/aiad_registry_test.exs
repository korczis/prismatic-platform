Code.require_file("test_helper.exs", __DIR__)

defmodule Phase5B.AiadRegistryTest do
  @moduledoc """
  Integration test for `apps/prismatic/lib/aiad/registry.ex` (Phase 5B WIP).

  Scenario 3/5: Registry after rename of legacy `*.md` to canonical
  `*.cmd.md`. The registry is the source of truth for which command
  files are AIAD-registered; bare `*.md` (README, notes) MUST be
  excluded; entries renamed in-place MUST be discoverable by their new
  basename and MUST NOT linger under the legacy basename.

  Strategy: load the registry contract via `Code.ensure_loaded?` and
  invoke `Prismatic.AIAD.Registry.scan/1` (Phase 5B API). Marked
  `:phase5b_pending` until the module ships.
  """
  use ExUnit.Case, async: false

  alias Phase5B.TestHelper

  @registry_module Prismatic.AIAD.Registry

  setup do
    tmp = Path.join(System.tmp_dir!(), "phase5b-registry-#{System.unique_integer([:positive])}")
    cmd_dir = Path.join([tmp, ".aiad", "commands"])
    File.mkdir_p!(cmd_dir)

    for f <- TestHelper.list_cmd_md(TestHelper.fixture_commands()),
        do: File.cp!(f, Path.join(cmd_dir, Path.basename(f)))
    for f <- TestHelper.list_bare_md(TestHelper.fixture_commands()),
        do: File.cp!(f, Path.join(cmd_dir, Path.basename(f)))

    on_exit(fn -> File.rm_rf!(tmp) end)
    {:ok, tmp: tmp, cmd_dir: cmd_dir}
  end

  @tag :phase5b_pending
  test "scan/1 returns only *.cmd.md entries (legacy .md filtered)", %{tmp: tmp} do
    unless Code.ensure_loaded?(@registry_module) do
      flunk("#{inspect(@registry_module)} not yet implemented (Phase 5B WIP).")
    end

    {:ok, entries} = @registry_module.scan(root: tmp)
    ids = entries |> Enum.map(& &1.id) |> Enum.sort()

    assert "sample-alpha.v1" in ids
    assert "sample-beta.v1" in ids
    refute "legacy-gamma.v1" in ids,
           "legacy .md must not be registered; got: #{inspect(ids)}"
    assert Enum.all?(entries, &String.ends_with?(&1.source, ".cmd.md"))
  end

  @tag :phase5b_pending
  test "after rename legacy.md -> legacy.cmd.md, registry picks up new basename", %{tmp: tmp, cmd_dir: cmd_dir} do
    legacy = Path.join(cmd_dir, "legacy-gamma.md")
    canonical = Path.join(cmd_dir, "legacy-gamma.cmd.md")
    File.rename!(legacy, canonical)

    unless Code.ensure_loaded?(@registry_module), do: flunk("Registry pending.")

    {:ok, entries} = @registry_module.scan(root: tmp)
    by_source = Map.new(entries, &{Path.basename(&1.source), &1})

    assert Map.has_key?(by_source, "legacy-gamma.cmd.md"),
           "renamed command must appear under new basename"
    refute Map.has_key?(by_source, "legacy-gamma.md"),
           "registry must NOT retain entry under stale .md basename"
  end

  @tag :phase5b_pending
  test "scan/1 is deterministic across two invocations", %{tmp: tmp} do
    unless Code.ensure_loaded?(@registry_module), do: flunk("Registry pending.")

    {:ok, first} = @registry_module.scan(root: tmp)
    {:ok, second} = @registry_module.scan(root: tmp)

    assert Enum.map(first, & &1.id) == Enum.map(second, & &1.id),
           "registry order must be stable (NMND determinism)"
  end
end
