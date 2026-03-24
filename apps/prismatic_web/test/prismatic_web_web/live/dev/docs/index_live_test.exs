defmodule PrismaticWeb.DevTools.Docs.IndexLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.DevTools.Docs.IndexLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.DevTools.Docs.IndexLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.DevTools.Docs.IndexLive, :render, 1)
    end
  end
end
