defmodule Prismatic.IR.BEAM.RegistryTest do
  @moduledoc """
  REGRESSION (#2110): `Registry.count/0` was `:ets.info(@table_name, :size) || 0`.
  Without a running registry its table does not exist, `:ets.info/2` answers
  `:undefined`, and `||` keeps it, so the count (spec `non_neg_integer()`) was the
  atom `:undefined`. It now raises the typed `EtsInfo.NoTableError`, like `all/0`
  and `lookup/3` already fail for a missing table.

  The registry owns fixed, named tables, so this module is synchronous.
  """

  use ExUnit.Case, async: false

  alias Prismatic.IR.BEAM.{Capability, Registry}
  alias PrismaticCore.Utils.EtsInfo.NoTableError

  test "count/0 and stats/0 raise the typed error when the registry is not running" do
    # Nothing in the application starts the registry; a registry left behind by
    # another (linked, already finished) test is stopped so the table is gone.
    if pid = Process.whereis(Registry), do: GenServer.stop(pid)
    assert :ets.whereis(:beam_capabilities) == :undefined

    assert_raise NoTableError, fn -> Registry.count() end
    assert_raise ArgumentError, fn -> Registry.stats() end
  end

  describe "a running registry" do
    setup do
      start_supervised!({Registry, telemetry: false})
      :ok
    end

    test "count/0 and stats/0 measure an empty registry" do
      assert Registry.count() == 0
      assert %{total_count: 0, memory_usage_words: words} = Registry.stats()
      assert is_integer(words) and words > 0
    end

    test "register/1, lookup/3 and exists?/3 round-trip one capability" do
      capability = Capability.new(String, :upcase, 1, domain: :storage, category: :cpu_bound)

      assert :ok = Registry.register(capability)

      assert {:ok, %Capability{module: String, function: :upcase}} =
               Registry.lookup(String, :upcase, 1)

      assert Registry.exists?(String, :upcase, 1)
      refute Registry.exists?(String, :upcase, 2)
      assert {:error, :not_found} = Registry.lookup(String, :downcase, 1)
      assert Registry.count() == 1
    end

    test "register_batch/1 indexes by_domain/1, by_category/1, by_performance_class/1" do
      capabilities = [
        Capability.new(Enum, :map, 2, domain: :orchestration, category: :cpu_bound),
        Capability.new(File, :read, 1,
          domain: :storage,
          category: :io_bound,
          performance_class: :fast
        )
      ]

      assert :ok = Registry.register_batch(capabilities)
      assert Registry.count() == 2

      assert [%Capability{function: :read}] = Registry.by_domain(:storage)
      assert [%Capability{function: :map}] = Registry.by_category(:cpu_bound)
      assert [%Capability{function: :read}] = Registry.by_performance_class(:fast)
      assert [%Capability{function: :map}] = Registry.query(domain: :orchestration)
      assert length(Registry.all()) == 2
      assert %{total_count: 2, by_domain: %{storage: 1, orchestration: 1}} = Registry.stats()
    end

    test "clear/0 empties the registry and its indexes" do
      :ok = Registry.register(Capability.new(Map, :get, 2, domain: :storage))
      assert Registry.count() == 1

      assert :ok = Registry.clear()
      assert Registry.count() == 0
      assert Registry.by_domain(:storage) == []
    end
  end
end
