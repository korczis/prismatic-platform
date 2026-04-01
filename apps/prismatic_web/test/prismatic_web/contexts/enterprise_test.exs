defmodule PrismaticWeb.Contexts.EnterpriseTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.Contexts.Enterprise)
  end
end
