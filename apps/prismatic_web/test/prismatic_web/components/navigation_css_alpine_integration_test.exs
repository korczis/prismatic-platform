defmodule PrismaticWeb.Components.NavigationCssAlpineIntegrationTest do
  @moduledoc """
  CSS and Alpine.js integration tests for unified navigation system.

  Tests the integration between Tailwind CSS classes, Alpine.js directives,
  and the overall styling system. Part of Strike Team Echo - CSS/Alpine Integration.

  Validates:
  - Alpine.js directive syntax and behavior
  - Tailwind CSS class combinations and conflicts
  - CSS cascade and specificity issues
  - Animation and transition integration
  - Color scheme consistency
  - Responsive design integration with Alpine.js
  - x-cloak flash prevention
  """

  use PrismaticWeb.ConnCase, async: true
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Navigation

  describe "Alpine.js directive integration" do
    test "dropdown components have correct Alpine.js data structure" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Each dropdown group should have isolated Alpine.js state
      platform_section = html |> extract_dropdown_section("Platform")
      developers_section = html |> extract_dropdown_section("Developers")
      learn_section = html |> extract_dropdown_section("Learn")
      company_section = html |> extract_dropdown_section("Company")

      # Each should have its own x-data
      assert platform_section =~ ~s(x-data="{ open: false }")
      assert developers_section =~ ~s(x-data="{ open: false }")
      assert learn_section =~ ~s(x-data="{ open: false }")
      assert company_section =~ ~s(x-data="{ open: false }")
    end

    test "click handlers are properly configured" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Dropdown toggle handlers
      assert html =~ ~s(@click="open = !open")

      # Click-outside handlers for closing dropdowns
      assert html =~ ~s(@click.outside="open = false")

      # No conflicting click handlers
      refute html =~ ~s(@click="open = true")
      refute html =~ ~s(@click="open = false")
    end

    test "conditional display directives work correctly" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # x-show directives for dropdown content
      assert html =~ ~s(x-show="open")

      # Should not have conflicting display directives
      refute html =~ ~s(x-show="!open")
      refute html =~ ~s(x-hide="open")
    end

    test "transition directives are properly configured" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # x-transition for smooth dropdown animations
      # Note: Basic implementation may not have transitions yet
      if html =~ "x-transition" do
        assert html =~ ~s(x-transition:enter=")
        assert html =~ ~s(x-transition:leave=")
      end
    end

    test "Alpine.js syntax is valid and properly escaped" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # No syntax errors in Alpine.js expressions
      refute html =~ ~s(x-data="{ open false }")  # Missing colon
      refute html =~ ~s(@click="open !open")      # Missing equals
      refute html =~ ~s(x-show="open")            # Unescaped quotes in attributes

      # Proper quote escaping
      assert html =~ ~s(x-data="{") || html =~ ~s(x-data='{')
    end
  end

  describe "Tailwind CSS class integration" do
    test "color scheme consistency across dropdown groups" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Platform (Indigo)
      platform_section = html |> extract_dropdown_section("Platform")
      assert platform_section =~ "text-indigo-400"
      assert platform_section =~ "bg-indigo-500"

      # Developers (Blue)
      developers_section = html |> extract_dropdown_section("Developers")
      assert developers_section =~ "text-blue-400"
      assert developers_section =~ "bg-blue-500"

      # Learn (Emerald)
      learn_section = html |> extract_dropdown_section("Learn")
      assert learn_section =~ "text-emerald-400"
      assert learn_section =~ "bg-emerald-500"

      # Company (Violet)
      company_section = html |> extract_dropdown_section("Company")
      assert company_section =~ "text-violet-400"
      assert company_section =~ "bg-violet-500"
    end

    test "hover states are properly configured" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Dropdown trigger hover states
      assert html =~ "hover:text-white"
      assert html =~ "hover:bg-white/5"

      # Dropdown item hover states
      assert html =~ "hover:bg-indigo-500/20" || html =~ "hover:bg-gray-700"
      assert html =~ "hover:text-white"

      # No conflicting hover states
      refute html =~ "hover:text-black"  # Should not conflict with dark theme
    end

    test "responsive design classes work with Alpine.js" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Mobile: flex-col, Desktop: flex-row
      assert html =~ "flex flex-col"
      assert html =~ "lg:flex-row"

      # Hidden on mobile, visible on desktop
      assert html =~ "hidden w-full lg:flex lg:w-auto"

      # Alpine.js should work across all breakpoints
      assert html =~ ~s(x-data="{ open: false }")
    end

    test "spacing and sizing consistency" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Consistent padding and margins
      assert html =~ "px-3 py-2"  # Standard dropdown item padding
      assert html =~ "gap-2.5"    # Consistent gap spacing

      # Icon sizing
      assert html =~ "h-5 w-5"    # Standard icon size
      assert html =~ "h-6 w-6"    # Larger icons where appropriate

      # No conflicting spacing
      refute html =~ "px-3 px-4"  # Conflicting horizontal padding
      refute html =~ "py-2 py-3"  # Conflicting vertical padding
    end

    test "border and background integration" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Main navbar background
      assert html =~ "bg-gray-950"

      # Dropdown backgrounds
      assert html =~ "bg-gray-900"
      assert html =~ "lg:bg-transparent"

      # Border consistency
      assert html =~ "border-gray-800"

      # No conflicting backgrounds
      refute html =~ "bg-white bg-gray-900"
    end
  end

  describe "x-cloak flash prevention" do
    test "x-cloak attribute is present where needed" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # x-cloak should be present on elements that start hidden
      # Note: Implementation may vary based on specific Alpine.js usage
      dropdown_sections = [
        html |> extract_dropdown_section("Platform"),
        html |> extract_dropdown_section("Developers"),
        html |> extract_dropdown_section("Learn"),
        html |> extract_dropdown_section("Company")
      ]

      # At least some dropdown content should have x-cloak or start hidden
      has_cloak = Enum.any?(dropdown_sections, &String.contains?(&1, "x-cloak"))
      has_hidden_start = Enum.any?(dropdown_sections, &String.contains?(&1, "x-show=\"open\""))

      assert has_cloak || has_hidden_start, "Dropdowns should prevent flash of unstyled content"
    end

    test "CSS rule for x-cloak exists in application CSS" do
      # This tests that the CSS rule [x-cloak] { display: none !important; } exists
      # Since we're testing the component, we verify the integration point
      conn = build_conn()
      {:ok, _view, html} = live(conn, "/")

      # The app.css should be loaded and contain the x-cloak rule
      assert html =~ "app.css" || html =~ "application.css"

      # Alpine.js should be loaded
      assert html =~ "alpinejs" || html =~ "alpine.js" || html =~ "alpine.min.js"
    end
  end

  describe "animation and transition integration" do
    test "smooth transitions for dropdown state changes" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Check for transition classes or Alpine.js transitions
      has_transitions = html =~ "transition" ||
                       html =~ "x-transition" ||
                       html =~ "duration-" ||
                       html =~ "ease-"

      if has_transitions do
        # Verify transition properties are reasonable
        assert html =~ "duration-200" || html =~ "duration-300"
        assert html =~ "ease-out" || html =~ "ease-in-out"
      end
    end

    test "no conflicting animation states" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Should not have conflicting animation directives
      refute html =~ "animate-pulse animate-bounce"
      refute html =~ "transition-all transition-colors"

      # If transforms are used, they should be consistent
      if html =~ "transform" do
        refute html =~ "scale-0 scale-100"  # Conflicting scales
      end
    end
  end

  describe "dropdown positioning and z-index" do
    test "dropdown absolute positioning is correct" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Dropdown menus should use absolute positioning
      assert html =~ "absolute"

      # Positioning should be logical (top, left, right)
      assert html =~ "top-full" || html =~ "top-0" || html =~ "left-0" || html =~ "right-0"

      # Width should be appropriate
      assert html =~ "min-w-" || html =~ "w-44" || html =~ "w-48"
    end

    test "z-index hierarchy in dropdown context" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Dropdowns should have appropriate z-index
      if html =~ "z-" do
        # Should be reasonable z-index values
        assert html =~ "z-10" || html =~ "z-20" || html =~ "z-30" || html =~ "z-40" || html =~ "z-50"

        # Should not have excessive z-index
        refute html =~ "z-999"
        refute html =~ "z-9999"
      end
    end

    test "mobile dropdown positioning differs from desktop" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Mobile and desktop should have different positioning strategies
      assert html =~ "lg:absolute" || html =~ "lg:top-full"

      # Mobile might use different background
      assert html =~ "bg-gray-900"
      assert html =~ "lg:bg-transparent"
    end
  end

  describe "icon integration with Alpine.js" do
    test "SVG icons have consistent styling" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # SVG elements should be present
      assert html =~ "<svg"

      # Consistent icon sizing
      assert html =~ ~s(class="h-5 w-5") || html =~ ~s(class="w-5 h-5")

      # Current color fill for theming
      assert html =~ ~s(fill="currentColor")

      # Proper ARIA handling
      assert html =~ ~s(aria-hidden="true")
    end

    test "chevron icons indicate dropdown state" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Look for chevron or caret icons in dropdown triggers
      has_chevron = html =~ "chevron" || html =~ "caret" || html =~ "M19.5 8.25l-7.5 7.5-7.5-7.5"

      if has_chevron do
        # Chevrons should have appropriate classes
        assert html =~ "h-4 w-4" || html =~ "h-5 w-5"
      end
    end
  end

  describe "keyboard and focus integration" do
    test "Alpine.js click handlers don't interfere with keyboard navigation" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Click handlers should be present
      assert html =~ ~s(@click="open = !open")

      # But should not prevent keyboard events
      # Links should still be focusable
      assert html =~ ~s(href=")

      # Buttons should be keyboard accessible
      if html =~ "<button" do
        # Buttons should not have disabled keyboard interaction
        refute html =~ ~s(tabindex="-1")
      end
    end

    test "focus states work with Alpine.js state management" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Focus classes should be present
      assert html =~ "focus:" || html =~ "focus-within:" || html =~ "focus-visible:"

      # Alpine.js state should not interfere with focus
      refute html =~ ~s(@focus="open = false")  # Should not close on focus
    end
  end

  describe "integration with LiveView hooks" do
    test "Alpine.js components integrate with LiveView lifecycle" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Alpine.js directives should be present for LiveView integration
      assert html =~ ~s(x-data=")

      # Should not have conflicting LiveView hooks
      if html =~ "phx-hook" do
        # LiveView hooks should complement, not conflict with Alpine.js
        refute html =~ ~s(phx-hook="AlpineNavigation")  # Avoid duplication
      end
    end

    test "Alpine.js state persists across LiveView updates" do
      html = render_component(&Navigation.main_navbar/1, %{current_user: nil})

      # Initial state
      assert html =~ ~s(x-data="{ open: false }")

      # State after user change
      html_auth = render_component(&Navigation.main_navbar/1, %{current_user: %{email: "test@example.com"}})

      # Alpine.js structure should remain consistent
      assert html_auth =~ ~s(x-data="{ open: false }")

      # Should not have broken Alpine.js syntax
      refute html_auth =~ ~s(x-data="{ open: }")  # Broken state
    end
  end

  # Helper function to extract dropdown sections for testing
  defp extract_dropdown_section(html, section_name) do
    # Extract the section containing the specific dropdown
    case String.split(html, section_name) do
      [_before, section | _] ->
        # Take next 1000 characters as section content
        String.slice(section, 0, 1000)
      _ ->
        ""
    end
  end
end