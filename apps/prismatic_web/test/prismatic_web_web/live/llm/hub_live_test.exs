defmodule PrismaticWeb.LLM.HubLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.LLM.HubLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.LLM.HubLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.LLM.HubLive, :render, 1)
    end
  end
end
