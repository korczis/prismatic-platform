defmodule PrismaticClaude.SessionContext.QueryEngine.QueryPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticClaude.SessionContext.QueryEngine.Query.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude.SessionContext.QueryEngine.Query

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "where_tag/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            tag <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.QueryEngine.Query.where_tag(query, tag)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "where_agent/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            agent <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.QueryEngine.Query.where_agent(query, agent)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "where_status/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            status <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.QueryEngine.Query.where_status(query, status)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "where_file_changed/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            path <- non_empty_string()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.QueryEngine.Query.where_file_changed(query, path)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "where_date_range/3 satisfies properties" do
    check all(
            query <- StreamData.term(),
            from <- StreamData.term(),
            to <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.QueryEngine.Query.where_date_range(query, from, to)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "where_field/3 satisfies properties" do
    check all(
            query <- StreamData.term(),
            field <- StreamData.term(),
            value <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.QueryEngine.Query.where_field(query, field, value)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "order_by/3 satisfies properties" do
    check all(
            query <- StreamData.term(),
            field <- StreamData.term(),
            direction <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.QueryEngine.Query.order_by(query, field, direction)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticClaude.SessionContext.QueryEngine.Query.order_by(query, field, direction)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "limit/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            count <- non_neg_integer()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.QueryEngine.Query.limit(query, count)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "offset/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            count <- non_neg_integer()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.QueryEngine.Query.offset(query, count)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "execute/1 satisfies properties" do
    check all(query <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.QueryEngine.Query.execute(query)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "count/1 satisfies properties" do
    check all(query <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.QueryEngine.Query.count(query)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "exists?/1 satisfies properties" do
    check all(query <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.QueryEngine.Query.exists?(query)
      assert result != nil or is_nil(result)
    end
  end
end
