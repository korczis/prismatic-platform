defmodule PrismaticWeb.Labs.VisitorIntelligenceDemoLiveTest do
  use PrismaticWeb.ConnCase, async: true

  describe "module exists" do
    test "module is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Labs.VisitorIntelligenceDemoLive)
    end
  end
end
