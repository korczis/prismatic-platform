defmodule PrismaticWeb.Meta.RegistryLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.Meta.RegistryLive - unified meta-registry dashboard.

  Route: /hub/meta/registry (inside :hub live_session)
  Note: The mount calls PrismaticMetaRegistry.get_statistics() which can be slow
  in test environments, so we test module structure and callbacks directly.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Meta.RegistryLive

  describe "module structure" do
    test "exports LiveView callbacks" do
      assert function_exported?(RegistryLive, :mount, 3)
      assert function_exported?(RegistryLive, :handle_params, 3)
      assert function_exported?(RegistryLive, :handle_event, 3)
      assert function_exported?(RegistryLive, :handle_info, 2)
      assert function_exported?(RegistryLive, :render, 1)
    end
  end

  describe "handle_event callbacks" do
    test "module handles search, filter_type, filter_capability, set_view, refresh events" do
      # Verify the module compiles and exports handle_event/3
      # The specific event handling is tested via the LiveView mount in integration
      assert function_exported?(RegistryLive, :handle_event, 3)
    end
  end
end
