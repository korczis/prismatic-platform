defmodule Prismatic.MCP.PathGuardTest do
  @moduledoc """
  Unit tests for Prismatic.MCP.PathGuard.

  Integration coverage with the Foundation file tools lives in
  foundation_13_17_test.exs and foundation_file_tools_test.exs.
  """

  use ExUnit.Case, async: true

  alias Prismatic.MCP.PathGuard

  describe "validate_read_path/1" do
    test "accepts a relative project path" do
      assert {:ok, abs} = PathGuard.validate_read_path("mix.exs")
      assert String.ends_with?(abs, "mix.exs")
    end

    test "rejects parent-directory traversal" do
      assert {:error, _} = PathGuard.validate_read_path("../../../etc/passwd")
    end
  end

  describe "validate_write_path/1" do
    test "rejects paths under denied patterns" do
      assert {:error, _} = PathGuard.validate_write_path("_build/prod/lib/app.beam")
    end
  end

  describe "validate_glob_pattern/1" do
    test "accepts a safe glob" do
      assert {:ok, "**/*.ex"} = PathGuard.validate_glob_pattern("**/*.ex")
    end

    test "rejects traversal in glob" do
      assert {:error, _} = PathGuard.validate_glob_pattern("../../../*")
    end

    test "rejects absolute paths" do
      assert {:error, _} = PathGuard.validate_glob_pattern("/etc/*")
    end

    test "rejects home expansion" do
      assert {:error, _} = PathGuard.validate_glob_pattern("~/*")
    end
  end

  describe "validate_read_paths/1" do
    test "returns empty list for empty input" do
      assert {:ok, []} = PathGuard.validate_read_paths([])
    end

    test "short-circuits on first failure" do
      assert {:error, _} = PathGuard.validate_read_paths(["mix.exs", "../../../etc/passwd"])
    end
  end

  describe "project_root/0 and within_project?/1" do
    test "project_root returns a binary path" do
      assert is_binary(PathGuard.project_root())
    end

    test "within_project? is true for project file" do
      assert PathGuard.within_project?(Path.join(PathGuard.project_root(), "mix.exs"))
    end

    test "within_project? is false for outside path" do
      refute PathGuard.within_project?("/etc/passwd")
    end
  end
end
