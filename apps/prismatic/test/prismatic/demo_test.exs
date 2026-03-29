defmodule Prismatic.DemoTest do
  @moduledoc """
  Tests for the demo mode master switch.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Demo

  setup do
    # Store original config and restore after test
    original = Application.get_env(:prismatic, :demo_mode)
    on_exit(fn -> Application.put_env(:prismatic, :demo_mode, original) end)
    :ok
  end

  describe "enabled?/0" do
    test "returns false by default" do
      Application.put_env(:prismatic, :demo_mode, %{enabled: false})
      refute Demo.enabled?()
    end

    test "returns true when demo mode enabled with map config" do
      Application.put_env(:prismatic, :demo_mode, %{enabled: true})
      assert Demo.enabled?()
    end

    test "returns true when demo mode enabled with keyword config" do
      Application.put_env(:prismatic, :demo_mode, enabled: true)
      assert Demo.enabled?()
    end

    test "returns false when config is nil" do
      Application.delete_env(:prismatic, :demo_mode)
      refute Demo.enabled?()
    end

    test "returns false for empty map" do
      Application.put_env(:prismatic, :demo_mode, %{})
      refute Demo.enabled?()
    end
  end

  describe "guard/2" do
    test "executes real function when demo mode disabled" do
      Application.put_env(:prismatic, :demo_mode, %{enabled: false})

      result =
        Demo.guard(
          fn -> :real_result end,
          fn -> :demo_result end
        )

      assert result == :real_result
    end

    test "executes demo function when demo mode enabled" do
      Application.put_env(:prismatic, :demo_mode, %{enabled: true})

      result =
        Demo.guard(
          fn -> :real_result end,
          fn -> :demo_result end
        )

      assert result == :demo_result
    end
  end

  describe "block_in_demo!/1" do
    test "returns :ok when demo mode disabled" do
      Application.put_env(:prismatic, :demo_mode, %{enabled: false})
      assert :ok == Demo.block_in_demo!("test_operation")
    end

    test "raises BlockedOperationError when demo mode enabled" do
      Application.put_env(:prismatic, :demo_mode, %{enabled: true})

      assert_raise Demo.BlockedOperationError,
                   ~r/Operation 'dangerous_write' is blocked/,
                   fn ->
                     Demo.block_in_demo!("dangerous_write")
                   end
    end
  end

  describe "config/0" do
    test "returns map config as-is" do
      Application.put_env(:prismatic, :demo_mode, %{enabled: true, extra: "val"})
      config = Demo.config()
      assert config.enabled == true
      assert config.extra == "val"
    end

    test "converts keyword list to map" do
      Application.put_env(:prismatic, :demo_mode, enabled: false)
      config = Demo.config()
      assert config == %{enabled: false}
    end

    test "returns default when no config" do
      Application.delete_env(:prismatic, :demo_mode)
      assert Demo.config() == %{enabled: false}
    end
  end
end
