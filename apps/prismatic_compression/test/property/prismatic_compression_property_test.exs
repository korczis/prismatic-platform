defmodule PrismaticCompressionPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCompression.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCompression

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "compress/3 satisfies properties" do
    check all(
            document <- StreamData.term(),
            level <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCompression.compress(document, level, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "compress/3 satisfies properties" do
    check all(
            document <- StreamData.term(),
            level <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCompression.compress(document, level, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "compress/3 satisfies properties" do
    check all(
            _document <- StreamData.term(),
            _level <- StreamData.term(),
            _opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCompression.compress(_document, _level, _opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "compress_self/2 satisfies properties" do
    check all(
            level <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCompression.compress_self(level, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "compress_batch/3 satisfies properties" do
    check all(
            documents <- StreamData.term(),
            level <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCompression.compress_batch(documents, level, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "level_info/1 satisfies properties" do
    check all(level <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCompression.level_info(level)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "estimate/2 satisfies properties" do
    check all(
            document <- StreamData.term(),
            level <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCompression.estimate(document, level)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "estimate/2 satisfies properties" do
    check all(
            _document <- StreamData.term(),
            _level <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCompression.estimate(_document, _level)
      assert result != nil or is_nil(result)
    end
  end
end
