defmodule Doctrine.NoHardcodedMcpTokenTest do
  @moduledoc """
  Regression tests for issue #1502 — config/runtime.exs must not contain a
  hardcoded MCP token fallback in the production branch. Production boot must
  raise loud when MCP_TOKEN is unset.

  Doctrine: SEAL (Security Enforcement Absolute Lock) — banned pattern is
  hardcoded production token defaults that silently substitute a known shared
  secret.

  Pre-fix: `config/runtime.exs:275` contained
    `token: System.get_env("MCP_TOKEN") || "staging-default-token"`
  which made production silently accept the well-known default if the env var
  was missing.

  Post-fix: the literal "staging-default-token" must not appear in live
  source, and config/runtime.exs must contain a clear `raise` block for the
  true-production branch.
  """

  use ExUnit.Case, async: true

  @banned ["staging-default-token"]
  @scan_roots ["config", "apps"]
  @excludes [
    ~r{/\.claude/archives/},
    ~r{/docs/},
    ~r{/test/doctrine/},
    ~r{/deps/},
    ~r{/_build/},
    ~r{\.bak},
    ~r{\.bak_before_cutover}
  ]

  # This file lives at apps/prismatic/test/doctrine/. Walk four dirs up to
  # reach the umbrella root regardless of where ExUnit's CWD points.
  @umbrella_root Path.expand("../../../..", __DIR__)

  test "no hardcoded production MCP token literals anywhere in live source" do
    offenders =
      @scan_roots
      |> Enum.flat_map(fn root ->
        Path.wildcard(Path.join([@umbrella_root, root, "**", "*.{ex,exs}"]))
      end)
      |> Enum.reject(fn p -> Enum.any?(@excludes, &Regex.match?(&1, p)) end)
      |> Enum.filter(fn path ->
        contents = File.read!(path)
        Enum.any?(@banned, &String.contains?(contents, &1))
      end)

    assert offenders == [],
           """
           SEAL pillar violation: hardcoded MCP token literal found in:
             #{Enum.join(offenders, "\n  ")}

           Remove the literal and use System.get_env("MCP_TOKEN") with a raise
           guard in production. See #1502.
           """
  end

  test "config/runtime.exs contains the MCP_TOKEN required-in-production raise" do
    contents = File.read!(Path.join(@umbrella_root, "config/runtime.exs"))

    assert contents =~ "MCP_TOKEN environment variable is required",
           "config/runtime.exs must contain the production raise message for missing MCP_TOKEN"

    assert contents =~ ~r/raise\s+"""\s*\n\s*MCP_TOKEN/,
           "config/runtime.exs must `raise` with a heredoc when MCP_TOKEN is missing in production"
  end
end
