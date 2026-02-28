defmodule PrismaticWeb.Components.GitHubVersionNavigationTest do
  @moduledoc """
  Regression tests for GitHub link and version badge in main navigation.

  Ensures that the GitHub repository link and v8.0.0 version badge
  remain present in the platform topbar navigation, preventing regressions
  where these critical UI elements get accidentally removed.

  This test reads the navigation.ex file directly to validate the presence
  of critical UI elements without complex LiveView rendering.
  """

  use ExUnit.Case, async: true

  @navigation_file_path Path.expand("../../../lib/prismatic_web/components/navigation.ex", __DIR__)

  setup_all do
    content = File.read!(@navigation_file_path)
    %{navigation_content: content}
  end

  describe "main navbar GitHub + Version integration" do
    test "GitHub repository URL is correctly configured", %{navigation_content: content} do
      assert content =~ "https://github.com/korczis/prismatic-platform"
      assert content =~ "target=\"_blank\""
      assert content =~ "title=\"View on GitHub\""
    end

    test "GitHub link has promo-matching bordered button style", %{navigation_content: content} do
      assert content =~ "bg-gray-800/50 hover:bg-gray-800"
      assert content =~ "border border-gray-700"
      assert content =~ "rounded-lg"
      assert content =~ "transition-colors"
    end

    test "GitHub SVG icon uses 24x24 viewBox", %{navigation_content: content} do
      # The unified navbar uses GitHub's 24x24 SVG path
      assert content =~ "viewBox=\"0 0 24 24\""
      assert content =~ "fill=\"currentColor\""
    end

    test "GitHub text label with responsive visibility", %{navigation_content: content} do
      assert content =~ "hidden sm:inline-flex"
      assert content =~ "GitHub"
    end

    test "version badge v8.0.0 exists with proper styling", %{navigation_content: content} do
      assert content =~ "v8.0.0"
      assert content =~ "text-emerald-400"
      assert content =~ "bg-emerald-900/20"
      assert content =~ "border-emerald-500/20"
      assert content =~ "rounded-full"
      assert content =~ "hidden md:inline-flex"
    end

    test "accessibility attributes are present", %{navigation_content: content} do
      assert content =~ "aria-hidden=\"true\""
      assert content =~ "title=\"View on GitHub\""
    end

    test "responsive behavior classes are correctly configured", %{navigation_content: content} do
      # GitHub link: hidden on mobile, visible on small+ screens
      assert content =~ "hidden sm:inline-flex"
      # Version badge: hidden on mobile/tablet, visible on medium+ screens
      assert content =~ "hidden md:inline-flex"
    end
  end

  describe "regression protection" do
    test "all critical UI elements are present in source", %{navigation_content: content} do
      critical_elements = [
        "https://github.com/korczis/prismatic-platform",
        "v8.0.0",
        "View on GitHub",
        "GitHub",
        "target=\"_blank\""
      ]

      for element <- critical_elements do
        assert content =~ element, "Missing critical element in navigation.ex: #{element}"
      end
    end

    test "unified navbar structural markers present", %{navigation_content: content} do
      # Brand section
      assert content =~ "w-8 h-8 bg-white rounded-lg"
      # Fixed positioning
      assert content =~ "fixed top-0 z-50 w-full"
      # 4 dropdown groups
      assert content =~ "Platform"
      assert content =~ "Developers"
      assert content =~ "Learn"
      assert content =~ "System"
      # Alpine.js dropdowns
      assert content =~ "x-data=\"{ open: false }\""
      assert content =~ "x-cloak"
      # MCP status
      assert content =~ "MCP Dashboard"
    end

    test "dropdown group active state helpers exist", %{navigation_content: content} do
      assert content =~ "defp platform_group_classes(assigns)"
      assert content =~ "defp developers_group_classes(assigns)"
      assert content =~ "defp learn_group_classes(assigns)"
      assert content =~ "defp company_group_classes(assigns)"
      assert content =~ "defp platform_group_active?(assigns)"
      assert content =~ "defp developers_group_active?(assigns)"
      assert content =~ "defp learn_group_active?(assigns)"
      assert content =~ "defp company_group_active?(assigns)"
    end

    test "color-coded dropdown button base classes", %{navigation_content: content} do
      # Each group uses its own color theme
      assert content =~ "text-indigo-300"
      assert content =~ "bg-indigo-500"
      assert content =~ "text-blue-300"
      assert content =~ "bg-blue-500"
      assert content =~ "text-emerald-300"
      assert content =~ "bg-emerald-500"
      assert content =~ "text-violet-300"
      assert content =~ "bg-violet-500"
    end

    test "MCP status indicator is positioned before GitHub link", %{navigation_content: content} do
      mcp_pos = :binary.match(content, "MCP Status")
      github_pos = :binary.match(content, "View on GitHub")
      user_pos = :binary.match(content, "User / Sign In")

      refute mcp_pos == :nomatch, "MCP Status should exist"
      refute github_pos == :nomatch, "GitHub link should exist"
      refute user_pos == :nomatch, "User / Sign In section should exist"

      {mcp_index, _} = mcp_pos
      {github_index, _} = github_pos
      {user_index, _} = user_pos

      assert github_index > mcp_index, "GitHub link should appear after MCP status"
      assert github_index < user_index, "GitHub link should appear before User controls"
    end
  end
end
