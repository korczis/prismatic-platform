defmodule PrismaticOsintCore.Bootstrap.Integration.InstallerBehaviourTest do
  @moduledoc """
  Tests for installer behaviour implementations.

  Validates that all installers correctly implement the InstallerBehaviour
  and handle edge cases appropriately.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Bootstrap.Catalog
  alias PrismaticOsintCore.Bootstrap.Installers.{GithubRelease, Pip}

  describe "GithubRelease installer" do
    test "implements InstallerBehaviour" do
      behaviours = GithubRelease.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Bootstrap.InstallerBehaviour in behaviours
    end

    test "install_method returns :github_release" do
      assert GithubRelease.install_method() == :github_release
    end

    test "validate returns :ok for valid tool" do
      tool = %{
        name: "test",
        version: "1.0.0",
        binary_name: "test",
        repo: "owner/test",
        install_method: :github_release,
        category: :glue,
        platforms: [:darwin, :linux]
      }

      assert :ok = GithubRelease.validate(tool, {:darwin, :amd64})
    end

    test "validate returns error for missing repo" do
      tool = %{
        name: "test",
        version: "1.0.0",
        binary_name: "test",
        install_method: :github_release,
        category: :glue
      }

      assert {:error, _} = GithubRelease.validate(tool, {:darwin, :amd64})
    end

    test "validate returns error for unsupported platform" do
      tool = %{
        name: "test",
        version: "1.0.0",
        binary_name: "test",
        repo: "owner/test",
        install_method: :github_release,
        category: :glue,
        # Only linux
        platforms: [:linux]
      }

      assert {:error, _} = GithubRelease.validate(tool, {:darwin, :amd64})
    end

    test "check_installed returns :not_installed for nonexistent tool" do
      tool = %{
        name: "definitely_not_installed_12345",
        version: "1.0.0",
        binary_name: "definitely_not_installed_12345"
      }

      assert :not_installed = GithubRelease.check_installed(tool)
    end

    test "install returns result map with required fields" do
      tool = %{
        name: "nonexistent_test",
        version: "1.0.0",
        binary_name: "nonexistent_test",
        repo: "nonexistent/nonexistent",
        install_method: :github_release,
        category: :glue,
        archive_type: :zip,
        platforms: [:darwin, :linux]
      }

      result = GithubRelease.install(tool, {:darwin, :amd64})

      assert Map.has_key?(result, :tool)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :version)
      assert Map.has_key?(result, :message)
      assert Map.has_key?(result, :duration_ms)
    end
  end

  describe "Pip installer" do
    test "implements InstallerBehaviour" do
      behaviours = Pip.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Bootstrap.InstallerBehaviour in behaviours
    end

    test "install_method returns :pip_install" do
      assert Pip.install_method() == :pip_install
    end

    test "validate returns :ok when pip is available" do
      tool = %{name: "test", version: "latest", binary_name: "test"}

      # Should return :ok if pip/pip3 is installed, error otherwise
      result = Pip.validate(tool, {:darwin, :amd64})
      assert result == :ok or match?({:error, _}, result)
    end

    test "check_installed returns appropriate result" do
      tool = %{
        name: "definitely_not_installed_pip_12345",
        version: "latest",
        binary_name: "definitely_not_installed_pip_12345"
      }

      assert :not_installed = Pip.check_installed(tool)
    end

    test "install returns manual_required for missing pip tools" do
      unique_name = "nonexistent_pip_tool_#{System.unique_integer([:positive])}"

      tool = %{
        name: unique_name,
        version: "latest",
        binary_name: unique_name,
        install_method: :pip_install,
        hint: "pip install #{unique_name}"
      }

      result = Pip.install(tool, {:darwin, :amd64})

      assert result.status == :manual_required
      assert is_binary(result.message)
    end

    test "install_hint returns pip install command" do
      tool = %{name: "sherlock", version: "latest", binary_name: "sherlock"}

      hint = Pip.install_hint(tool)

      assert String.contains?(hint, "pip install")
    end
  end

  describe "System installer" do
    test "implements InstallerBehaviour" do
      behaviours =
        PrismaticOsintCore.Bootstrap.Installers.System.__info__(:attributes)[:behaviour] || []

      assert PrismaticOsintCore.Bootstrap.InstallerBehaviour in behaviours
    end

    test "install_method returns :system" do
      assert PrismaticOsintCore.Bootstrap.Installers.System.install_method() == :system
    end

    test "validate always returns :ok" do
      tool = %{name: "test", version: "system", binary_name: "test"}

      assert :ok =
               PrismaticOsintCore.Bootstrap.Installers.System.validate(tool, {:darwin, :amd64})
    end

    test "check_installed finds system tools" do
      # curl is usually available on Unix systems
      tool = %{name: "curl", version: "system", binary_name: "curl"}

      case PrismaticOsintCore.Bootstrap.Installers.System.check_installed(tool) do
        {:ok, "system"} -> assert true
        # Might not be in PATH in some environments
        :not_installed -> assert true
      end
    end

    test "check_installed returns :not_installed for missing tools" do
      tool = %{
        name: "definitely_not_a_system_tool_12345",
        version: "system",
        binary_name: "definitely_not_a_system_tool_12345"
      }

      assert :not_installed = PrismaticOsintCore.Bootstrap.Installers.System.check_installed(tool)
    end

    test "install_hint returns appropriate hint" do
      tool = %{name: "nmap", version: "system", binary_name: "nmap"}

      hint = PrismaticOsintCore.Bootstrap.Installers.System.install_hint(tool)

      assert String.contains?(hint, "nmap")
      assert String.contains?(hint, "brew") or String.contains?(hint, "apt")
    end
  end

  describe "installer selection" do
    test "github release tools use GithubRelease installer" do
      for tool <- Catalog.auto_installable() do
        assert tool[:install_method] == :github_release,
               "Auto-installable tool #{tool[:name]} should use github_release method"
      end
    end

    test "pip tools use Pip installer" do
      pip_tools =
        Catalog.all()
        |> Enum.filter(&(&1[:install_method] == :pip_install))

      for tool <- pip_tools do
        result = Pip.check_installed(tool)
        assert result in [{:ok, "pip"}, :not_installed]
      end
    end

    test "system tools use System installer" do
      system_tools =
        Catalog.all()
        |> Enum.filter(&(&1[:install_method] == :system))

      for tool <- system_tools do
        result = PrismaticOsintCore.Bootstrap.Installers.System.check_installed(tool)
        assert result in [{:ok, "system"}, :not_installed]
      end
    end
  end

  describe "install result consistency" do
    test "all installers return consistent result format" do
      # Test with a tool that will fail (nonexistent)
      tool = %{
        name: "test_consistency",
        version: "1.0.0",
        binary_name: "test_consistency",
        repo: "nonexistent/test",
        install_method: :github_release,
        category: :glue,
        archive_type: :zip,
        platforms: [:darwin, :linux],
        hint: "Test hint"
      }

      github_result = GithubRelease.install(tool, {:darwin, :amd64})
      pip_result = Pip.install(Map.put(tool, :install_method, :pip_install), {:darwin, :amd64})

      system_result =
        PrismaticOsintCore.Bootstrap.Installers.System.install(
          Map.put(tool, :install_method, :system),
          {:darwin, :amd64}
        )

      required_keys = [:tool, :status, :version, :message, :duration_ms]

      for result <- [github_result, pip_result, system_result] do
        for key <- required_keys do
          assert Map.has_key?(result, key),
                 "Result #{inspect(result)} missing key #{key}"
        end
      end
    end

    test "status values are from defined set" do
      valid_statuses = [:installed, :skipped, :failed, :manual_required]

      tool = %{
        name: "test_status",
        version: "1.0.0",
        binary_name: "test_status",
        repo: "nonexistent/test",
        install_method: :github_release,
        category: :glue,
        archive_type: :zip,
        platforms: [:darwin, :linux]
      }

      result = GithubRelease.install(tool, {:darwin, :amd64})

      assert result.status in valid_statuses,
             "Status #{result.status} not in valid set"
    end

    test "duration_ms is non-negative integer" do
      tool = %{
        name: "test_duration",
        version: "1.0.0",
        binary_name: "test_duration",
        repo: "nonexistent/test",
        install_method: :github_release,
        category: :glue,
        archive_type: :zip,
        platforms: [:darwin, :linux]
      }

      result = GithubRelease.install(tool, {:darwin, :amd64})

      assert is_integer(result.duration_ms)
      assert result.duration_ms >= 0
    end
  end
end
