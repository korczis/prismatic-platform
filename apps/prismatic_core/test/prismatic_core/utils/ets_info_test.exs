defmodule PrismaticCore.Utils.EtsInfoTest do
  @moduledoc """
  `:ets.info/2` answers `:undefined` for a missing table; the readers under test
  must turn that into `{:error, :no_table}`, a typed raise, or the caller's
  explicit fallback — never into a value.
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.Utils.EtsInfo
  alias PrismaticCore.Utils.EtsInfo.NoTableError

  doctest PrismaticCore.Utils.EtsInfo

  setup do
    table = :ets.new(:ets_info_test, [:set, :public])
    :ets.insert(table, [{:a, 1}, {:b, 2}, {:c, 3}])

    deleted = :ets.new(:ets_info_test_deleted, [:set, :public])
    :ets.delete(deleted)

    absent_name = :"ets_info_test_absent_#{System.unique_integer([:positive])}"

    {:ok, table: table, deleted: deleted, absent_name: absent_name}
  end

  describe "the defect this module exists for" do
    test "the raw idiom leaks :undefined instead of falling back", %{deleted: deleted} do
      # Pins the BEAM behaviour the helper guards against. If this ever stops
      # holding, the helper is unnecessary — not wrong.
      assert (:ets.info(deleted, :size) || 0) == :undefined
      assert :ets.info(deleted, :size) >= 0
    end
  end

  describe "size/1 and memory/1" do
    test "report the live table's values", %{table: table} do
      assert EtsInfo.size(table) == {:ok, 3}
      assert {:ok, words} = EtsInfo.memory(table)
      assert is_integer(words) and words > 0
    end

    test "report a deleted table as :no_table", %{deleted: deleted} do
      assert EtsInfo.size(deleted) == {:error, :no_table}
      assert EtsInfo.memory(deleted) == {:error, :no_table}
    end

    test "report a never-created named table as :no_table", %{absent_name: name} do
      assert EtsInfo.size(name) == {:error, :no_table}
      assert EtsInfo.memory(name) == {:error, :no_table}
    end
  end

  describe "fetch/2" do
    test "returns any info item of a live table", %{table: table} do
      assert EtsInfo.fetch(table, :type) == {:ok, :set}
    end

    test "returns :no_table for a missing table", %{deleted: deleted} do
      assert EtsInfo.fetch(deleted, :type) == {:error, :no_table}
    end

    test "a malformed table reference is a programming error, not :no_table" do
      assert_raise ArgumentError, fn -> EtsInfo.fetch("not a table", :size) end
    end
  end

  describe "size!/1 and memory!/1" do
    test "return the live table's values", %{table: table} do
      assert EtsInfo.size!(table) == 3
      assert is_integer(EtsInfo.memory!(table))
    end

    test "raise NoTableError naming the table and the item", %{absent_name: name} do
      error = assert_raise NoTableError, fn -> EtsInfo.size!(name) end
      assert error.table == name
      assert error.item == :size
      assert Exception.message(error) =~ inspect(name)

      assert %NoTableError{item: :memory} = catch_error(EtsInfo.memory!(name))
    end
  end

  describe "size_or/2 and memory_or/2" do
    test "ignore the fallback for a live table", %{table: table} do
      assert EtsInfo.size_or(table, nil) == 3
      assert is_integer(EtsInfo.memory_or(table, nil))
    end

    test "return exactly the caller's fallback for a missing table", %{deleted: deleted} do
      assert EtsInfo.size_or(deleted, nil) == nil
      assert EtsInfo.size_or(deleted, :unavailable) == :unavailable
      assert EtsInfo.memory_or(deleted, nil) == nil
    end

    test "an empty live table is 0, which is distinct from a missing table" do
      empty = :ets.new(:ets_info_test_empty, [:set, :public])

      assert EtsInfo.size_or(empty, nil) == 0
      assert EtsInfo.size(empty) == {:ok, 0}
    end
  end
end
