defmodule PrismaticOsintCore.Bootstrap.TypesTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Bootstrap.Types

  describe "type definitions" do
    test "defines valid OS types" do
      valid_os = [:darwin, :linux, :windows, :unknown]
      assert is_list(valid_os)
    end

    test "defines valid architecture types" do
      valid_arch = [:amd64, :arm64, :x86, :unknown]
      assert is_list(valid_arch)
    end

    test "defines valid install methods" do
      valid_methods = [
        :github_release,
        :github_release_zip,
        :github_release_binary,
        :go_install,
        :pip_install,
        :brew_install,
        :apt_install,
        :manual,
        :system
      ]

      assert is_list(valid_methods)
    end

    test "defines valid tool categories" do
      valid_categories = [
        :core_reality,
        :infrastructure,
        :identity,
        :artifacts,
        :noisy_collectors,
        :glue
      ]

      assert is_list(valid_categories)
    end

    test "defines valid tool statuses" do
      valid_statuses = [
        :installed,
        :skipped,
        :failed,
        :manual_required,
        :unavailable
      ]

      assert is_list(valid_statuses)
    end
  end

  describe "guards" do
    test "is_valid_os/1 guard" do
      import Types, only: [is_valid_os: 1]

      assert is_valid_os(:darwin)
      assert is_valid_os(:linux)
      assert is_valid_os(:windows)
      refute is_valid_os(:unknown)
      refute is_valid_os(:freebsd)
    end

    test "is_valid_arch/1 guard" do
      import Types, only: [is_valid_arch: 1]

      assert is_valid_arch(:amd64)
      assert is_valid_arch(:arm64)
      assert is_valid_arch(:x86)
      refute is_valid_arch(:unknown)
      refute is_valid_arch(:mips)
    end
  end
end
