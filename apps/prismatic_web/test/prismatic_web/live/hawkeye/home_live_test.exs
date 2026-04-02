defmodule PrismaticWeb.Hawkeye.HomeLiveTest do
  use PrismaticWeb.ConnCase, async: true

  describe "module exists" do
    test "module is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Hawkeye.HomeLive)
    end
  end
end
