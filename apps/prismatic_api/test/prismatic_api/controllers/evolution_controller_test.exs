defmodule PrismaticApi.Controllers.EvolutionControllerTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticApi.Controllers.EvolutionController)
  end
end
