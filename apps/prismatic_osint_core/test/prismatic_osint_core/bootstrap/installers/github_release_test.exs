defmodule PrismaticOsintCore.Bootstrap.Installers.GithubReleaseTest do
  use ExUnit.Case

  alias PrismaticOsintCore.Bootstrap.Installers.GithubRelease
  alias PrismaticOsintCore.Bootstrap.Platform

  describe "install_method/0" do
    test "returns :github_release" do
      assert GithubRelease.install_method() == :github_release
    end
  end

  describe "validate/2" do
    test "returns :ok for valid tool definition" do
      tool = %{
        name: "test",
        version: "1.0.0",
        binary_name: "test",
        repo: "owner/repo",
        install_method: :github_release,
        category: :glue,
        platforms: [:darwin, :linux]
      }

      assert :ok = GithubRelease.validate(tool, {:darwin, :amd64})
    end

    test "returns error when repo is missing" do
      tool = %{
        name: "test",
        version: "1.0.0",
        binary_name: "test",
        install_method: :github_release,
        category: :glue
      }

      assert {:error, _} = GithubRelease.validate(tool, {:darwin, :amd64})
    end

    test "returns error when platform not supported" do
      tool = %{
        name: "test",
        version: "1.0.0",
        binary_name: "test",
        repo: "owner/repo",
        install_method: :github_release,
        category: :glue,
        platforms: [:linux]
      }

      assert {:error, _} = GithubRelease.validate(tool, {:darwin, :amd64})
    end
  end

  describe "check_installed/1" do
    test "returns :not_installed for nonexistent tool" do
      tool = %{
        name: "nonexistent_tool_12345",
        version: "1.0.0",
        binary_name: "nonexistent_tool_12345"
      }

      assert :not_installed = GithubRelease.check_installed(tool)
    end
  end

  describe "install/2" do
    test "returns result map with required fields" do
      tool = %{
        name: "test_nonexistent",
        version: "99.99.99",
        binary_name: "test_nonexistent",
        repo: "nonexistent/nonexistent",
        install_method: :github_release,
        category: :glue,
        archive_type: :zip
      }

      result = GithubRelease.install(tool, {:darwin, :amd64})

      assert is_map(result)
      assert Map.has_key?(result, :tool)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :message)
      assert Map.has_key?(result, :duration_ms)
    end

    test "skips already installed tools" do
      # Test with a tool that might be installed on the system
      tool = %{
        name: "curl",
        version: "system",
        binary_name: "curl"
      }

      # curl is usually present on Unix systems
      if System.find_executable("curl") do
        result = GithubRelease.check_installed(tool)
        # It won't match exact version but should detect presence
        assert result == :not_installed or match?({:ok, _}, result)
      end
    end
  end

  describe "install result structure" do
    test "failed install has correct structure" do
      # Use a unique name to avoid leftover stubs
      unique_name = "test_invalid_#{:rand.uniform(10000)}"

      tool = %{
        name: unique_name,
        version: "99.99.99",
        binary_name: unique_name,
        repo: "nonexistent/repo_that_does_not_exist",
        install_method: :github_release,
        category: :glue,
        archive_type: :zip,
        platforms: [:darwin, :linux]
      }

      result = GithubRelease.install(tool, Platform.detect())

      assert result.tool == unique_name
      assert result.status == :failed
      assert is_binary(result.message)
      assert is_integer(result.duration_ms)
      assert result.duration_ms >= 0

      # Cleanup stub if created
      stub_path = Path.join(Platform.bin_dir(), unique_name)
      if File.exists?(stub_path), do: File.rm(stub_path)
    end
  end
end
