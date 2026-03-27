defmodule PrismaticWeb.Hawkeye.Settings.BillingLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Hawkeye.Settings.BillingLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(BillingLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(BillingLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(BillingLive, :render, 1)
    end
  end
end
