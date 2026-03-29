defmodule PrismaticLabs.ContextTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticLabs.Context)
  end
end
