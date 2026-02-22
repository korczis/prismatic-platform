defmodule PrismaticReleaseManagement.VersionManagerTest do
  use ExUnit.Case, async: false
  doctest PrismaticReleaseManagement.VersionManager

  alias PrismaticReleaseManagement.VersionManager

  describe "parse_version/1" do
    test "parses standard semantic version" do
      assert {:ok, version} = VersionManager.parse_version("1.2.3")
      assert version.major == 1
      assert version.minor == 2
      assert version.patch == 3
      assert version.pre == nil
      assert version.build == nil
    end

    test "parses pre-release version" do
      assert {:ok, version} = VersionManager.parse_version("1.2.3-alpha.1")
      assert version.major == 1
      assert version.minor == 2
      assert version.patch == 3
      assert version.pre == "alpha.1"
      assert version.build == nil
    end

    test "parses version with build metadata" do
      assert {:ok, version} = VersionManager.parse_version("1.2.3+build.123")
      assert version.major == 1
      assert version.minor == 2
      assert version.patch == 3
      assert version.pre == nil
      assert version.build == "build.123"
    end

    test "parses version with pre-release and build" do
      assert {:ok, version} = VersionManager.parse_version("1.2.3-alpha.1+build.123")
      assert version.major == 1
      assert version.minor == 2
      assert version.patch == 3
      assert version.pre == "alpha.1"
      assert version.build == "build.123"
    end

    test "removes v prefix" do
      assert {:ok, version} = VersionManager.parse_version("v1.2.3")
      assert version.major == 1
      assert version.minor == 2
      assert version.patch == 3
    end

    test "returns error for invalid format" do
      assert {:error, {:invalid_version_format, "1.2"}} =
        VersionManager.parse_version("1.2")

      assert {:error, {:invalid_version_format, "invalid"}} =
        VersionManager.parse_version("invalid")
    end
  end

  describe "validate_version/1" do
    test "validates correct semantic versions" do
      assert :ok = VersionManager.validate_version("1.2.3")
      assert :ok = VersionManager.validate_version("0.0.0")
      assert :ok = VersionManager.validate_version("10.20.30")
      assert :ok = VersionManager.validate_version("1.2.3-alpha.1")
      assert :ok = VersionManager.validate_version("1.2.3+build.123")
    end

    test "rejects invalid versions" do
      assert {:error, _} = VersionManager.validate_version("1.2")
      assert {:error, _} = VersionManager.validate_version("1.2.3.4")
      assert {:error, _} = VersionManager.validate_version("invalid")
      assert {:error, _} = VersionManager.validate_version("")
    end
  end

  describe "format_version/2" do
    setup do
      version = %{
        major: 1,
        minor: 2,
        patch: 3,
        pre: "alpha.1",
        build: "build.123",
        string: "1.2.3-alpha.1+build.123"
      }

      {:ok, version: version}
    end

    test "formats basic version", %{version: version} do
      basic_version = %{version | pre: nil, build: nil}
      assert {:ok, "1.2.3"} = VersionManager.format_version(basic_version)
    end

    test "formats version with pre-release", %{version: version} do
      pre_version = %{version | build: nil}
      assert {:ok, "1.2.3-alpha.1"} = VersionManager.format_version(pre_version)
    end

    test "formats version with build metadata", %{version: version} do
      assert {:ok, "1.2.3-alpha.1+build.123"} =
        VersionManager.format_version(version)
    end

    test "formats version with prefix", %{version: version} do
      basic_version = %{version | pre: nil, build: nil}
      assert {:ok, "v1.2.3"} =
        VersionManager.format_version(basic_version, %{include_prefix: true})
    end

    test "excludes build metadata when requested", %{version: version} do
      assert {:ok, "1.2.3-alpha.1"} =
        VersionManager.format_version(version, %{include_build: false})
    end
  end
end