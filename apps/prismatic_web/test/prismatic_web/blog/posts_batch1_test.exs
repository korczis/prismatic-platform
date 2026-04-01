defmodule PrismaticWeb.Blog.PostsBatch1Test do
  @moduledoc """
  Tests for PrismaticWeb.Blog.PostsBatch1 blog post content module.
  Verifies content generation functions return valid strings.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Blog.PostsBatch1

  describe "PostsBatch1 content generation" do
    test "module is defined and compiled" do
      assert Code.ensure_loaded?(PostsBatch1)
    end

    test "exported functions return string content" do
      exports = PostsBatch1.__info__(:functions)

      for {func, 0} <- exports,
          func not in [:__info__, :module_info] do
        result = apply(PostsBatch1, func, [])
        assert is_binary(result), "#{func}/0 should return a string, got: #{inspect(result)}"
        assert String.length(result) > 100, "#{func}/0 content should be substantial"
      end
    end
  end
end
