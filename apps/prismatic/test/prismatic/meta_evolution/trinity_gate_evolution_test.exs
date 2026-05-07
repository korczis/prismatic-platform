defmodule Prismatic.MetaEvolution.TrinityGateEvolutionTest do
  @moduledoc """
  Smoke tests for the Trinity Gate evolution engine.

  Created as TACH-compliance scaffolding alongside the dialyzer cleanup
  campaign (commit 8d5bae51cd). Expand with behavioural tests as the
  module's public API stabilizes.
  """
  use ExUnit.Case, async: true

  alias Prismatic.MetaEvolution.TrinityGateEvolution

  test "module is loaded" do
    assert Code.ensure_loaded?(TrinityGateEvolution)
  end

  test "exports public functions" do
    functions = TrinityGateEvolution.__info__(:functions)
    assert is_list(functions)
    assert not Enum.empty?(functions)
  end
end
