defmodule PrismaticWeb.DevTools.DocsLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.DevTools.DocsLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.DevTools.DocsLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.DevTools.DocsLive, :render, 1)
    end
  end
end
