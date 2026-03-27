defmodule PrismaticWeb.Admin.RolloutLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Admin.RolloutLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(RolloutLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(RolloutLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(RolloutLive, :render, 1)
    end
  end
end
