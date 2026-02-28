defmodule PrismaticApi.SDK.TypeScriptGeneratorTest do
  @moduledoc """
  Comprehensive tests for TypeScript SDK Generator.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.SDK.TypeScriptGenerator

  describe "write_to_disk/2" do
    test "writes files to specified directory" do
      files = %{
        "src/index.ts" => "export {}",
        "package.json" => "{}",
        "README.md" => "# Test"
      }

      temp_dir = Path.join(System.tmp_dir!(), "ts_sdk_test_#{:rand.uniform(10000)}")

      try do
        result = TypeScriptGenerator.write_to_disk(files, temp_dir)
        assert :ok = result

        assert File.exists?(Path.join(temp_dir, "src/index.ts"))
        assert File.exists?(Path.join(temp_dir, "package.json"))
        assert File.exists?(Path.join(temp_dir, "README.md"))
      after
        File.rm_rf!(temp_dir)
      end
    end

    test "creates nested directories" do
      files = %{
        "src/endpoints/storage.ts" => "export {}"
      }

      temp_dir = Path.join(System.tmp_dir!(), "ts_sdk_nested_#{:rand.uniform(10000)}")

      try do
        result = TypeScriptGenerator.write_to_disk(files, temp_dir)
        assert :ok = result

        assert File.dir?(Path.join(temp_dir, "src/endpoints"))
      after
        File.rm_rf!(temp_dir)
      end
    end

    test "returns error for invalid path" do
      files = %{"test.ts" => "content"}
      invalid_path = "/nonexistent/readonly/invalid/path"

      result = TypeScriptGenerator.write_to_disk(files, invalid_path)
      assert {:error, _} = result
    end
  end
end
