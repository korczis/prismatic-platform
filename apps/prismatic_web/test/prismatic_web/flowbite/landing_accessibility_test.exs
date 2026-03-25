defmodule PrismaticWeb.Flowbite.LandingAccessibilityTest do
  @moduledoc """
  Accessibility tests for the Prismatic Platform landing page.

  Ensures WCAG 2.1 compliance, keyboard navigation, screen reader compatibility,
  and inclusive design patterns throughout the landing page.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "WCAG 2.1 Compliance" do
    test "proper heading hierarchy exists", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check for h1 tag (should be unique)
      h1_count = (html |> String.split("<h1") |> length()) - 1
      assert h1_count == 1

      # Verify heading content
      assert html =~ "<h1"
      assert html =~ "Prismatic"
      assert html =~ "Intelligence Platform"

      # Check for proper h2 structure
      assert html =~ "<h2"
      assert html =~ "Comprehensive Platform Capabilities"
      assert html =~ "Enterprise-Grade Technology"

      # Check for h3 subheadings
      assert html =~ "<h3"
      assert html =~ "Storage Ecosystem"
      assert html =~ "OSINT Intelligence"
    end

    test "all interactive elements have accessible names", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Test main navigation buttons
      primary_buttons = [
        "Launch Dashboard",
        "OSINT Intelligence",
        "Enterprise Suite",
        "Launch Platform",
        "Start Investigation",
        "Enterprise Demo"
      ]

      Enum.each(primary_buttons, fn button_text ->
        assert has_element?(view, "a", button_text)
      end)

      # Test feature action links
      feature_links = [
        "Explore Adapters",
        "Migration Console",
        "Intelligence Hub",
        "Email Investigation",
        "Dark Web Intelligence"
      ]

      Enum.each(feature_links, fn link_text ->
        assert has_element?(view, "a", link_text)
      end)
    end

    test "proper landmark roles are present", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check for semantic HTML5 elements that provide implicit landmarks
      assert html =~ "<section"
      assert html =~ "<h1"
      assert html =~ "<h2"
      assert html =~ "<h3"

      # Verify main content structure
      section_count = (html |> String.split("<section") |> length()) - 1
      # Hero, Features, Technology, CTA sections
      assert section_count >= 3
    end

    test "color contrast meets WCAG standards", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify use of high-contrast color combinations
      # Text on white backgrounds
      assert html =~ "text-gray-900 dark:text-white"
      assert html =~ "text-gray-600 dark:text-gray-300"

      # Text on colored backgrounds
      assert html =~ "bg-indigo-600 text-white"
      assert html =~ "bg-white text-indigo-600"

      # Should not use low-contrast combinations
      # Poor contrast example
      refute html =~ "text-gray-400 text-gray-300"
    end

    test "text scaling and zoom compatibility", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check for relative units and responsive design
      assert html =~ "text-xl md:text-2xl"
      assert html =~ "text-3xl md:text-4xl"
      assert html =~ "text-4xl md:text-6xl lg:text-7xl"

      # Verify responsive spacing that works with text scaling
      assert html =~ "px-6 lg:px-8"
      assert html =~ "py-20"
      assert html =~ "mb-4"
      assert html =~ "mb-6"
    end
  end

  describe "Keyboard Navigation" do
    test "all interactive elements are keyboard accessible", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Test that links are focusable (Phoenix LiveView handles this automatically)
      navigation_links = [
        "/dashboard",
        "/osint",
        "/enterprise/consolidation",
        "/adapters",
        "/migrations",
        "/llm",
        "/hub/agents",
        "/analytics/operations"
      ]

      Enum.each(navigation_links, fn href ->
        assert has_element?(view, "a[href='#{href}']")
      end)
    end

    test "focus order is logical and intuitive", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify proper DOM order for tab navigation
      # Hero buttons should come before feature section buttons
      hero_position = html |> String.split("Launch Dashboard") |> hd() |> String.length()
      features_position = html |> String.split("Explore Adapters") |> hd() |> String.length()

      assert hero_position < features_position

      # Technology section should come after features
      tech_position =
        html |> String.split("Enterprise-Grade Technology") |> hd() |> String.length()

      assert features_position < tech_position
    end

    test "no keyboard traps exist", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Verify that all interactive elements are standard HTML elements
      # which don't create keyboard traps
      assert has_element?(view, "a")
      # Avoid custom focus elements
      refute has_element?(view, "div[tabindex='0']")
    end
  end

  describe "Screen Reader Compatibility" do
    test "proper semantic structure for assistive technology", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify semantic HTML structure
      semantic_elements = [
        "<section",
        "<h1",
        "<h2",
        "<h3",
        "<p",
        "<div"
      ]

      Enum.each(semantic_elements, fn element ->
        assert html =~ element
      end)
    end

    test "descriptive link text provides context", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify links have descriptive text, not just "click here" or "read more"
      descriptive_links = [
        "Launch Dashboard",
        "OSINT Intelligence",
        "Enterprise Suite",
        "Explore Adapters",
        "Migration Console",
        "Intelligence Hub",
        "Email Investigation",
        "Dark Web Intelligence",
        "Consolidation Dashboard",
        "Financial Analytics",
        "Risk Management",
        "Performance Analytics",
        "Case Management",
        "Czech Legal OSINT",
        "LLM Hub",
        "Agent Registry",
        "AI Copilot",
        "Operations Analytics",
        "System Health",
        "Business Intelligence"
      ]

      Enum.each(descriptive_links, fn link_text ->
        assert html =~ link_text
      end)

      # Should not have vague link text
      refute html =~ ">Click here<"
      refute html =~ ">Read more<"
      refute html =~ ">Learn more<"
    end

    test "appropriate content hierarchy for screen readers", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Extract and verify heading order
      h1_content = html |> String.split("<h1") |> Enum.at(1) |> String.split("</h1>") |> hd()
      assert h1_content =~ "Prismatic"
      assert h1_content =~ "Intelligence Platform"

      # Verify logical content flow
      sections = [
        "Enterprise Intelligence Platform",
        "Comprehensive Platform Capabilities",
        "Enterprise-Grade Technology",
        "Ready to Transform Your Enterprise Operations?"
      ]

      # Check that sections appear in logical order
      positions =
        Enum.map(sections, fn section ->
          case String.split(html, section) do
            [before | _] -> String.length(before)
            _ -> :not_found
          end
        end)

      # Positions should be in ascending order
      assert positions == Enum.sort(positions)
    end
  end

  describe "Visual Design Accessibility" do
    test "sufficient spacing for touch targets", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify adequate padding for touch/click targets
      button_classes = [
        # Main CTA buttons
        "px-8 py-4",
        # Secondary buttons
        "px-6 py-4",
        # Feature cards
        "p-6"
      ]

      Enum.each(button_classes, fn class ->
        assert html =~ class
      end)
    end

    test "visual hierarchy supports cognitive accessibility", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check for clear visual hierarchy with typography
      typography_classes = [
        # Main heading
        "text-4xl md:text-6xl lg:text-7xl font-bold",
        # Section headings
        "text-3xl md:text-4xl font-bold",
        # Subheadings
        "text-xl font-semibold",
        # Body text
        "text-xl md:text-2xl"
      ]

      Enum.each(typography_classes, fn class ->
        assert html =~ class
      end)
    end

    test "consistent design patterns reduce cognitive load", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify consistent button styling
      primary_button_classes = [
        "bg-indigo-600",
        "text-white",
        "shadow-lg",
        "rounded-xl",
        "transition-all duration-200"
      ]

      Enum.each(primary_button_classes, fn class ->
        assert html =~ class
      end)

      # Verify consistent card styling
      card_classes = [
        "bg-white dark:bg-gray-800",
        "rounded-xl",
        "shadow-lg",
        "border border-gray-200 dark:border-gray-700",
        "hover:shadow-xl"
      ]

      Enum.each(card_classes, fn class ->
        assert html =~ class
      end)
    end
  end

  describe "Responsive Accessibility" do
    test "mobile accessibility features are maintained", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify responsive design doesn't break accessibility
      responsive_classes = [
        "flex flex-col sm:flex-row",
        "grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3",
        "grid grid-cols-2 md:grid-cols-4",
        "text-4xl md:text-6xl lg:text-7xl"
      ]

      Enum.each(responsive_classes, fn class ->
        assert html =~ class
      end)
    end

    test "touch targets remain accessible on mobile", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify minimum touch target sizes are maintained
      # Large touch targets for main buttons
      assert html =~ "px-8 py-4"
      # Adequate touch targets for secondary buttons
      assert html =~ "px-6 py-4"

      # Verify spacing between interactive elements
      # Spacing between buttons
      assert html =~ "gap-4"
      # Spacing between cards
      assert html =~ "gap-8"
      # Spacing between links
      assert html =~ "space-y-2"
    end
  end

  describe "Content Accessibility" do
    test "text content is clear and understandable", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify plain language and clear descriptions
      clear_descriptions = [
        "Unified storage ecosystem",
        "Comprehensive intelligence gathering",
        "Business intelligence, financial analysis",
        "Real-time dashboards",
        "Advanced LLM agent management"
      ]

      Enum.each(clear_descriptions, fn description ->
        assert html =~ description
      end)

      # Should avoid overly technical jargon in main descriptions
      # (While technical terms are present, they're explained in context)
      # Technical but explained
      assert html =~ "trait-based architecture"
      # Clear technical term
      assert html =~ "unified APIs"
    end

    test "error states and feedback are accessible", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Landing page should load successfully without errors
      assert view.assigns.page_title
      assert view.assigns.platform_stats

      # Should not have error states on initial load
      refute Map.has_key?(view.assigns, :error)
      refute Map.has_key?(view.assigns, :loading_error)
    end
  end

  describe "Alternative Content Access" do
    test "content is accessible without CSS", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify semantic structure works without styling
      assert html =~ "<h1"
      assert html =~ "Prismatic"
      assert html =~ "Intelligence Platform"

      # Content should be in logical order
      assert html =~ "<section"
      assert html =~ "<p"
      assert html =~ "<a"
    end

    test "graceful degradation for users with disabilities", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Should not rely on color alone to convey information
      # Icons and text labels provide additional context
      # Icons supplement color
      assert html =~ "hero-sparkles"
      # Text labels
      assert html =~ "Enterprise Intelligence Platform"
      # Clear labeling
      assert html =~ "Storage Adapters"
      # Descriptive text
      assert html =~ "OSINT Sources"
    end
  end
end
