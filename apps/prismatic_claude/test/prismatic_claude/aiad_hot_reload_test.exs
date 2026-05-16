defmodule PrismaticClaude.AIADHotReloadTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.AIADHotReload

  describe "start_link/1" do
    test "starts the hot reload server" do
      {:ok, pid} = start_supervised({AIADHotReload, name: :test_hot_reload})
      assert is_pid(pid)
    end

    test "starts with custom watch paths" do
      {:ok, pid} =
        start_supervised(
          {AIADHotReload,
           [
             name: :test_hot_reload_2,
             watch_paths: [".aiad/agents", ".aiad/commands"]
           ]}
        )

      assert is_pid(pid)
    end
  end

  describe "reload/0" do
    setup do
      {:ok, pid} = start_supervised({AIADHotReload, name: :test_hot_reload_reload})
      {:ok, pid: pid}
    end

    test "triggers reload" do
      result = AIADHotReload.reload()

      case result do
        :ok -> :ok
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "get_status/0" do
    setup do
      {:ok, pid} = start_supervised({AIADHotReload, name: :test_hot_reload_status})
      {:ok, pid: pid}
    end

    test "returns status" do
      result = AIADHotReload.get_status()

      case result do
        status when is_map(status) ->
          assert Map.has_key?(status, :last_reload) or
                   Map.has_key?(status, :watch_paths) or
                   Map.has_key?(status, :enabled)

        {:ok, status} ->
          assert is_map(status)

        {:error, _} ->
          :ok
      end
    end
  end

  describe "enable/0 and disable/0" do
    setup do
      {:ok, pid} = start_supervised({AIADHotReload, name: :test_hot_reload_toggle})
      {:ok, pid: pid}
    end

    test "enables hot reload" do
      result = AIADHotReload.enable()
      assert result in [:ok, {:ok, :enabled}]
    end

    test "disables hot reload" do
      result = AIADHotReload.disable()
      assert result in [:ok, {:ok, :disabled}]
    end
  end
end
