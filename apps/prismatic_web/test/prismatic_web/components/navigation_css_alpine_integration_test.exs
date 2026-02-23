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

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Navigation

  describe "Alpine.js directive integration" do
    test "dropdown components have correct Alpine.js data structure" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Each dropdown group has x-data="{ open: false }" on its <li> parent.
      # Verify there are exactly 4 dropdown groups with isolated state.
      x_data_count =
        html
        |> String.split(~s(x-data="{ open: false }"))
        |> length()
        |> Kernel.-(1)

      assert x_data_count == 4, "Expected 4 dropdown groups with x-data, got #{x_data_count}"

      # Verify all 4 group labels are present
      assert html =~ "Platform"
      assert html =~ "Developers"
      assert html =~ "Learn"
      assert html =~ "System"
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
      assert html =~ "x-transition:enter="
      assert html =~ "x-transition:leave="
    end

    test "Alpine.js syntax is valid and properly escaped" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # No syntax errors in Alpine.js expressions
      refute html =~ ~s(x-data="{ open false }")
      refute html =~ ~s(@click="open !open")

      # Proper quote usage
      assert html =~ ~s(x-data="{)
    end
  end

  describe "Tailwind CSS class integration" do
    test "color scheme consistency across dropdown groups" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Platform section uses indigo color scheme
      platform_section = html |> extract_dropdown_section_after("Platform")
      assert platform_section =~ "text-indigo-400"

      # Developers section uses blue color scheme
      developers_section = html |> extract_dropdown_section_after("Developers")
      assert developers_section =~ "text-blue-400"

      # Learn section uses emerald color scheme
      learn_section = html |> extract_dropdown_section_after("Learn")
      assert learn_section =~ "text-emerald-400"

      # System section uses violet color scheme
      system_section = html |> extract_dropdown_section_after("System")
      assert system_section =~ "text-violet-400"
    end

    test "hover states are properly configured" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Dropdown trigger hover states
      assert html =~ "hover:text-white"
      assert html =~ "hover:bg-white/5"

      # No conflicting hover states
      refute html =~ "hover:text-black"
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
      assert html =~ "px-3"
      assert html =~ "py-2"
      assert html =~ "gap-2.5"

      # Icon sizing
      assert html =~ "h-5 w-5" || html =~ "w-5 h-5"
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
    end
  end

  describe "x-cloak flash prevention" do
    test "x-cloak attribute is present on dropdown panels" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # x-cloak should be present on dropdown panels to prevent flash
      assert html =~ "x-cloak"

      # All dropdown content should have x-show for toggling
      assert html =~ ~s(x-show="open")
    end

    test "dropdown panels load hidden by default" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Dropdowns should have x-show="open" (starts as false)
      # and x-cloak to prevent flash during Alpine.js init
      dropdown_sections = [
        html |> extract_dropdown_section_after("Platform"),
        html |> extract_dropdown_section_after("Developers"),
        html |> extract_dropdown_section_after("Learn"),
        html |> extract_dropdown_section_after("System")
      ]

      has_hidden_start = Enum.all?(dropdown_sections, &String.contains?(&1, "x-show=\"open\""))
      assert has_hidden_start, "All dropdowns should start hidden via x-show"
    end
  end

  describe "animation and transition integration" do
    test "smooth transitions for dropdown state changes" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Transition classes for dropdown animations
      assert html =~ "transition"
      assert html =~ "ease-out"
      assert html =~ "duration-100"
    end

    test "no conflicting animation states" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Should not have conflicting animation directives
      refute html =~ "animate-pulse animate-bounce"
      refute html =~ "transition-all transition-colors"
    end
  end

  describe "dropdown positioning and z-index" do
    test "dropdown absolute positioning is correct" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Dropdown menus should use absolute positioning
      assert html =~ "absolute"

      # Positioning should be logical
      assert html =~ "left-0"

      # Width should be appropriate (w-56 in the actual component)
      assert html =~ "w-56"
    end

    test "z-index hierarchy in dropdown context" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Dropdowns should have appropriate z-index
      assert html =~ "z-50"

      # Should not have excessive z-index
      refute html =~ "z-999"
      refute html =~ "z-9999"
    end

    test "mobile dropdown positioning differs from desktop" do
      html = render_component(&Navigation.main_navbar/1, %{})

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

      # Current color fill for theming
      assert html =~ ~s(fill="currentColor")

      # Proper ARIA handling
      assert html =~ ~s(aria-hidden="true")
    end

    test "chevron icons indicate dropdown state" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Chevron rotation bound to Alpine.js open state
      assert html =~ ~s(x-bind:class="open ? 'rotate-180' : ''")
    end
  end

  describe "keyboard and focus integration" do
    test "Alpine.js click handlers don't interfere with keyboard navigation" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Click handlers should be present
      assert html =~ ~s(@click="open = !open")

      # Links should still be focusable
      assert html =~ ~s(href=")

      # Buttons should be keyboard accessible (no negative tabindex)
      refute html =~ ~s(tabindex="-1")
    end

    test "focus states work with Alpine.js state management" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Focus ring classes should be present for accessibility
      assert html =~ "focus:"

      # Alpine.js state should not interfere with focus
      refute html =~ ~s(@focus="open = false")
    end
  end

  describe "integration with LiveView hooks" do
    test "Alpine.js components integrate with LiveView lifecycle" do
      html = render_component(&Navigation.main_navbar/1, %{})

      # Alpine.js directives should be present for LiveView integration
      assert html =~ ~s(x-data=")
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
      refute html_auth =~ ~s(x-data="{ open: }")
    end
  end

  # Helper: extract dropdown section content AFTER the section name
  defp extract_dropdown_section_after(html, section_name) do
    case String.split(html, section_name) do
      [_before, section | _] ->
        String.slice(section, 0, 1000)

      _ ->
        ""
    end
  end

end
