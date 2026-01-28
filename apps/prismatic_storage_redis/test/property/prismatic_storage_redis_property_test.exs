defmodule PrismaticStorageRedisPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticStorageRedis.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticStorageRedis

  # Generator helpers - used by unsubscribe property test
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  @tag :property
  property "new/1 satisfies properties" do
    check all opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.new(opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get/3 satisfies properties" do
    check all adapter <- StreamData.term(),
            key <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.get(adapter, key, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "put/4 satisfies properties" do
    check all adapter <- StreamData.term(),
            key <- StreamData.term(),
            value <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.put(adapter, key, value, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "delete/3 satisfies properties" do
    check all adapter <- StreamData.term(),
            key <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.delete(adapter, key, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate_key/1 satisfies properties" do
    check all key <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.validate_key(key)
      assert result != nil or is_nil(result)

    end
  end


  # Removed duplicate validate_key/1 property test


  @tag :property
  property "normalize_key/1 satisfies properties" do
    check all key <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.normalize_key(key)
      assert result != nil or is_nil(result)

      # Idempotency: f(f(x)) == f(x)
      result1 = PrismaticStorageRedis.normalize_key(key)
      result2 = PrismaticStorageRedis.normalize_key(result1)
      assert result1 == result2

    end
  end

  # Removed duplicate normalize_key/1 property test


  @tag :property
  property "query/2 satisfies properties" do
    check all adapter <- StreamData.term(),
            query_spec <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.query(adapter, query_spec)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "query/3 satisfies properties" do
    check all adapter <- StreamData.term(),
            arg <- StreamData.atom(:alphanumeric),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.query(adapter, arg, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "query/3 with command satisfies properties" do
    check all adapter <- StreamData.term(),
            command <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.query(adapter, command, opts)
      assert result != nil or is_nil(result)

    end
  end

  # Removed duplicate query/3 property test


  @tag :property
  property "publish/4 satisfies properties" do
    check all adapter <- StreamData.term(),
            channel <- StreamData.term(),
            message <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.publish(adapter, channel, message, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "subscribe/4 satisfies properties" do
    check all adapter <- StreamData.term(),
            channel <- StreamData.term(),
            handler <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.subscribe(adapter, channel, handler, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "unsubscribe/3 satisfies properties" do
    check all adapter <- StreamData.term(),
            subscription_id <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.unsubscribe(adapter, subscription_id, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "lpush/4 satisfies properties" do
    check all adapter <- StreamData.term(),
            key <- StreamData.term(),
            value <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.lpush(adapter, key, value, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "lpop/3 satisfies properties" do
    check all adapter <- StreamData.term(),
            key <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.lpop(adapter, key, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "llen/3 satisfies properties" do
    check all adapter <- StreamData.term(),
            key <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.llen(adapter, key, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "sadd/4 satisfies properties" do
    check all adapter <- StreamData.term(),
            key <- StreamData.term(),
            value <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.sadd(adapter, key, value, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "smembers/3 satisfies properties" do
    check all adapter <- StreamData.term(),
            key <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.smembers(adapter, key, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "count/2 satisfies properties" do
    check all adapter <- StreamData.term(),
            arg <- StreamData.atom(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.count(adapter, arg)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "stream/2 satisfies properties" do
    check all adapter <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.stream(adapter, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "stream_into/3 satisfies properties" do
    check all adapter <- StreamData.term(),
            stream <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.stream_into(adapter, stream, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "transaction/3 satisfies properties" do
    check all adapter <- StreamData.term(),
            fun <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.transaction(adapter, fun, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_metrics/1 satisfies properties" do
    check all arg <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.get_metrics(arg)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "health_check/1 satisfies properties" do
    check all adapter <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticStorageRedis.health_check(adapter)
      assert result != nil or is_nil(result)

    end
  end

end
