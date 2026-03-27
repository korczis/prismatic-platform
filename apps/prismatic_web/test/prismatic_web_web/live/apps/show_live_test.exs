defmodule PrismaticWeb.Apps.ShowLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Apps.ShowLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(ShowLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(ShowLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(ShowLive, :render, 1)
    end
  end
end
