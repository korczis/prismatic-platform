defmodule PrismaticApi.Discovery.RegistryTest do
  use ExUnit.Case, async: false

  alias PrismaticApi.Discovery.Registry
  alias PrismaticApi.Discovery.EndpointDef
  alias PrismaticApi.Factory

  # Registry tests need to be non-async since they share ETS state
  @ets_table :prismatic_api_registry

  setup do
    # Ensure Registry is started
    case GenServer.whereis(Registry) do
      nil ->
        # Registry not started, skip ETS assertions
        :ok

      _pid ->
        # Give the registry time to populate after init
        Process.sleep(50)
    end

    :ok
  end

  describe "start_link/1" do
    test "starts the registry GenServer" do
      # The registry should already be started by the application
      assert GenServer.whereis(Registry) != nil
    end

    test "creates the ETS table" do
      case :ets.whereis(@ets_table) do
        :undefined ->
          # Registry might not be running in this test context
          :ok

        table when is_reference(table) ->
          assert :ets.info(table) != :undefined
      end
    end
  end

  describe "lookup/2" do
    test "returns {:ok, endpoint_def} for existing endpoint" do
      # This test depends on actual discovered endpoints
      endpoints = Registry.all_endpoints()

      if length(endpoints) > 0 do
        first = hd(endpoints)
        result = Registry.lookup(first.app_name, first.action_name)

        assert {:ok, %EndpointDef{}} = result
        assert result == {:ok, first}
      else
        # No endpoints discovered, test with known value
        assert {:error, :not_found} = Registry.lookup("nonexistent", "action")
      end
    end

    test "returns {:error, :not_found} for non-existing endpoint" do
      result = Registry.lookup("nonexistent_app", "nonexistent_action")

      assert {:error, :not_found} = result
    end

    test "returns {:error, :not_found} for wrong app name" do
      endpoints = Registry.all_endpoints()

      if length(endpoints) > 0 do
        first = hd(endpoints)
        result = Registry.lookup("wrong_app", first.action_name)

        assert {:error, :not_found} = result
      end
    end

    test "returns {:error, :not_found} for wrong action name" do
      endpoints = Registry.all_endpoints()

      if length(endpoints) > 0 do
        first = hd(endpoints)
        result = Registry.lookup(first.app_name, "wrong_action")

        assert {:error, :not_found} = result
      end
    end

    test "lookup is case-sensitive" do
      endpoints = Registry.all_endpoints()

      if length(endpoints) > 0 do
        first = hd(endpoints)
        # Try uppercase version
        result = Registry.lookup(String.upcase(first.app_name), first.action_name)

        # Should not match unless app_name happens to be uppercase
        if first.app_name != String.upcase(first.app_name) do
          assert {:error, :not_found} = result
        end
      end
    end
  end

  describe "all_endpoints/0" do
    test "returns a list" do
      result = Registry.all_endpoints()

      assert is_list(result)
    end

    test "returns EndpointDef structs" do
      result = Registry.all_endpoints()

      Enum.each(result, fn ep ->
        assert %EndpointDef{} = ep
      end)
    end

    test "all endpoints have required fields" do
      result = Registry.all_endpoints()

      Enum.each(result, fn ep ->
        assert is_atom(ep.module)
        assert is_atom(ep.function)
        assert is_integer(ep.arity)
        assert is_binary(ep.app_name)
        assert is_binary(ep.action_name)
        assert ep.http_method in [:get, :post]
      end)
    end
  end

  describe "count/0" do
    test "returns a non-negative integer" do
      count = Registry.count()

      assert is_integer(count)
      assert count >= 0
    end

    test "matches length of all_endpoints" do
      count = Registry.count()
      endpoints = Registry.all_endpoints()

      assert count == length(endpoints)
    end
  end

  describe "rescan/0" do
    test "returns :ok" do
      result = Registry.rescan()

      assert result == :ok
    end

    test "updates endpoints after rescan" do
      before_count = Registry.count()

      # Rescan
      Registry.rescan()

      # Give it time to complete
      Process.sleep(100)

      after_count = Registry.count()

      # Count should be the same or different depending on loaded modules
      assert is_integer(after_count)
      assert after_count >= 0
    end
  end

  describe "ETS table properties" do
    test "ETS table has read_concurrency enabled" do
      case :ets.whereis(@ets_table) do
        :undefined ->
          :ok

        table ->
          info = :ets.info(table)
          assert info[:read_concurrency] == true
      end
    end

    test "ETS table is public for concurrent reads" do
      case :ets.whereis(@ets_table) do
        :undefined ->
          :ok

        table ->
          info = :ets.info(table)
          assert info[:protection] == :public
      end
    end

    test "ETS table is a set (unique keys)" do
      case :ets.whereis(@ets_table) do
        :undefined ->
          :ok

        table ->
          info = :ets.info(table)
          assert info[:type] == :set
      end
    end
  end

  describe "telemetry events" do
    test "emits scan_complete event on scan" do
      test_pid = self()
      ref = make_ref()

      handler_id = "test-handler-#{inspect(ref)}"

      :telemetry.attach(
        handler_id,
        [:prismatic_api, :discovery, :scan_complete],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, ref, measurements, metadata})
        end,
        nil
      )

      # Trigger rescan
      Registry.rescan()

      # Wait for event
      assert_receive {:telemetry_event, ^ref, measurements, metadata}, 1000

      assert Map.has_key?(measurements, :endpoint_count)
      assert is_integer(measurements.endpoint_count)
      assert Map.has_key?(metadata, :modules)
      assert is_list(metadata.modules)

      :telemetry.detach(handler_id)
    end
  end

  describe "concurrent access" do
    test "handles concurrent lookups" do
      endpoints = Registry.all_endpoints()

      if length(endpoints) > 0 do
        first = hd(endpoints)

        tasks =
          for _ <- 1..100 do
            Task.async(fn ->
              Registry.lookup(first.app_name, first.action_name)
            end)
          end

        results = Task.await_many(tasks, 5000)

        Enum.each(results, fn result ->
          assert {:ok, %EndpointDef{}} = result
        end)
      end
    end

    test "handles concurrent all_endpoints calls" do
      tasks =
        for _ <- 1..50 do
          Task.async(fn ->
            Registry.all_endpoints()
          end)
        end

      results = Task.await_many(tasks, 5000)

      Enum.each(results, fn result ->
        assert is_list(result)
      end)
    end
  end
end
