defmodule PrismaticOsintSources.Adapters.Global.GitHubCodeTest do
  @moduledoc """
  Tests for GitHubCode OSINT adapter.
  Unit, functional, and contract tests for GitHub code search lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.GitHubCode

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes with valid token" do
      assert {:ok, state} = GitHubCode.init(token: "test-github-token")
      assert state.token == "test-github-token"
    end

    test "initializes without token" do
      assert {:ok, state} = GitHubCode.init([])
      assert is_map(state)
    end

    test "initializes with custom timeout" do
      assert {:ok, state} = GitHubCode.init(token: "test", timeout: 60_000)
      assert state.timeout == 60_000
    end
  end

  describe "name/0" do
    test "returns :github_code atom" do
      assert GitHubCode.name() == :github_code
    end
  end

  describe "run/2" do
    setup do
      {:ok, state} = GitHubCode.init(token: "test-token")
      {:ok, state: state}
    end

    test "accepts code search query string", %{state: state} do
      result = GitHubCode.run("api_key filename:.env", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts map with query key", %{state: state} do
      result = GitHubCode.run(%{query: "password"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "behaviour implementation" do
    test "exports Provider callbacks" do
      assert function_exported?(GitHubCode, :init, 1)
      assert function_exported?(GitHubCode, :run, 2)
      assert function_exported?(GitHubCode, :name, 0)
    end
  end

  describe "error handling" do
    test "init always succeeds" do
      assert {:ok, _} = GitHubCode.init([])
    end
  end
end
