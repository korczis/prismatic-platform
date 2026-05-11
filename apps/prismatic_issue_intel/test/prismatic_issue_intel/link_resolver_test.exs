defmodule PrismaticIssueIntel.LinkResolverTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.LinkResolver

  describe "resolve/2" do
    test "returns a list for empty input" do
      assert is_list(LinkResolver.resolve([]))
    end

    test "returns a list for an affected_modules input" do
      input = [%{module: "PrismaticIssueIntel.Issue", file: "lib/prismatic_issue_intel/issue.ex"}]
      assert is_list(LinkResolver.resolve(input))
    end
  end

  describe "find_adrs/2" do
    test "returns a list (possibly empty)" do
      assert is_list(LinkResolver.find_adrs([]))
    end
  end

  describe "find_docs/2" do
    test "returns a list" do
      assert is_list(LinkResolver.find_docs([]))
    end
  end

  describe "find_tests/2" do
    test "returns a list" do
      assert is_list(LinkResolver.find_tests([]))
    end
  end

  describe "find_recent_commits/2" do
    test "returns a list" do
      assert is_list(LinkResolver.find_recent_commits([]))
    end
  end

  describe "test_extensions/0" do
    test "returns a non-empty list of strings" do
      result = LinkResolver.test_extensions()
      assert is_list(result)
      assert length(result) > 0
      assert Enum.all?(result, &is_binary/1)
    end
  end
end
