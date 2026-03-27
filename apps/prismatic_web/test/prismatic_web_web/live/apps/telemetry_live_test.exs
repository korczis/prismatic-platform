defmodule PrismaticWeb.Apps.TelemetryLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Apps.TelemetryLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(TelemetryLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(TelemetryLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(TelemetryLive, :render, 1)
    end
  end
end
