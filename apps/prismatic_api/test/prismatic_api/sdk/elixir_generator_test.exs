defmodule PrismaticApi.SDK.ElixirGeneratorTest do
  @moduledoc """
  Comprehensive tests for Elixir SDK Generator.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.SDK.ElixirGenerator

  describe "write_to_disk/2" do
    test "writes files to the specified directory" do
      files = %{
        "lib/test_client.ex" => "defmodule TestClient do\nend",
        "mix.exs" => "# mix.exs content",
        "README.md" => "# Test Client"
      }

      temp_dir = Path.join(System.tmp_dir!(), "elixir_sdk_test_#{:rand.uniform(10000)}")

      try do
        result = ElixirGenerator.write_to_disk(files, temp_dir)
        assert :ok = result

        assert File.exists?(Path.join(temp_dir, "lib/test_client.ex"))
        assert File.exists?(Path.join(temp_dir, "mix.exs"))
        assert File.exists?(Path.join(temp_dir, "README.md"))
      after
        File.rm_rf!(temp_dir)
      end
    end

    test "creates necessary directories" do
      files = %{
        "lib/client/middleware/auth.ex" => "defmodule Auth do\nend"
      }

      temp_dir = Path.join(System.tmp_dir!(), "elixir_sdk_nested_#{:rand.uniform(10000)}")

      try do
        result = ElixirGenerator.write_to_disk(files, temp_dir)
        assert :ok = result

        assert File.dir?(Path.join(temp_dir, "lib/client/middleware"))
      after
        File.rm_rf!(temp_dir)
      end
    end

    test "returns error for invalid path" do
      files = %{"test.ex" => "content"}
      invalid_path = "/nonexistent/readonly/path/that/should/fail"

      result = ElixirGenerator.write_to_disk(files, invalid_path)
      assert {:error, _} = result
    end
  end
end
