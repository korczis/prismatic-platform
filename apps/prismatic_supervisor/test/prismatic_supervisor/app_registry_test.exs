defmodule PrismaticSupervisor.AppRegistryTest do
  use ExUnit.Case, async: false

  alias PrismaticSupervisor.AppRegistry

  @table_name :prismatic_supervisor_registry

  setup do
    # Ensure no existing GenServer interferes
    case GenServer.whereis(AppRegistry) do
      nil -> :ok
      pid -> GenServer.stop(pid, :normal, 1_000)
    end

    # Clean up ETS table
    case :ets.info(@table_name) do
      :undefined -> :ok
      _info -> :ets.delete_all_objects(@table_name)
    end

    # Start the registry
    {:ok, pid} = AppRegistry.start_link([])

    on_exit(fn ->
      if Process.alive?(pid) do
        GenServer.stop(pid, :normal, 1_000)
      end

      case :ets.info(@table_name) do
        :undefined -> :ok
        _info -> :ets.delete_all_objects(@table_name)
      end
    end)

    %{pid: pid}
  end

  describe "start_link/1" do
    test "starts the GenServer", %{pid: pid} do
      assert Process.alive?(pid)
    end

    test "registers under the module name" do
      assert GenServer.whereis(AppRegistry) != nil
    end
  end

  describe "register/2" do
    test "registers an app with metadata" do
      assert :ok = AppRegistry.register(:test_app, %{domain: :core})
      assert {:ok, meta} = AppRegistry.lookup(:test_app)
      assert meta.domain == :core
    end

    test "registers with default empty metadata" do
      assert :ok = AppRegistry.register(:test_app)
      assert {:ok, _meta} = AppRegistry.lookup(:test_app)
    end

    test "merges metadata on re-registration" do
      :ok = AppRegistry.register(:test_app, %{domain: :core})
      :ok = AppRegistry.register(:test_app, %{status: :running})
      {:ok, meta} = AppRegistry.lookup(:test_app)
      assert meta.domain == :core
      assert meta.status == :running
    end
  end

  describe "unregister/1" do
    test "removes registered app" do
      :ok = AppRegistry.register(:test_app, %{domain: :core})
      assert :ok = AppRegistry.unregister(:test_app)
      assert {:error, :not_found} = AppRegistry.lookup(:test_app)
    end

    test "is idempotent" do
      assert :ok = AppRegistry.unregister(:nonexistent)
    end
  end

  describe "lookup/1" do
    test "returns {:ok, metadata} for existing app" do
      :ok = AppRegistry.register(:test_app, %{domain: :web, status: :running})
      assert {:ok, meta} = AppRegistry.lookup(:test_app)
      assert meta.domain == :web
      assert meta.status == :running
    end

    test "returns {:error, :not_found} for missing app" do
      assert {:error, :not_found} = AppRegistry.lookup(:nonexistent)
    end

    test "reads directly from backend (no GenServer call)" do
      # lookup uses backend directly for performance
      :ok = AppRegistry.register(:test_app, %{domain: :core})
      assert {:ok, _meta} = AppRegistry.lookup(:test_app)
    end
  end

  describe "list_all/0" do
    test "returns empty list initially" do
      assert AppRegistry.list_all() == []
    end

    test "returns all registered apps sorted" do
      :ok = AppRegistry.register(:zebra, %{domain: :core})
      :ok = AppRegistry.register(:alpha, %{domain: :web})
      entries = AppRegistry.list_all()
      names = Enum.map(entries, fn {name, _} -> name end)
      assert names == [:alpha, :zebra]
    end
  end

  describe "by_domain/1" do
    test "filters by domain" do
      :ok = AppRegistry.register(:core_app, %{domain: :core})
      :ok = AppRegistry.register(:web_app, %{domain: :web})
      :ok = AppRegistry.register(:other_core, %{domain: :core})

      result = AppRegistry.by_domain(:core)
      assert length(result) == 2
      names = Enum.map(result, fn {name, _} -> name end)
      assert :core_app in names
      assert :other_core in names
    end

    test "returns empty list for non-matching domain" do
      :ok = AppRegistry.register(:core_app, %{domain: :core})
      assert AppRegistry.by_domain(:web) == []
    end
  end

  describe "update/2" do
    test "updates existing app metadata" do
      :ok = AppRegistry.register(:test_app, %{domain: :core, status: :starting})
      :ok = AppRegistry.update(:test_app, %{status: :running})
      {:ok, meta} = AppRegistry.lookup(:test_app)
      assert meta.status == :running
      assert meta.domain == :core
    end

    test "returns {:error, :not_found} for missing app" do
      assert {:error, :not_found} = AppRegistry.update(:nonexistent, %{status: :running})
    end
  end

  describe "count/0" do
    test "returns 0 initially" do
      assert AppRegistry.count() == 0
    end

    test "returns correct count" do
      :ok = AppRegistry.register(:a, %{})
      :ok = AppRegistry.register(:b, %{})
      :ok = AppRegistry.register(:c, %{})
      assert AppRegistry.count() == 3
    end
  end

  describe "clear/0" do
    test "removes all entries" do
      :ok = AppRegistry.register(:a, %{})
      :ok = AppRegistry.register(:b, %{})
      :ok = AppRegistry.clear()
      assert AppRegistry.count() == 0
    end
  end

  describe "GenServer lifecycle" do
    test "handles init with successful backend" do
      # Already tested via start_link in setup
      assert GenServer.whereis(AppRegistry) != nil
    end

    test "survives rapid operations" do
      for i <- 1..100 do
        :ok = AppRegistry.register(:"rapid_app_#{i}", %{index: i, domain: :platform})
      end

      assert AppRegistry.count() == 100
    end
  end
end
