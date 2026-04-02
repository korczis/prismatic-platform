defmodule PrismaticWeb.Intelligence.CommandCenterLiveTest do
  use PrismaticWeb.ConnCase, async: true

  describe "module exists" do
    test "module is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Intelligence.CommandCenterLive)
    end
  end
end
