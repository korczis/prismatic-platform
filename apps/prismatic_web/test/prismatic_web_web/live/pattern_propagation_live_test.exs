defmodule PrismaticWeb.Live.PatternPropagationLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Live.PatternPropagationLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.Live.PatternPropagationLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.Live.PatternPropagationLive, :render, 1)
    end
  end
end
