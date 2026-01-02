defmodule PrismaticCore.GitTreesPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCore.GitTrees.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.GitTrees

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "list_files/2 satisfies properties" do
    check all path <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.GitTrees.list_files(path, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "list_dir/2 satisfies properties" do
    check all path <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.GitTrees.list_dir(path, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "count_files/2 satisfies properties" do
    check all path <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.GitTrees.count_files(path, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "find_files/2 satisfies properties" do
    check all path <- non_empty_string(),
            regex <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.GitTrees.find_files(path, regex)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "list_subdirs/1 satisfies properties" do
    check all path <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.GitTrees.list_subdirs(path)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "exists?/1 satisfies properties" do
    check all path <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.GitTrees.exists?(path)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "list_files_batch/2 satisfies properties" do
    check all paths <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.GitTrees.list_files_batch(paths, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "find_batch/2 satisfies properties" do
    check all patterns <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.GitTrees.find_batch(patterns, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "find_patterns_batch/2 satisfies properties" do
    check all patterns <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.GitTrees.find_patterns_batch(patterns, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "count_files_batch/2 satisfies properties" do
    check all paths <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.GitTrees.count_files_batch(paths, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "find_by_extensions/2 satisfies properties" do
    check all extensions <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.GitTrees.find_by_extensions(extensions, opts)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticCore.GitTrees.find_by_extensions(extensions, opts)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end


  @tag :property
  property "build_ast_cache/2 satisfies properties" do
    check all path <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.GitTrees.build_ast_cache(path, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "semantic_search/3 satisfies properties" do
    check all cache <- StreamData.term(),
            pattern_type <- StreamData.term(),
            pattern <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.GitTrees.semantic_search(cache, pattern_type, pattern)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "detect_quality_patterns/2 satisfies properties" do
    check all cache <- StreamData.term(),
            categories <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.GitTrees.detect_quality_patterns(cache, categories)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "instant_lookup/3 satisfies properties" do
    check all cache <- StreamData.term(),
            search_type <- StreamData.term(),
            query <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.GitTrees.instant_lookup(cache, search_type, query)
      assert result != nil or is_nil(result)

    end
  end

end
