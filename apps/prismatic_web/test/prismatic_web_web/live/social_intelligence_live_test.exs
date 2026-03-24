defmodule PrismaticWeb.SocialIntelligenceLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.SocialIntelligenceLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.SocialIntelligenceLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.SocialIntelligenceLive, :render, 1)
    end
  end
end
