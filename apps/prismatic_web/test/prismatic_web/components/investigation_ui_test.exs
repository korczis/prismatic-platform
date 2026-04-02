defmodule PrismaticWeb.Components.InvestigationUITest do
  use PrismaticWeb.ConnCase, async: true

  describe "module exists" do
    test "module is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Components.InvestigationUI)
    end
  end
end
