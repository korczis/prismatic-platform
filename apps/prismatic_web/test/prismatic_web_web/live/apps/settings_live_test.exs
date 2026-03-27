defmodule PrismaticWeb.Apps.SettingsLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Apps.SettingsLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(SettingsLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(SettingsLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(SettingsLive, :render, 1)
    end
  end
end
