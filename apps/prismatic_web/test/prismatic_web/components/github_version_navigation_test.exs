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

    test "GitHub link has proper styling classes", %{navigation_content: content} do
      assert content =~ "inline-flex items-center gap-1.5"
      assert content =~ "text-gray-400 hover:text-white"
      assert content =~ "rounded-lg hover:bg-white/5"
      assert content =~ "transition-colors"
    end

    test "GitHub SVG icon is properly configured", %{navigation_content: content} do
      assert content =~ "viewBox=\"0 0 20 20\""
      assert content =~ "fill=\"currentColor\""
      assert content =~ "aria-hidden=\"true\""
      assert content =~ "fill-rule=\"evenodd\""
      assert content =~ "clip-rule=\"evenodd\""
    end

    test "GitHub text label has responsive visibility", %{navigation_content: content} do
      assert content =~ "hidden sm:inline text-sm"
      assert content =~ ">GitHub<"
    end

    test "version badge v8.0.0 exists with proper styling", %{navigation_content: content} do
      assert content =~ "v8.0.0"
      assert content =~ "text-emerald-400"
      assert content =~ "bg-emerald-900/20"
      assert content =~ "border-emerald-500/20"
      assert content =~ "rounded-full"
      assert content =~ "hidden md:inline-flex"
    end

    test "GitHub + version container has proper layout", %{navigation_content: content} do
      assert content =~ "flex items-center gap-x-2"
    end

    test "GitHub and version elements are in same container block", %{navigation_content: content} do
      # Find the GitHub + Version comment section
      github_comment_pos = :binary.match(content, "<%!-- GitHub + Version --%>")
      refute github_comment_pos == :nomatch, "GitHub + Version comment section must exist"

      # Extract the section after the comment (next 2000 characters to include both elements)
      {start_pos, _} = github_comment_pos
      section = String.slice(content, start_pos, 2000)

      # Both GitHub URL and version should appear in this section
      assert section =~ "https://github.com/korczis/prismatic-platform"
      assert section =~ "v8.0.0"
    end

    test "positioning between MCP Status and User controls", %{navigation_content: content} do
      mcp_comment = "<%!-- MCP Status --%>"
      github_comment = "<%!-- GitHub + Version --%>"
      user_comment = "<%!-- User / Sign In --%>"

      mcp_pos = :binary.match(content, mcp_comment)
      github_pos = :binary.match(content, github_comment)
      user_pos = :binary.match(content, user_comment)

      refute mcp_pos == :nomatch, "MCP Status comment should exist"
      refute github_pos == :nomatch, "GitHub + Version comment should exist"
      refute user_pos == :nomatch, "User / Sign In comment should exist"

      {mcp_index, _} = mcp_pos
      {github_index, _} = github_pos
      {user_index, _} = user_pos

      assert github_index > mcp_index, "GitHub section should appear after MCP status"
      assert github_index < user_index, "GitHub section should appear before User controls"
    end

    test "accessibility attributes are present", %{navigation_content: content} do
      assert content =~ "aria-hidden=\"true\""
      assert content =~ "title=\"View on GitHub\""
    end

    test "responsive behavior classes are correctly configured", %{navigation_content: content} do
      # GitHub text: hidden on mobile, visible on small+ screens
      assert content =~ "hidden sm:inline"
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
        "target=\"_blank\"",
        "<%!-- GitHub + Version --%>"
      ]

      for element <- critical_elements do
        assert content =~ element, "Missing critical element in navigation.ex: #{element}"
      end
    end

    test "GitHub + Version section is properly structured", %{navigation_content: content} do
      # Extract the GitHub + Version section
      section_start = :binary.match(content, "<%!-- GitHub + Version --%>")
      section_end = :binary.match(content, "<%!-- User / Sign In --%>")

      refute section_start == :nomatch
      refute section_end == :nomatch

      {start_pos, _} = section_start
      {end_pos, _} = section_end

      github_section = String.slice(content, start_pos, end_pos - start_pos)

      # Validate structure within the section
      assert github_section =~ "<div class=\"flex items-center gap-x-2\">"
      assert github_section =~ "<a"
      assert github_section =~ "<span"
      assert github_section =~ "</div>"
    end
  end
end
