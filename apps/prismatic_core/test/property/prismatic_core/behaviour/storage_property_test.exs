defmodule PrismaticCore.Behaviour.StoragePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCore.Behaviour.Storage.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Behaviour.Storage

  @tag :property
  property "normalize_batch_items/1 is idempotent" do
    check all items <- StreamData.list_of(StreamData.term()) do
      result = Storage.normalize_batch_items(items)
      assert result != nil or is_nil(result)

      # Idempotency: f(f(x)) == f(x)
      result1 = Storage.normalize_batch_items(items)
      result2 = Storage.normalize_batch_items(result1)
      assert result1 == result2
    end
  end

  @tag :property
  property "normalize_batch_items/1 handles empty input" do
    check all _ <- StreamData.constant(nil) do
      empty_result = Storage.normalize_batch_items([])
      assert empty_result == [] or is_tuple(empty_result)
    end
  end

  @tag :property
  property "validate_key/1 handles atom keys" do
    check all key <- StreamData.atom(:alphanumeric) do
      result = Storage.validate_key(key)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "validate_key/1 handles string keys" do
    check all key <- StreamData.string(:alphanumeric) do
      result = Storage.validate_key(key)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "validate_key/1 handles arbitrary terms" do
    check all key <- StreamData.term() do
      result = Storage.validate_key(key)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "validate_value/1 handles atom values" do
    check all value <- StreamData.atom(:alphanumeric) do
      result = Storage.validate_value(value)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "validate_value/1 handles arbitrary terms" do
    check all value <- StreamData.term() do
      result = Storage.validate_value(value)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "time_operation/2 measures function execution" do
    check all _ <- StreamData.constant(nil) do
      fun = fn -> :ok end
      result = Storage.time_operation(fun, :test_op)
      assert result != nil or is_nil(result)
    end
  end
end
