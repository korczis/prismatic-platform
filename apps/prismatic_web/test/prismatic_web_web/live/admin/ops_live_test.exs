defmodule PrismaticWeb.Admin.OpsLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Admin.OpsLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(OpsLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(OpsLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(OpsLive, :render, 1)
    end
  end
end
