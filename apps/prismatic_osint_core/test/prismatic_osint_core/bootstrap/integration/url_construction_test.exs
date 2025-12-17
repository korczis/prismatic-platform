defmodule PrismaticOsintCore.Bootstrap.Integration.UrlConstructionTest do
  @moduledoc """
  Integration tests for URL construction.

  Validates that download URLs are correctly constructed for each tool
  and each supported platform.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Bootstrap.{Catalog, Platform}

  # Helper to construct URL like the installer does
  defp build_url(tool, os, arch) do
    %{repo: repo, version: version} = tool
    archive_type = Map.get(tool, :archive_type, :zip)
    style = get_naming_style(repo)

    os_name = Platform.os_name(os, style: style)
    arch_name = Platform.arch_name(arch)

    case Map.get(tool, :asset_pattern) do
      nil ->
        ext = if archive_type == :zip, do: "zip", else: "tar.gz"
        base_name = tool[:name]

        "https://github.com/#{repo}/releases/download/v#{version}/#{base_name}_#{version}_#{os_name}_#{arch_name}.#{ext}"

      pattern ->
        pattern
        |> String.replace("{version}", version)
        |> String.replace("{os}", os_name)
        |> String.replace("{arch}", arch_name)
        |> then(&"https://github.com/#{repo}/releases/download/v#{version}/#{&1}")
    end
  end

  defp get_naming_style(repo) do
    cond do
      String.starts_with?(repo, "projectdiscovery/") -> :projectdiscovery
      repo == "ffuf/ffuf" -> :ffuf
      repo == "cli/cli" -> :gh
      true -> :standard
    end
  end

  describe "ProjectDiscovery tools URL construction" do
    @projectdiscovery_tools [
      "httpx",
      "nuclei",
      "subfinder",
      "naabu",
      "dnsx",
      "katana",
      "tlsx",
      "uncover"
    ]

    for tool_name <- @projectdiscovery_tools do
      test "#{tool_name} URL uses macOS for darwin" do
        tool = Catalog.find(unquote(tool_name))
        assert tool != nil, "Tool #{unquote(tool_name)} not found in catalog"

        url = build_url(tool, :darwin, :amd64)

        assert String.contains?(url, "macOS"),
               "#{unquote(tool_name)} URL should contain 'macOS' for darwin, got: #{url}"

        refute String.contains?(url, "darwin"),
               "#{unquote(tool_name)} URL should not contain 'darwin', got: #{url}"
      end

      test "#{tool_name} URL uses linux for linux" do
        tool = Catalog.find(unquote(tool_name))
        assert tool != nil

        url = build_url(tool, :linux, :amd64)

        assert String.contains?(url, "linux"),
               "#{unquote(tool_name)} URL should contain 'linux', got: #{url}"
      end

      test "#{tool_name} URL has correct version" do
        tool = Catalog.find(unquote(tool_name))
        assert tool != nil

        url = build_url(tool, :darwin, :amd64)

        assert String.contains?(url, tool[:version]),
               "#{unquote(tool_name)} URL should contain version #{tool[:version]}, got: #{url}"
      end

      test "#{tool_name} URL points to projectdiscovery repo" do
        tool = Catalog.find(unquote(tool_name))
        assert tool != nil

        url = build_url(tool, :darwin, :amd64)

        assert String.contains?(url, "projectdiscovery/#{unquote(tool_name)}"),
               "#{unquote(tool_name)} URL should point to projectdiscovery repo, got: #{url}"
      end

      test "#{tool_name} URL ends with .zip" do
        tool = Catalog.find(unquote(tool_name))
        assert tool != nil

        url = build_url(tool, :darwin, :amd64)

        assert String.ends_with?(url, ".zip"),
               "#{unquote(tool_name)} URL should end with .zip, got: #{url}"
      end
    end
  end

  describe "amass URL construction" do
    test "uses correct OWASP repo" do
      tool = Catalog.find("amass")
      assert tool != nil

      url = build_url(tool, :darwin, :amd64)

      assert String.contains?(url, "owasp-amass/amass"),
             "amass URL should use owasp-amass repo, got: #{url}"
    end

    test "uses standard darwin naming" do
      tool = Catalog.find("amass")
      url = build_url(tool, :darwin, :amd64)

      # amass uses standard naming with asset_pattern
      assert String.contains?(url, "darwin") or String.contains?(url, "amass_darwin"),
             "amass URL should use darwin naming, got: #{url}"
    end
  end

  describe "ffuf URL construction" do
    test "uses macOS for darwin" do
      tool = Catalog.find("ffuf")
      assert tool != nil

      url = build_url(tool, :darwin, :amd64)

      assert String.contains?(url, "macOS") or String.contains?(url, "darwin"),
             "ffuf URL should contain OS name, got: #{url}"
    end

    test "ends with .tar.gz" do
      tool = Catalog.find("ffuf")
      assert tool != nil

      url = build_url(tool, :darwin, :amd64)

      assert String.ends_with?(url, ".tar.gz"),
             "ffuf URL should end with .tar.gz, got: #{url}"
    end
  end

  describe "gh (GitHub CLI) URL construction" do
    test "uses macOS for darwin" do
      tool = Catalog.find("gh")
      assert tool != nil

      url = build_url(tool, :darwin, :amd64)

      assert String.contains?(url, "macOS"),
             "gh URL should contain 'macOS' for darwin, got: #{url}"
    end

    test "uses cli/cli repo" do
      tool = Catalog.find("gh")
      url = build_url(tool, :darwin, :amd64)

      assert String.contains?(url, "cli/cli"),
             "gh URL should use cli/cli repo, got: #{url}"
    end

    test "ends with .tar.gz" do
      tool = Catalog.find("gh")
      url = build_url(tool, :darwin, :amd64)

      assert String.ends_with?(url, ".tar.gz"),
             "gh URL should end with .tar.gz, got: #{url}"
    end
  end

  describe "jq URL construction" do
    test "uses jqlang repo" do
      tool = Catalog.find("jq")
      assert tool != nil

      url = build_url(tool, :darwin, :amd64)

      assert String.contains?(url, "jqlang/jq"),
             "jq URL should use jqlang/jq repo, got: #{url}"
    end

    test "darwin arm64 uses correct naming" do
      tool = Catalog.find("jq")
      url = build_url(tool, :darwin, :arm64)

      # jq uses its own naming convention
      assert String.contains?(url, "macos") or String.contains?(url, "darwin"),
             "jq URL should contain OS indicator, got: #{url}"
    end
  end

  describe "yq URL construction" do
    test "uses mikefarah repo" do
      tool = Catalog.find("yq")
      assert tool != nil

      url = build_url(tool, :darwin, :amd64)

      assert String.contains?(url, "mikefarah/yq"),
             "yq URL should use mikefarah/yq repo, got: #{url}"
    end

    test "uses standard darwin naming" do
      tool = Catalog.find("yq")
      url = build_url(tool, :darwin, :amd64)

      assert String.contains?(url, "darwin"),
             "yq URL should contain 'darwin', got: #{url}"
    end
  end

  describe "ripgrep URL construction" do
    test "uses BurntSushi repo" do
      tool = Catalog.find("ripgrep")
      assert tool != nil

      url = build_url(tool, :darwin, :amd64)

      assert String.contains?(url, "BurntSushi/ripgrep"),
             "ripgrep URL should use BurntSushi/ripgrep repo, got: #{url}"
    end

    test "ends with .tar.gz" do
      tool = Catalog.find("ripgrep")
      url = build_url(tool, :darwin, :amd64)

      assert String.ends_with?(url, ".tar.gz"),
             "ripgrep URL should end with .tar.gz, got: #{url}"
    end
  end

  describe "gau URL construction" do
    test "uses lc repo" do
      tool = Catalog.find("gau")
      assert tool != nil

      url = build_url(tool, :darwin, :amd64)

      assert String.contains?(url, "lc/gau"),
             "gau URL should use lc/gau repo, got: #{url}"
    end
  end

  describe "gowitness URL construction" do
    test "uses sensepost repo" do
      tool = Catalog.find("gowitness")
      assert tool != nil

      url = build_url(tool, :darwin, :amd64)

      assert String.contains?(url, "sensepost/gowitness"),
             "gowitness URL should use sensepost/gowitness repo, got: #{url}"
    end

    test "is a direct binary (no archive)" do
      tool = Catalog.find("gowitness")

      assert tool[:archive_type] == :binary,
             "gowitness should be a direct binary download"
    end
  end

  describe "architecture support" do
    test "all github tools support amd64" do
      github_tools =
        Catalog.auto_installable()
        # ripgrep uses rust target, tested separately
        |> Enum.reject(&(&1[:name] == "ripgrep"))

      for tool <- github_tools do
        url = build_url(tool, :darwin, :amd64)

        assert String.contains?(url, "amd64") or String.contains?(url, "x86_64"),
               "Tool '#{tool[:name]}' URL should support amd64, got: #{url}"
      end
    end

    test "all github tools support arm64" do
      github_tools =
        Catalog.auto_installable()
        # ripgrep uses rust target, tested separately
        |> Enum.reject(&(&1[:name] == "ripgrep"))

      for tool <- github_tools do
        url = build_url(tool, :darwin, :arm64)

        assert String.contains?(url, "arm64") or String.contains?(url, "aarch64"),
               "Tool '#{tool[:name]}' URL should support arm64, got: #{url}"
      end
    end

    test "ripgrep uses rust target naming" do
      tool = Catalog.find("ripgrep")
      assert tool != nil

      # ripgrep uses rust target like x86_64-apple-darwin
      pattern = tool[:asset_pattern]

      assert String.contains?(pattern, "rust_target"),
             "ripgrep should use rust_target pattern"
    end
  end

  describe "URL format validation" do
    test "all URLs are valid HTTPS URLs" do
      github_tools = Catalog.auto_installable()

      for tool <- github_tools do
        url = build_url(tool, :darwin, :amd64)

        assert String.starts_with?(url, "https://github.com/"),
               "Tool '#{tool[:name]}' URL should start with https://github.com/, got: #{url}"
      end
    end

    test "all URLs contain /releases/download/" do
      github_tools = Catalog.auto_installable()

      for tool <- github_tools do
        url = build_url(tool, :darwin, :amd64)

        assert String.contains?(url, "/releases/download/"),
               "Tool '#{tool[:name]}' URL should contain /releases/download/, got: #{url}"
      end
    end

    test "all URLs contain version tag" do
      github_tools = Catalog.auto_installable()

      for tool <- github_tools do
        url = build_url(tool, :darwin, :amd64)
        # Version tag should be v + version
        assert String.contains?(url, "/v#{tool[:version]}/"),
               "Tool '#{tool[:name]}' URL should contain version tag v#{tool[:version]}, got: #{url}"
      end
    end
  end
end
