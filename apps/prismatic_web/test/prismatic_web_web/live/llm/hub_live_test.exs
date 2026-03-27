defmodule PrismaticWeb.LLM.HubLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.LLM.HubLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(HubLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(HubLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(HubLive, :render, 1)
    end
  end
end
