defmodule PrismaticSupervisor.Registry.ETSTest do
  use ExUnit.Case, async: false

  alias PrismaticSupervisor.Registry.ETS, as: ETSBackend

  @table_name :prismatic_supervisor_registry

  setup do
    # Clean up ETS table before each test
    case :ets.info(@table_name) do
      :undefined -> :ok
      _info -> :ets.delete_all_objects(@table_name)
    end

    # Ensure table exists
    ETSBackend.init([])

    on_exit(fn ->
      case :ets.info(@table_name) do
        :undefined -> :ok
        _info -> :ets.delete_all_objects(@table_name)
      end
    end)

    :ok
  end

  describe "init/1" do
    test "creates ETS table on first call" do
      # Table already created in setup, verify it exists
      assert :ets.info(@table_name) != :undefined
    end

    test "returns {:ok, table} on success" do
      assert {:ok, _table} = ETSBackend.init([])
    end

    test "reuses existing table without error" do
      {:ok, _} = ETSBackend.init([])
      {:ok, _} = ETSBackend.init([])
      assert :ets.info(@table_name) != :undefined
    end

    test "created table has correct properties" do
      assert :ets.info(@table_name, :type) == :set
      assert :ets.info(@table_name, :named_table) == true
      assert :ets.info(@table_name, :protection) == :public
    end
  end

  describe "register/2" do
    test "registers an app with metadata" do
      assert :ok = ETSBackend.register(:test_app, %{domain: :core})
      assert {:ok, meta} = ETSBackend.lookup(:test_app)
      assert meta.domain == :core
    end

    test "adds registered_at timestamp on first registration" do
      :ok = ETSBackend.register(:test_app, %{domain: :web})
      {:ok, meta} = ETSBackend.lookup(:test_app)
      assert %DateTime{} = meta.registered_at
    end

    test "adds updated_at timestamp" do
      :ok = ETSBackend.register(:test_app, %{domain: :web})
      {:ok, meta} = ETSBackend.lookup(:test_app)
      assert %DateTime{} = meta.updated_at
    end

    test "merges metadata on re-registration" do
      :ok = ETSBackend.register(:test_app, %{domain: :core, status: :running})
      :ok = ETSBackend.register(:test_app, %{version: "1.0.0"})
      {:ok, meta} = ETSBackend.lookup(:test_app)
      assert meta.domain == :core
      assert meta.status == :running
      assert meta.version == "1.0.0"
    end

    test "preserves registered_at on re-registration" do
      :ok = ETSBackend.register(:test_app, %{domain: :core})
      {:ok, meta1} = ETSBackend.lookup(:test_app)
      original_registered_at = meta1.registered_at

      Process.sleep(10)
      :ok = ETSBackend.register(:test_app, %{status: :running})
      {:ok, meta2} = ETSBackend.lookup(:test_app)
      assert meta2.registered_at == original_registered_at
    end

    test "updates updated_at on re-registration" do
      :ok = ETSBackend.register(:test_app, %{domain: :core})
      {:ok, meta1} = ETSBackend.lookup(:test_app)
      first_updated = meta1.updated_at

      Process.sleep(10)
      :ok = ETSBackend.register(:test_app, %{status: :running})
      {:ok, meta2} = ETSBackend.lookup(:test_app)
      assert DateTime.compare(meta2.updated_at, first_updated) in [:gt, :eq]
    end

    test "registers multiple apps" do
      :ok = ETSBackend.register(:app_a, %{domain: :core})
      :ok = ETSBackend.register(:app_b, %{domain: :web})
      :ok = ETSBackend.register(:app_c, %{domain: :storage})
      assert ETSBackend.count() == 3
    end

    test "handles empty metadata" do
      :ok = ETSBackend.register(:test_app, %{})
      {:ok, meta} = ETSBackend.lookup(:test_app)
      assert %DateTime{} = meta.registered_at
    end
  end

  describe "unregister/1" do
    test "removes a registered app" do
      :ok = ETSBackend.register(:test_app, %{domain: :core})
      assert :ok = ETSBackend.unregister(:test_app)
      assert {:error, :not_found} = ETSBackend.lookup(:test_app)
    end

    test "is idempotent for non-existent apps" do
      assert :ok = ETSBackend.unregister(:nonexistent)
    end

    test "decreases count" do
      :ok = ETSBackend.register(:app_a, %{})
      :ok = ETSBackend.register(:app_b, %{})
      assert ETSBackend.count() == 2
      :ok = ETSBackend.unregister(:app_a)
      assert ETSBackend.count() == 1
    end
  end

  describe "lookup/1" do
    test "returns {:ok, metadata} for registered app" do
      :ok = ETSBackend.register(:test_app, %{domain: :core, status: :running})
      assert {:ok, %{domain: :core, status: :running}} = ETSBackend.lookup(:test_app)
    end

    test "returns {:error, :not_found} for unregistered app" do
      assert {:error, :not_found} = ETSBackend.lookup(:nonexistent)
    end

    test "returns full metadata including timestamps" do
      :ok = ETSBackend.register(:test_app, %{domain: :web})
      {:ok, meta} = ETSBackend.lookup(:test_app)
      assert Map.has_key?(meta, :registered_at)
      assert Map.has_key?(meta, :updated_at)
    end
  end

  describe "list_all/0" do
    test "returns empty list when no apps registered" do
      assert ETSBackend.list_all() == []
    end

    test "returns all registered apps" do
      :ok = ETSBackend.register(:app_a, %{domain: :core})
      :ok = ETSBackend.register(:app_b, %{domain: :web})
      entries = ETSBackend.list_all()
      assert length(entries) == 2
    end

    test "returns entries sorted by app name" do
      :ok = ETSBackend.register(:zebra, %{})
      :ok = ETSBackend.register(:alpha, %{})
      :ok = ETSBackend.register(:middle, %{})
      entries = ETSBackend.list_all()
      names = Enum.map(entries, fn {name, _} -> name end)
      assert names == [:alpha, :middle, :zebra]
    end

    test "returns {app_name, metadata} tuples" do
      :ok = ETSBackend.register(:test_app, %{domain: :core})
      [{name, meta}] = ETSBackend.list_all()
      assert name == :test_app
      assert meta.domain == :core
    end
  end

  describe "by_domain/1" do
    test "returns empty list when no apps match" do
      :ok = ETSBackend.register(:app_a, %{domain: :core})
      assert ETSBackend.by_domain(:web) == []
    end

    test "filters apps by domain" do
      :ok = ETSBackend.register(:app_a, %{domain: :core})
      :ok = ETSBackend.register(:app_b, %{domain: :web})
      :ok = ETSBackend.register(:app_c, %{domain: :core})

      core_apps = ETSBackend.by_domain(:core)
      assert length(core_apps) == 2
      names = Enum.map(core_apps, fn {name, _} -> name end)
      assert :app_a in names
      assert :app_c in names
    end

    test "returns results sorted by app name" do
      :ok = ETSBackend.register(:zebra_web, %{domain: :web})
      :ok = ETSBackend.register(:alpha_web, %{domain: :web})
      entries = ETSBackend.by_domain(:web)
      names = Enum.map(entries, fn {name, _} -> name end)
      assert names == [:alpha_web, :zebra_web]
    end

    test "returns empty list for empty registry" do
      assert ETSBackend.by_domain(:core) == []
    end
  end

  describe "update/2" do
    test "updates metadata for existing app" do
      :ok = ETSBackend.register(:test_app, %{domain: :core, status: :starting})
      :ok = ETSBackend.update(:test_app, %{status: :running})
      {:ok, meta} = ETSBackend.lookup(:test_app)
      assert meta.status == :running
      assert meta.domain == :core
    end

    test "returns {:error, :not_found} for unregistered app" do
      assert {:error, :not_found} = ETSBackend.update(:nonexistent, %{status: :running})
    end

    test "updates updated_at timestamp" do
      :ok = ETSBackend.register(:test_app, %{domain: :core})
      {:ok, meta1} = ETSBackend.lookup(:test_app)
      Process.sleep(10)
      :ok = ETSBackend.update(:test_app, %{status: :running})
      {:ok, meta2} = ETSBackend.lookup(:test_app)
      assert DateTime.compare(meta2.updated_at, meta1.updated_at) in [:gt, :eq]
    end

    test "merges with existing metadata" do
      :ok = ETSBackend.register(:test_app, %{domain: :core, version: "1.0"})
      :ok = ETSBackend.update(:test_app, %{status: :running, extra: :data})
      {:ok, meta} = ETSBackend.lookup(:test_app)
      assert meta.domain == :core
      assert meta.version == "1.0"
      assert meta.status == :running
      assert meta.extra == :data
    end
  end

  describe "count/0" do
    test "returns 0 for empty registry" do
      assert ETSBackend.count() == 0
    end

    test "returns correct count after registrations" do
      :ok = ETSBackend.register(:app_a, %{})
      :ok = ETSBackend.register(:app_b, %{})
      :ok = ETSBackend.register(:app_c, %{})
      assert ETSBackend.count() == 3
    end

    test "returns correct count after unregistrations" do
      :ok = ETSBackend.register(:app_a, %{})
      :ok = ETSBackend.register(:app_b, %{})
      :ok = ETSBackend.unregister(:app_a)
      assert ETSBackend.count() == 1
    end
  end

  describe "clear/0" do
    test "removes all entries" do
      :ok = ETSBackend.register(:app_a, %{})
      :ok = ETSBackend.register(:app_b, %{})
      assert :ok = ETSBackend.clear()
      assert ETSBackend.count() == 0
      assert ETSBackend.list_all() == []
    end

    test "is safe to call on empty registry" do
      assert :ok = ETSBackend.clear()
    end
  end

  describe "table_name/0" do
    test "returns the ETS table name" do
      assert ETSBackend.table_name() == :prismatic_supervisor_registry
    end
  end

  describe "concurrent access" do
    test "handles concurrent registrations" do
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            app_name = :"concurrent_app_#{i}"
            ETSBackend.register(app_name, %{domain: :platform, index: i})
          end)
        end

      results = Task.await_many(tasks, 5_000)
      assert Enum.all?(results, &(&1 == :ok))
      assert ETSBackend.count() == 50
    end

    test "handles concurrent reads and writes" do
      :ok = ETSBackend.register(:shared_app, %{domain: :core, counter: 0})

      writers =
        for i <- 1..20 do
          Task.async(fn ->
            ETSBackend.update(:shared_app, %{counter: i})
          end)
        end

      readers =
        for _i <- 1..20 do
          Task.async(fn ->
            ETSBackend.lookup(:shared_app)
          end)
        end

      Task.await_many(writers ++ readers, 5_000)

      # Final state should exist
      {:ok, meta} = ETSBackend.lookup(:shared_app)
      assert is_integer(meta.counter)
    end
  end
end
