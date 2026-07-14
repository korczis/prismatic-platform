defmodule Prismatic.Mycelium.StoreMigrationTest do
  use ExUnit.Case, async: false
  # Note: doctest disabled - StoreMigration has illustrative examples
  # that aren't meant to be executed
  # doctest Prismatic.Mycelium.StoreMigration

  alias Prismatic.Mycelium.StoreMigration

  describe "StoreMigration module" do
    test "module is defined" do
      assert Code.ensure_loaded?(Prismatic.Mycelium.StoreMigration)
    end
  end

  describe "active_store/0" do
    setup do
      original_mycelium = Application.get_env(:prismatic, Prismatic.Mycelium)
      original_kuzu_store = Application.get_env(:prismatic, Prismatic.Mycelium.KuzuStore)

      on_exit(fn ->
        if original_mycelium do
          Application.put_env(:prismatic, Prismatic.Mycelium, original_mycelium)
        else
          Application.delete_env(:prismatic, Prismatic.Mycelium)
        end

        if original_kuzu_store do
          Application.put_env(:prismatic, Prismatic.Mycelium.KuzuStore, original_kuzu_store)
        else
          Application.delete_env(:prismatic, Prismatic.Mycelium.KuzuStore)
        end
      end)

      # No adapter configured => kuzu_available?/0 is false without touching KuzuDB.
      Application.put_env(:prismatic, Prismatic.Mycelium.KuzuStore, [])
      :ok
    end

    # Regression: active_store/0 used to `raise "KuzuDB unavailable and fallback
    # disabled"` (a bare string raise, banned by the ZERO doctrine). It must now
    # raise a proper StoreMigration.StoreUnavailableError exception struct while
    # preserving the original, actionable message.
    test "raises StoreUnavailableError when kuzu is unavailable and fallback is disabled" do
      Application.put_env(:prismatic, Prismatic.Mycelium,
        primary_store: :kuzu,
        fallback_enabled: false
      )

      assert_raise StoreMigration.StoreUnavailableError,
                   "KuzuDB unavailable and fallback disabled",
                   fn -> StoreMigration.active_store() end
    end

    test "falls back to MemoryStore when kuzu is unavailable and fallback is enabled" do
      Application.put_env(:prismatic, Prismatic.Mycelium,
        primary_store: :kuzu,
        fallback_enabled: true
      )

      assert StoreMigration.active_store() == Prismatic.Mycelium.EpistemicGraph.MemoryStore
    end
  end

  describe "kuzu_available?/0" do
    setup do
      original = Application.get_env(:prismatic, Prismatic.Mycelium.KuzuStore)

      on_exit(fn ->
        if original do
          Application.put_env(:prismatic, Prismatic.Mycelium.KuzuStore, original)
        else
          Application.delete_env(:prismatic, Prismatic.Mycelium.KuzuStore)
        end
      end)

      :ok
    end

    test "returns false without an adapter configured" do
      Application.put_env(:prismatic, Prismatic.Mycelium.KuzuStore, [])
      refute StoreMigration.kuzu_available?()
    end

    # Regression: kuzu_available?/0 used to swallow every failure via a bare
    # `rescue _ -> false`. A malformed :adapter config (not a
    # %PrismaticStorageKuzudb{} struct) makes PrismaticStorageKuzudb.query/2 raise
    # FunctionClauseError; the typed rescue must still catch that known
    # misconfiguration and return false instead of crashing the caller.
    test "returns false instead of crashing when :adapter is malformed" do
      Application.put_env(:prismatic, Prismatic.Mycelium.KuzuStore, adapter: :not_a_struct)
      refute StoreMigration.kuzu_available?()
    end
  end
end
