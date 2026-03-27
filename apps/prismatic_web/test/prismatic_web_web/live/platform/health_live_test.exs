defmodule PrismaticWeb.Platform.HealthLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Platform.HealthLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(HealthLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(HealthLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(HealthLive, :render, 1)
    end
  end
end
