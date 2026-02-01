defmodule PrismaticApi.SDK.PythonGeneratorTest do
  @moduledoc """
  Comprehensive tests for Python SDK Generator.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.SDK.PythonGenerator

  describe "write_to_disk/2" do
    test "writes files to specified directory" do
      files = %{
        "prismatic_api/__init__.py" => "# init",
        "pyproject.toml" => "[project]",
        "README.md" => "# Test"
      }

      temp_dir = Path.join(System.tmp_dir!(), "py_sdk_test_#{:rand.uniform(10000)}")

      try do
        result = PythonGenerator.write_to_disk(files, temp_dir)
        assert :ok = result

        assert File.exists?(Path.join(temp_dir, "prismatic_api/__init__.py"))
        assert File.exists?(Path.join(temp_dir, "pyproject.toml"))
        assert File.exists?(Path.join(temp_dir, "README.md"))
      after
        File.rm_rf!(temp_dir)
      end
    end

    test "creates nested directories" do
      files = %{
        "prismatic_api/endpoints/__init__.py" => "# endpoints init"
      }

      temp_dir = Path.join(System.tmp_dir!(), "py_sdk_nested_#{:rand.uniform(10000)}")

      try do
        result = PythonGenerator.write_to_disk(files, temp_dir)
        assert :ok = result

        assert File.dir?(Path.join(temp_dir, "prismatic_api/endpoints"))
      after
        File.rm_rf!(temp_dir)
      end
    end

    test "returns error for invalid path" do
      files = %{"test.py" => "content"}
      invalid_path = "/nonexistent/readonly/invalid/path"

      result = PythonGenerator.write_to_disk(files, invalid_path)
      assert {:error, _} = result
    end
  end
end
