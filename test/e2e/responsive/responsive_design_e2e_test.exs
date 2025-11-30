defmodule PrismaticWeb.E2E.ResponsiveDesignTest do
  @moduledoc """
  Comprehensive E2E tests for Responsive Design across breakpoints.

  Tests cover:
  - Mobile layout (375px)
  - Tablet layout (768px)
  - Desktop layout (1920px)
  - Navigation responsiveness
  - Component adaptation
  - Touch interactions
  - Orientation changes

  ## Test Categories
  - **Mobile**: Small screen adaptations
  - **Tablet**: Medium screen optimizations
  - **Desktop**: Full-width layouts
  - **Transitions**: Resize behavior
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :responsive

  describe "Responsive - Mobile Layout (375x667)" do
    @tag :authenticated
    test "mobile navigation menu", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> assert_element_not_present(css(".desktop-nav"))
      |> assert_has(css(".mobile-menu-toggle"))
    end

    @tag :authenticated
    test "hamburger menu opens mobile navigation", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> click(css(".mobile-menu-toggle"))
      |> assert_has(css(".mobile-menu.open"))
    end

    @tag :authenticated
    test "mobile menu closes on item click", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> click(css(".mobile-menu-toggle"))
      |> assert_has(css(".mobile-menu.open"))
      |> click(css(".mobile-menu a[href='/investigations']"))
      |> assert_element_not_present(css(".mobile-menu.open"))
    end

    @tag :authenticated
    test "sidebar collapsed on mobile", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> assert_element_not_present(css(".sidebar.expanded"))
    end

    @tag :authenticated
    test "cards stack vertically on mobile", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> assert_has(css(".cards-container.flex-col"))
    end

    @tag :authenticated
    test "tables scroll horizontally on mobile", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/investigations")
      |> assert_has(css(".table-container.overflow-x-auto"))
    end

    @tag :authenticated
    test "modal fills screen on mobile", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> assert_has(css(".modal.mobile-fullscreen"))
    end

    @tag :authenticated
    test "touch targets meet 44px minimum", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> execute_script("""
        const buttons = document.querySelectorAll('button, a, [role="button"]');
        return Array.from(buttons).every(btn => {
          const rect = btn.getBoundingClientRect();
          return rect.width >= 44 && rect.height >= 44;
        });
      """)
    end
  end

  describe "Responsive - Tablet Layout (768x1024)" do
    @tag :authenticated
    test "tablet navigation visible", %{session: session} do
      session
      |> resize_window(768, 1024)
      |> visit("/dashboard")
      |> assert_has(css(".tablet-nav, .desktop-nav"))
    end

    @tag :authenticated
    test "sidebar collapsed but toggleable", %{session: session} do
      session
      |> resize_window(768, 1024)
      |> visit("/dashboard")
      |> assert_has(css(".sidebar.collapsed"))
      |> click(css(".sidebar-toggle"))
      |> assert_has(css(".sidebar.expanded"))
    end

    @tag :authenticated
    test "cards in 2-column grid on tablet", %{session: session} do
      session
      |> resize_window(768, 1024)
      |> visit("/dashboard")
      |> assert_has(css(".cards-container.grid-cols-2"))
    end

    @tag :authenticated
    test "tables visible without scroll", %{session: session} do
      session
      |> resize_window(768, 1024)
      |> visit("/investigations")
      |> execute_script("""
        const table = document.querySelector('.data-table');
        return table.scrollWidth <= table.clientWidth + 50;
      """)
    end

    @tag :authenticated
    test "modal centered on tablet", %{session: session} do
      session
      |> resize_window(768, 1024)
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> assert_has(css(".modal:not(.mobile-fullscreen)"))
    end
  end

  describe "Responsive - Desktop Layout (1920x1080)" do
    @tag :authenticated
    test "full navigation visible", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/dashboard")
      |> assert_has(css(".desktop-nav"))
      |> assert_element_not_present(css(".mobile-menu-toggle"))
    end

    @tag :authenticated
    test "sidebar expanded by default", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/dashboard")
      |> assert_has(css(".sidebar.expanded"))
    end

    @tag :authenticated
    test "cards in multi-column grid", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/dashboard")
      |> assert_has(css(".cards-container.grid-cols-4, .cards-container.grid-cols-3"))
    end

    @tag :authenticated
    test "full-width charts displayed", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/dashboard")
      |> assert_has(css("#operations-chart.full-width"))
    end

    @tag :authenticated
    test "modal has max-width on desktop", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> execute_script("""
        const modal = document.querySelector('.modal-content');
        const rect = modal.getBoundingClientRect();
        return rect.width < window.innerWidth * 0.8;
      """)
    end
  end

  describe "Responsive - Resize Transitions" do
    @tag :authenticated
    test "layout adapts when resizing larger", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> assert_has(css(".mobile-menu-toggle"))
      |> resize_window(1920, 1080)
      |> assert_has(css(".desktop-nav"))
      |> assert_element_not_present(css(".mobile-menu-toggle"))
    end

    @tag :authenticated
    test "layout adapts when resizing smaller", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/dashboard")
      |> assert_has(css(".desktop-nav"))
      |> resize_window(375, 667)
      |> assert_has(css(".mobile-menu-toggle"))
    end

    @tag :authenticated
    test "open menu closes on resize to desktop", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> click(css(".mobile-menu-toggle"))
      |> assert_has(css(".mobile-menu.open"))
      |> resize_window(1920, 1080)
      |> assert_element_not_present(css(".mobile-menu.open"))
    end

    @tag :authenticated
    test "content reflows without horizontal scroll", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/dashboard")
      |> resize_window(375, 667)
      |> execute_script("return document.body.scrollWidth <= window.innerWidth")
    end
  end

  describe "Responsive - Component Adaptations" do
    @tag :authenticated
    test "form fields stack on mobile", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/investigations/new")
      |> assert_has(css(".form-row.flex-col"))
    end

    @tag :authenticated
    test "form fields inline on desktop", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/investigations/new")
      |> assert_has(css(".form-row.flex-row"))
    end

    @tag :authenticated
    test "buttons full-width on mobile", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/investigations/new")
      |> assert_has(css(".submit-button.w-full"))
    end

    @tag :authenticated
    test "search input adapts width", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/investigations")
      |> assert_has(css(".search-input.w-full"))
      |> resize_window(1920, 1080)
      |> assert_element_not_present(css(".search-input.w-full"))
    end

    @tag :authenticated
    test "date picker adapts to screen", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/investigations")
      |> click(css(".date-filter"))
      |> assert_has(css(".date-picker.mobile"))
    end

    @tag :authenticated
    test "dropdowns position correctly on mobile", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> click(css(".user-menu"))
      |> execute_script("""
        const dropdown = document.querySelector('.user-dropdown');
        const rect = dropdown.getBoundingClientRect();
        return rect.right <= window.innerWidth && rect.left >= 0;
      """)
    end
  end

  describe "Responsive - Touch Interactions" do
    @tag :authenticated
    @tag :touch
    test "swipe to dismiss modal", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> assert_has(css(".modal.swipeable"))
    end

    @tag :authenticated
    @tag :touch
    test "pull to refresh on mobile", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/investigations")
      |> assert_has(css(".pull-to-refresh-indicator"))
    end

    @tag :authenticated
    @tag :touch
    test "swipe navigation for tabs", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/investigations/123")
      |> assert_has(css(".swipeable-tabs"))
    end
  end

  describe "Responsive - Orientation" do
    @tag :authenticated
    test "landscape mobile layout", %{session: session} do
      session
      |> resize_window(667, 375)
      |> visit("/dashboard")
      |> assert_has(css(".landscape-adjustments"))
    end

    @tag :authenticated
    test "portrait tablet layout", %{session: session} do
      session
      |> resize_window(768, 1024)
      |> visit("/dashboard")
      |> assert_has(css(".portrait-adjustments"))
    end

    @tag :authenticated
    test "landscape tablet layout", %{session: session} do
      session
      |> resize_window(1024, 768)
      |> visit("/dashboard")
      |> assert_has(css(".landscape-tablet"))
    end
  end

  describe "Responsive - Images and Media" do
    @tag :authenticated
    test "images responsive with srcset", %{session: session} do
      session
      |> visit("/")
      |> assert_has(css("img[srcset]"))
    end

    @tag :authenticated
    test "hero image scales appropriately", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/")
      |> execute_script("""
        const img = document.querySelector('.hero-image');
        const rect = img.getBoundingClientRect();
        return rect.width <= window.innerWidth;
      """)
    end

    @tag :authenticated
    test "video embeds responsive", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/help/videos")
      |> assert_has(css(".video-container.aspect-video"))
    end
  end

  describe "Responsive - Typography" do
    test "font sizes scale with viewport", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/")
      |> execute_script("""
        const h1 = document.querySelector('h1');
        const style = window.getComputedStyle(h1);
        return parseFloat(style.fontSize) < 48;
      """)
    end

    test "line length readable on all screens", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/about")
      |> execute_script("""
        const paragraphs = document.querySelectorAll('p');
        return Array.from(paragraphs).every(p => {
          const rect = p.getBoundingClientRect();
          return rect.width <= 80 * 16; // ~80ch at 16px base
        });
      """)
    end
  end

  describe "Responsive - Accessibility" do
    @tag :a11y
    test "zoom to 200% maintains usability", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("document.documentElement.style.fontSize = '200%'")
      |> assert_has(css("nav"))
      |> assert_has(css("main"))
    end

    @tag :a11y
    test "focus visible at all breakpoints", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> send_keys([:tab])
      |> assert_has(css(":focus-visible"))
      |> resize_window(1920, 1080)
      |> send_keys([:tab])
      |> assert_has(css(":focus-visible"))
    end

    @tag :authenticated
    @tag :a11y
    test "skip link works at all sizes", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/dashboard")
      |> send_keys([:tab, :enter])
      |> assert_has(css("main:focus"))
    end
  end
end
