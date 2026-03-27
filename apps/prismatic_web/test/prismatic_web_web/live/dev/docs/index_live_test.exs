defmodule PrismaticWeb.DevTools.Docs.IndexLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.DevTools.Docs.IndexLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(IndexLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(IndexLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(IndexLive, :render, 1)
    end
  end
end
