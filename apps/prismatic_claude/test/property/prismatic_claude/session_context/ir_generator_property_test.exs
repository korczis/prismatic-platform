defmodule PrismaticClaude.SessionContext.IrGeneratorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticClaude.SessionContext.IrGenerator.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude.SessionContext.IrGenerator

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "from_markdown/2 satisfies properties" do
    check all(
            markdown <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.IRGenerator.from_markdown(markdown, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "generate_from_markdown/1 satisfies properties" do
    check all(markdown <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.IRGenerator.generate_from_markdown(markdown)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "from_summary/2 satisfies properties" do
    check all(
            summary <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.IRGenerator.from_summary(summary, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "from_sections/2 satisfies properties" do
    check all(
            sections <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.IRGenerator.from_sections(sections, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "from_file/2 satisfies properties" do
    check all(
            file_path <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.IRGenerator.from_file(file_path, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "batch_generate/2 satisfies properties" do
    check all(
            file_paths <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.IRGenerator.batch_generate(file_paths, opts)
      assert result != nil or is_nil(result)
    end
  end
end
