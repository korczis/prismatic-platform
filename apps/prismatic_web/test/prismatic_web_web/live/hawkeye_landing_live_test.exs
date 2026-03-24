defmodule PrismaticWeb.HawkeyeLandingLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.HawkeyeLandingLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.HawkeyeLandingLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.HawkeyeLandingLive, :render, 1)
    end
  end
end
