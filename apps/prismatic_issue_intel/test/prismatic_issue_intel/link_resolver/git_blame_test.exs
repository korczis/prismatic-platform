defmodule PrismaticIssueIntel.LinkResolver.GitBlameTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.LinkResolver.GitBlame

  describe "git_available?/0" do
    test "returns a boolean" do
      assert is_boolean(GitBlame.git_available?())
    end
  end

  describe "last_touched/2" do
    test "returns an ok-or-error tuple for a missing file" do
      result = GitBlame.last_touched("nonexistent/path/file.ex", 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "history/2" do
    test "returns an ok-or-error tuple" do
      result = GitBlame.history("nonexistent/file.ex", 10)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "introduced_in/2" do
    test "returns a result for unknown symbol without crashing" do
      result = GitBlame.introduced_in("nonexistent.ex", "some_symbol")

      assert is_nil(result) or is_binary(result) or
               match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
