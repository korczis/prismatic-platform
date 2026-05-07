defmodule PrismaticPerimeterWeb.Discovery.OrchestratorTest do
  @moduledoc """
  Smoke tests for the Perimeter discovery orchestrator.

  Created as TACH-compliance scaffolding alongside the dialyzer cleanup
  campaign (commit 8d5bae51cd). Expand with behavioural tests for asset
  discovery flows once the in-memory analyzer pipeline stabilizes.
  """
  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Discovery.Orchestrator

  test "module is loaded" do
    assert Code.ensure_loaded?(Orchestrator)
  end

  test "exports public functions" do
    functions = Orchestrator.__info__(:functions)
    assert is_list(functions)
    assert not Enum.empty?(functions)
  end
end
