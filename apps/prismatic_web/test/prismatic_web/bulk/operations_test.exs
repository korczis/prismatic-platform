defmodule PrismaticWeb.Bulk.OperationsTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.Bulk.Operations)
  end
end
