defmodule PrismaticWeb.Live.PatternPropagationLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Live.PatternPropagationLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PatternPropagationLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PatternPropagationLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PatternPropagationLive, :render, 1)
    end
  end
end
