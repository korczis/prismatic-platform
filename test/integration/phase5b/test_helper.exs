# Phase 5B TACH Integration Test Helper
#
# Provides fixture paths and shared utilities for the five Phase 5B
# script/tool validation scenarios.
#
# Doctrine: TACH (Total Assurance Comprehensive Hardened) — these are
# integration tests, not unit tests. They exercise real file IO, real
# shell-out, and real registry/gateway surfaces against fixture data.

# `:phase5b_pending` covers tests whose target module/script has not yet
# been implemented in Phase 5B (registry.ex, aiad_gateway.ex,
# validate-aiad-references.sh). Run them explicitly with:
#   mix test --only phase5b_pending
ExUnit.start(exclude: [:pending, :phase5b_pending])

defmodule Phase5B.TestHelper do
  @moduledoc false

  @root File.cwd!()
  @fixtures Path.join([@root, "test", "fixtures", "aiad"])

  def repo_root, do: @root
  def fixtures_root, do: @fixtures
  def fixture_commands, do: Path.join(@fixtures, "commands")
  def fixture_agents, do: Path.join(@fixtures, "agents")
  def fixture_manifest, do: Path.join(@fixtures, "manifest.fixture.toml")

  def script_path(name), do: Path.join([@root, "scripts", name])

  def list_cmd_md(dir) do
    dir
    |> Path.join("*.cmd.md")
    |> Path.wildcard()
    |> Enum.sort()
  end

  def list_bare_md(dir) do
    dir
    |> Path.join("*.md")
    |> Path.wildcard()
    |> Enum.reject(&String.ends_with?(&1, ".cmd.md"))
    |> Enum.sort()
  end
end
