defmodule PrismaticCore.TypesPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCore.Types.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Types

  @tag :property
  property "uuid?/1 returns boolean for any input" do
    check all value <- StreamData.term() do
      result = Types.uuid?(value)
      assert is_boolean(result)
    end
  end

  @tag :property
  property "to_string_safe/1 returns string for any input" do
    check all value <- StreamData.term() do
      result = Types.to_string_safe(value)
      assert is_binary(result)
    end
  end

  @tag :property
  property "validate_required_keys/2 returns ok or error tuple" do
    check all map <- StreamData.map_of(StreamData.atom(:alphanumeric), StreamData.term()),
              required_keys <- StreamData.list_of(StreamData.atom(:alphanumeric), max_length: 5) do
      result = Types.validate_required_keys(map, required_keys)
      assert match?(:ok, result) or match?({:error, _}, result)
    end
  end

  @tag :property
  property "error/3 returns error tuple" do
    check all reason <- StreamData.atom(:alphanumeric),
              message <- StreamData.string(:alphanumeric, min_length: 1),
              context <- StreamData.string(:alphanumeric) do
      result = Types.error(reason, message, context)
      assert match?({:error, _}, result)
    end
  end

  @tag :property
  property "success/1 returns ok tuple" do
    check all data <- StreamData.term() do
      result = Types.success(data)
      assert match?({:ok, _}, result)
    end
  end
end
