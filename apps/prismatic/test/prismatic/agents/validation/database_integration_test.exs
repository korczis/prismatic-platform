defmodule Prismatic.Agents.Validation.DatabaseIntegrationTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.Agents.Validation.DatabaseIntegration)
  end
end
