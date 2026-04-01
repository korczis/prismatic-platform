defmodule PrismaticWeb.SystemOperationsTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.SystemOperations)
  end
end
