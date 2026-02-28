defmodule PrismaticOsintCore.Bootstrap.PlatformTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Bootstrap.Platform

  describe "detect/0" do
    test "returns a valid platform tuple" do
      {os, arch} = Platform.detect()

      assert os in [:darwin, :linux, :windows, :unknown]
      assert arch in [:amd64, :arm64, :x86, :unknown]
    end
  end

  describe "detect_os/0" do
    test "returns a valid OS atom" do
      os = Platform.detect_os()
      assert os in [:darwin, :linux, :windows, :unknown]
    end

    test "detects current OS correctly" do
      os = Platform.detect_os()

      # On macOS (most common dev environment)
      case :os.type() do
        {:unix, :darwin} -> assert os == :darwin
        {:unix, :linux} -> assert os == :linux
        {:win32, _} -> assert os == :windows
        _ -> assert os == :unknown
      end
    end
  end

  describe "detect_arch/0" do
    test "returns a valid architecture atom" do
      arch = Platform.detect_arch()
      assert arch in [:amd64, :arm64, :x86, :unknown]
    end
  end

  describe "os_name/2" do
    test "returns standard names by default" do
      assert Platform.os_name(:darwin) == "darwin"
      assert Platform.os_name(:linux) == "linux"
      assert Platform.os_name(:windows) == "windows"
      assert Platform.os_name(:unknown) == "unknown"
    end

    test "returns projectdiscovery naming for darwin" do
      assert Platform.os_name(:darwin, style: :projectdiscovery) == "macOS"
      assert Platform.os_name(:linux, style: :projectdiscovery) == "linux"
    end

    test "returns ffuf naming for darwin" do
      assert Platform.os_name(:darwin, style: :ffuf) == "macOS"
    end

    test "returns gh naming for darwin" do
      assert Platform.os_name(:darwin, style: :gh) == "macOS"
    end
  end

  describe "arch_name/1" do
    test "returns correct architecture names" do
      assert Platform.arch_name(:amd64) == "amd64"
      assert Platform.arch_name(:arm64) == "arm64"
      assert Platform.arch_name(:x86) == "386"
      assert Platform.arch_name(:unknown) == "unknown"
    end
  end

  describe "supports_tool?/2" do
    test "returns true when no platform restriction" do
      tool = %{name: "test", platforms: nil}
      assert Platform.supports_tool?({:darwin, :amd64}, tool)
    end

    test "returns true when platform is in list" do
      tool = %{name: "test", platforms: [:darwin, :linux]}
      assert Platform.supports_tool?({:darwin, :amd64}, tool)
      assert Platform.supports_tool?({:linux, :amd64}, tool)
    end

    test "returns false when platform not in list" do
      tool = %{name: "test", platforms: [:linux]}
      refute Platform.supports_tool?({:darwin, :amd64}, tool)
    end
  end

  describe "rust_target/1" do
    test "returns correct rust targets" do
      assert Platform.rust_target({:darwin, :amd64}) == "x86_64-apple-darwin"
      assert Platform.rust_target({:darwin, :arm64}) == "aarch64-apple-darwin"
      assert Platform.rust_target({:linux, :amd64}) == "x86_64-unknown-linux-musl"
      assert Platform.rust_target({:linux, :arm64}) == "aarch64-unknown-linux-musl"
    end

    test "returns nil for unsupported platforms" do
      assert Platform.rust_target({:windows, :amd64}) == nil
      assert Platform.rust_target({:unknown, :unknown}) == nil
    end
  end

  describe "directory functions" do
    test "project_root/0 returns a valid path" do
      root = Platform.project_root()
      assert is_binary(root)
      assert String.contains?(root, "prismatic")
    end

    test "bin_dir/0 returns path ending with bin/external" do
      bin_dir = Platform.bin_dir()
      assert String.ends_with?(bin_dir, "bin/external")
    end

    test "cache_dir/0 returns path ending with .cache" do
      cache_dir = Platform.cache_dir()
      assert String.ends_with?(cache_dir, ".cache")
    end
  end
end
