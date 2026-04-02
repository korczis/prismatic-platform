defmodule PrismaticWeb.DevTools.Docs.IndexLiveTest do
  use PrismaticWeb.ConnCase, async: true

  describe "module exists" do
    test "module is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.DevTools.Docs.IndexLive)
    end
  end
end
