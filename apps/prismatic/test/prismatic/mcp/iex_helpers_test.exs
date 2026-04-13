defmodule Prismatic.MCP.IExHelpersTest do
  @moduledoc """
  Tests for MCP IEx helpers.

  Note: Prismatic.MCP.IExHelpers is only compiled in :dev environment
  (guarded by `if Mix.env() == :dev`), so we test conditionally.
  """
  use ExUnit.Case, async: true

  test "module compiled only in dev environment" do
    # IExHelpers is wrapped in `if Mix.env() == :dev` guard
    # In test env it should NOT be available
    if Mix.env() == :test do
      refute Code.ensure_loaded?(Prismatic.MCP.IExHelpers),
             "IExHelpers should not be compiled in test environment"
    end
  end

  test "source file exists" do
    assert File.exists?(
             Path.join([__DIR__, "..", "..", "..", "lib", "prismatic", "mcp", "iex_helpers.ex"])
           )
  end
end
