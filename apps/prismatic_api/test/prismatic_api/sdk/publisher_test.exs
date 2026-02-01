defmodule PrismaticApi.SDK.PublisherTest do
  @moduledoc """
  Comprehensive tests for SDK Publisher.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.SDK.Publisher

  describe "bump_version/2" do
    test "bumps major version" do
      assert "2.0.0" = Publisher.bump_version("1.5.3", :major)
    end

    test "bumps minor version" do
      assert "1.6.0" = Publisher.bump_version("1.5.3", :minor)
    end

    test "bumps patch version" do
      assert "1.5.4" = Publisher.bump_version("1.5.3", :patch)
    end

    test "handles version 0.0.0" do
      assert "1.0.0" = Publisher.bump_version("0.0.0", :major)
      assert "0.1.0" = Publisher.bump_version("0.0.0", :minor)
      assert "0.0.1" = Publisher.bump_version("0.0.0", :patch)
    end

    test "major bump resets minor and patch" do
      assert "3.0.0" = Publisher.bump_version("2.9.15", :major)
    end

    test "minor bump resets patch" do
      assert "2.10.0" = Publisher.bump_version("2.9.15", :minor)
    end
  end

  describe "validate_credentials/1" do
    test "npm credentials check without token" do
      # Temporarily unset env var if set
      original = System.get_env("NPM_TOKEN")
      System.delete_env("NPM_TOKEN")

      result = Publisher.validate_credentials(:npm)
      assert {:error, "NPM_TOKEN environment variable not set"} = result

      # Restore if was set
      if original, do: System.put_env("NPM_TOKEN", original)
    end

    test "pypi credentials check without token" do
      original = System.get_env("PYPI_TOKEN")
      System.delete_env("PYPI_TOKEN")

      result = Publisher.validate_credentials(:pypi)
      assert {:error, "PYPI_TOKEN environment variable not set"} = result

      if original, do: System.put_env("PYPI_TOKEN", original)
    end

    test "hex credentials check without key" do
      original = System.get_env("HEX_API_KEY")
      System.delete_env("HEX_API_KEY")

      result = Publisher.validate_credentials(:hex)
      assert {:error, "HEX_API_KEY environment variable not set"} = result

      if original, do: System.put_env("HEX_API_KEY", original)
    end

    test "npm credentials valid when token is set" do
      original = System.get_env("NPM_TOKEN")
      System.put_env("NPM_TOKEN", "test_token")

      result = Publisher.validate_credentials(:npm)
      assert :ok = result

      if original do
        System.put_env("NPM_TOKEN", original)
      else
        System.delete_env("NPM_TOKEN")
      end
    end

    test "pypi credentials valid when token is set" do
      original = System.get_env("PYPI_TOKEN")
      System.put_env("PYPI_TOKEN", "test_token")

      result = Publisher.validate_credentials(:pypi)
      assert :ok = result

      if original do
        System.put_env("PYPI_TOKEN", original)
      else
        System.delete_env("PYPI_TOKEN")
      end
    end

    test "hex credentials valid when key is set" do
      original = System.get_env("HEX_API_KEY")
      System.put_env("HEX_API_KEY", "test_key")

      result = Publisher.validate_credentials(:hex)
      assert :ok = result

      if original do
        System.put_env("HEX_API_KEY", original)
      else
        System.delete_env("HEX_API_KEY")
      end
    end
  end

  describe "current_version/1" do
    test "npm version returns ok tuple" do
      result = Publisher.current_version(:npm)
      assert {:ok, version} = result
      assert is_binary(version)
    end

    test "pypi version returns ok tuple" do
      result = Publisher.current_version(:pypi)
      assert {:ok, version} = result
      assert is_binary(version)
    end

    test "hex version returns ok tuple" do
      result = Publisher.current_version(:hex)
      assert {:ok, version} = result
      assert is_binary(version)
    end
  end

  describe "status/0" do
    test "returns status for all registries" do
      result = Publisher.status()

      assert is_map(result)
      assert Map.has_key?(result, :npm)
      assert Map.has_key?(result, :pypi)
      assert Map.has_key?(result, :hex)
    end

    test "each registry status has expected fields" do
      result = Publisher.status()

      for {_registry, status} <- result do
        assert Map.has_key?(status, :credentials)
        assert Map.has_key?(status, :current_version)
        assert is_boolean(status.credentials)
        assert is_binary(status.current_version)
      end
    end
  end

  describe "publish/2 with dry_run" do
    test "npm dry run succeeds" do
      result = Publisher.publish(:npm, %{dry_run: true, skip_tests: true, skip_build: true})
      assert {:ok, publish_result} = result
      assert publish_result.registry == :npm
      assert is_binary(publish_result.version)
      assert publish_result.result.status == :dry_run
    end

    test "pypi dry run succeeds" do
      result = Publisher.publish(:pypi, %{dry_run: true, skip_tests: true, skip_build: true})
      assert {:ok, publish_result} = result
      assert publish_result.registry == :pypi
      assert is_binary(publish_result.version)
      assert publish_result.result.status == :dry_run
    end

    test "hex dry run succeeds" do
      result = Publisher.publish(:hex, %{dry_run: true, skip_tests: true, skip_build: true})
      assert {:ok, publish_result} = result
      assert publish_result.registry == :hex
      assert is_binary(publish_result.version)
      assert publish_result.result.status == :dry_run
    end

    test "dry run includes changelog when enabled" do
      result =
        Publisher.publish(:npm, %{
          dry_run: true,
          skip_tests: true,
          skip_build: true,
          changelog: true
        })

      assert {:ok, publish_result} = result
      assert publish_result.changelog != nil
    end

    test "dry run excludes changelog when disabled" do
      result =
        Publisher.publish(:npm, %{
          dry_run: true,
          skip_tests: true,
          skip_build: true,
          changelog: false
        })

      assert {:ok, publish_result} = result
      assert publish_result.changelog == nil
    end
  end

  describe "publish_all/1 with dry_run" do
    test "publishes to all registries in dry run mode" do
      result = Publisher.publish_all(%{dry_run: true, skip_tests: true, skip_build: true})

      assert is_map(result)
      assert Map.has_key?(result, :npm)
      assert Map.has_key?(result, :pypi)
      assert Map.has_key?(result, :hex)

      for {_registry, publish_result} <- result do
        assert {:ok, data} = publish_result
        assert data.result.status == :dry_run
      end
    end
  end
end
