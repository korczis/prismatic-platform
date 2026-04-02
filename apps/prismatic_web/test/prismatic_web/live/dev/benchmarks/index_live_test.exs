defmodule PrismaticWeb.DevTools.Benchmarks.IndexLiveTest do
  use PrismaticWeb.ConnCase, async: true

  describe "module exists" do
    test "module is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.DevTools.Benchmarks.IndexLive)
    end
  end
end
