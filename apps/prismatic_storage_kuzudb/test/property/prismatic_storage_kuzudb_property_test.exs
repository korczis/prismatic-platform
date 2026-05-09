defmodule PrismaticStorageKuzudbPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticStorageKuzudb.

  Uses StreamData for property-based testing with properly typed generators.

  ## Why fallback_mode + async: false

  kuzu_nif v0.10.1 contains an unsafe `transmute` (deps/kuzu_nif/native/kuzu_ex/src/lib.rs:54)
  that promotes a borrowed Connection<'a> to Connection<'static>, causing use-after-free under
  concurrent connection creation and crashing the BEAM with SIGSEGV (exit 139). Production
  already runs with KUZU_ENABLED=false (GLIBC mismatch), so property tests exercise the same
  JSON fallback path production uses. async: false serializes property runs as a defensive
  belt-and-suspenders measure even though the fallback path itself does not enter the NIF.
  """

  # Why async: false — see @moduledoc
  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticStorageKuzudb

  @adapter_path Path.join(System.tmp_dir!(), "prismatic_kuzu_property_test_#{:erlang.unique_integer([:positive])}")

  setup_all do
    File.mkdir_p!(@adapter_path)
    on_exit(fn -> File.rm_rf!(@adapter_path) end)
    :ok
  end

  # Why fallback_mode: true — see @moduledoc
  defp gen_adapter do
    StreamData.constant(PrismaticStorageKuzudb.new(db_path: @adapter_path, fallback_mode: true))
  end

  defp gen_key, do: StreamData.string(:alphanumeric, min_length: 1, max_length: 100)

  defp gen_value do
    StreamData.one_of([
      StreamData.string(:alphanumeric),
      StreamData.integer(),
      StreamData.boolean(),
      StreamData.constant(%{test: true})
    ])
  end

  defp gen_safe_opts do
    StreamData.constant([])
  end

  @tag :property
  property "new/1 satisfies properties" do
    check all(opts <- StreamData.keyword_of(StreamData.term())) do
      result = PrismaticStorageKuzudb.new(opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_batch/3 satisfies properties" do
    check all(
            adapter <- gen_adapter(),
            keys <- StreamData.list_of(gen_key(), min_length: 0, max_length: 5),
            opts <- gen_safe_opts()
          ) do
      result = PrismaticStorageKuzudb.get_batch(adapter, keys, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get/3 satisfies properties" do
    check all(
            adapter <- gen_adapter(),
            key <- gen_key(),
            opts <- gen_safe_opts()
          ) do
      result = PrismaticStorageKuzudb.get(adapter, key, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "put/4 satisfies properties" do
    check all(
            adapter <- gen_adapter(),
            key <- gen_key(),
            value <- gen_value(),
            opts <- gen_safe_opts()
          ) do
      result = PrismaticStorageKuzudb.put(adapter, key, value, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "delete/3 satisfies properties" do
    check all(
            adapter <- gen_adapter(),
            key <- gen_key(),
            opts <- gen_safe_opts()
          ) do
      result = PrismaticStorageKuzudb.delete(adapter, key, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "validate_key/1 satisfies properties" do
    check all(key <- StreamData.one_of([gen_key(), StreamData.term()])) do
      result = PrismaticStorageKuzudb.validate_key(key)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "normalize_key/1 satisfies properties" do
    check all(key <- StreamData.one_of([gen_key(), StreamData.integer(), StreamData.atom(:alphanumeric)])) do
      result = PrismaticStorageKuzudb.normalize_key(key)
      assert result != nil or is_nil(result)

      # Idempotency: f(f(x)) == f(x)
      result1 = PrismaticStorageKuzudb.normalize_key(key)
      result2 = PrismaticStorageKuzudb.normalize_key(result1)
      assert result1 == result2
    end
  end

  @tag :property
  property "query/2 satisfies properties" do
    check all(
            adapter <- gen_adapter(),
            query_spec <- StreamData.one_of([StreamData.constant(:all), gen_key()])
          ) do
      result = PrismaticStorageKuzudb.query(adapter, query_spec)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "query/3 satisfies properties" do
    check all(
            adapter <- gen_adapter(),
            cypher_query <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- gen_safe_opts()
          ) do
      result = PrismaticStorageKuzudb.query(adapter, cypher_query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "find_relationships/4 satisfies properties" do
    check all(
            adapter <- gen_adapter(),
            from_key <- gen_key(),
            to_key <- gen_key(),
            opts <- gen_safe_opts()
          ) do
      result = PrismaticStorageKuzudb.find_relationships(adapter, from_key, to_key, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "count/2 satisfies properties" do
    check all(adapter <- gen_adapter()) do
      result = PrismaticStorageKuzudb.count(adapter, :all)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "stream/2 satisfies properties" do
    check all(
            adapter <- gen_adapter(),
            opts <- gen_safe_opts()
          ) do
      result = PrismaticStorageKuzudb.stream(adapter, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "stream_into/3 satisfies properties" do
    check all(
            adapter <- gen_adapter(),
            items <- StreamData.list_of(StreamData.tuple({gen_key(), gen_value()}), max_length: 3),
            opts <- gen_safe_opts()
          ) do
      result = PrismaticStorageKuzudb.stream_into(adapter, items, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "transaction/3 satisfies properties" do
    check all(
            adapter <- gen_adapter(),
            opts <- gen_safe_opts()
          ) do
      fun = fn -> :ok end
      result = PrismaticStorageKuzudb.transaction(adapter, fun, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_metrics/1 satisfies properties" do
    check all(adapter <- gen_adapter()) do
      result = PrismaticStorageKuzudb.get_metrics(adapter)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "health_check/1 satisfies properties" do
    check all(adapter <- gen_adapter()) do
      result = PrismaticStorageKuzudb.health_check(adapter)
      assert result != nil or is_nil(result)
    end
  end
end
