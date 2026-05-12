defmodule Mix.Tasks.Prismatic.Mcp.InstallTest do
  @moduledoc """
  Smoke tests for the `mix prismatic.mcp.install` orchestrator task. The
  full install path touches `.mcp.json` and (optionally) OS services, so
  the suite verifies only module loadability and run/1 signature here.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Prismatic.Mcp.Install

  test "Mix.Task is implemented" do
    assert Code.ensure_loaded?(Install)
    assert function_exported?(Install, :run, 1)
  end

  test "exposes a non-empty @shortdoc" do
    shortdoc = Install.__info__(:attributes)[:shortdoc]
    assert is_list(shortdoc) and shortdoc != []
  end
end
