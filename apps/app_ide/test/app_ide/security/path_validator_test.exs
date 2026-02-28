defmodule AppIde.Security.PathValidatorTest do
  use ExUnit.Case, async: true

  alias AppIde.Security.PathValidator

  @workspace "/tmp/test_workspace"

  describe "validate/2" do
    test "allows valid paths within workspace" do
      assert :ok = PathValidator.validate("src/main.ex", @workspace)
      assert :ok = PathValidator.validate("lib/module.ex", @workspace)
      assert :ok = PathValidator.validate("test/test.exs", @workspace)
    end

    test "blocks path traversal attempts" do
      assert {:error, :blocked_path_component} =
               PathValidator.validate("../../../etc/passwd", @workspace)

      assert {:error, :blocked_path_component} =
               PathValidator.validate("src/../../secret", @workspace)
    end

    test "blocks tilde expansion" do
      assert {:error, :blocked_path_component} =
               PathValidator.validate("~/secret", @workspace)
    end

    test "blocks sensitive files" do
      assert {:error, :sensitive_file_blocked} =
               PathValidator.validate("config/.env", @workspace)

      assert {:error, :sensitive_file_blocked} =
               PathValidator.validate(".ssh/id_rsa", @workspace)

      assert {:error, :sensitive_file_blocked} =
               PathValidator.validate("keys/server.pem", @workspace)

      assert {:error, :sensitive_file_blocked} =
               PathValidator.validate("secrets.json", @workspace)
    end
  end

  describe "sensitive_file?/1" do
    test "identifies sensitive file patterns" do
      assert PathValidator.sensitive_file?(".env")
      assert PathValidator.sensitive_file?(".ssh/id_rsa")
      assert PathValidator.sensitive_file?(".aws/credentials")
      assert PathValidator.sensitive_file?("server.pem")
      assert PathValidator.sensitive_file?("private.key")
      assert PathValidator.sensitive_file?("secrets.yml")
      assert PathValidator.sensitive_file?("secrets.json")
    end

    test "allows non-sensitive files" do
      refute PathValidator.sensitive_file?("main.ex")
      refute PathValidator.sensitive_file?("README.md")
      refute PathValidator.sensitive_file?("mix.exs")
      refute PathValidator.sensitive_file?("config.exs")
    end
  end
end
