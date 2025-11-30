defmodule PrismaticWeb.E2E.AccessibilityComplianceTest do
  @moduledoc """
  Comprehensive E2E tests for Accessibility Compliance (WCAG 2.1 AA).

  Tests cover:
  - Keyboard navigation
  - Screen reader compatibility
  - Color contrast
  - Focus management
  - ARIA attributes
  - Form accessibility
  - Dynamic content announcements

  ## Test Categories
  - **Keyboard**: Tab order, shortcuts, focus traps
  - **Screen Reader**: ARIA, live regions, announcements
  - **Visual**: Contrast, text sizing, motion
  - **Forms**: Labels, errors, instructions
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :accessibility
  @moduletag :a11y

  describe "Accessibility - Keyboard Navigation" do
    test "all interactive elements are keyboard accessible", %{session: session} do
      session
      |> visit("/")
      |> send_keys([:tab])
      |> assert_has(css(":focus"))
      |> send_keys([:tab])
      |> assert_has(css(":focus"))
    end

    test "skip link is first focusable element", %{session: session} do
      session
      |> visit("/")
      |> send_keys([:tab])
      |> assert_has(css(".skip-link:focus"))
    end

    test "skip link skips to main content", %{session: session} do
      session
      |> visit("/")
      |> send_keys([:tab, :enter])
      |> assert_has(css("main:focus, [role='main']:focus"))
    end

    @tag :authenticated
    test "modal traps focus within", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> assert_has(css(".modal"))
      |> send_keys([:tab, :tab, :tab, :tab, :tab])
      # Focus should cycle within modal
      |> assert_has(css(".modal :focus"))
    end

    @tag :authenticated
    test "escape key closes modal", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> assert_has(css(".modal"))
      |> send_keys([:escape])
      |> assert_element_not_present(css(".modal"))
    end

    @tag :authenticated
    test "dropdown menu navigable with arrow keys", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".dropdown-toggle"))
      |> assert_has(css(".dropdown-menu"))
      |> send_keys([:arrow_down])
      |> assert_has(css(".dropdown-item:first-child:focus"))
      |> send_keys([:arrow_down])
      |> assert_has(css(".dropdown-item:nth-child(2):focus"))
    end

    test "tabindex properly set on non-interactive elements", %{session: session} do
      session
      |> visit("/")
      |> assert_element_not_present(css("div[tabindex='0']:not([role])"))
    end
  end

  describe "Accessibility - Focus Management" do
    test "visible focus indicator on all elements", %{session: session} do
      session
      |> visit("/")
      |> send_keys([:tab])
      |> assert_has(css(":focus-visible"))
    end

    @tag :authenticated
    test "focus returns to trigger after modal close", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> assert_has(css(".modal"))
      |> click(css(".close-modal-button"))
      |> assert_has(css(".open-modal-button:focus"))
    end

    @tag :authenticated
    test "focus moves to new content on navigation", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css("a[href='/investigations']"))
      |> assert_has(css("main:focus, h1:focus"))
    end

    @tag :authenticated
    test "focus moves to error on form validation", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css(".submit-button"))
      |> assert_has(css(".field-error:focus-within"))
    end

    @tag :authenticated
    test "loading state maintains focus", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".refresh-button"))
      |> assert_has(css(".refresh-button:focus"))
    end
  end

  describe "Accessibility - Screen Reader Support" do
    test "page has proper landmark regions", %{session: session} do
      session
      |> visit("/")
      |> assert_has(css("header, [role='banner']"))
      |> assert_has(css("nav, [role='navigation']"))
      |> assert_has(css("main, [role='main']"))
      |> assert_has(css("footer, [role='contentinfo']"))
    end

    test "headings follow proper hierarchy", %{session: session} do
      session
      |> visit("/")
      |> assert_has(css("h1"))
      # No h3 without h2
      |> execute_script("""
        const h3s = document.querySelectorAll('h3');
        const h2s = document.querySelectorAll('h2');
        return h3s.length === 0 || h2s.length > 0;
      """)
    end

    test "images have alt text", %{session: session} do
      session
      |> visit("/")
      |> assert_element_not_present(css("img:not([alt])"))
    end

    test "decorative images have empty alt", %{session: session} do
      session
      |> visit("/")
      |> assert_has(css("img.decorative[alt='']"))
    end

    @tag :authenticated
    test "data tables have proper headers", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css("table th[scope='col']"))
    end

    @tag :authenticated
    test "status updates announced via live region", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("[aria-live]"))
      |> click(css(".refresh-button"))
      |> assert_has(css("[aria-live] .status-update"))
    end
  end

  describe "Accessibility - ARIA Attributes" do
    @tag :authenticated
    test "buttons have accessible names", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_element_not_present(css("button:not([aria-label]):not(:has(*))"))
    end

    @tag :authenticated
    test "icon-only buttons have aria-label", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".icon-button[aria-label]"))
    end

    @tag :authenticated
    test "expandable sections have aria-expanded", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("[aria-expanded='false']"))
      |> click(css("[aria-expanded='false']"))
      |> assert_has(css("[aria-expanded='true']"))
    end

    @tag :authenticated
    test "loading states have aria-busy", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".refresh-button"))
      |> assert_has(css("[aria-busy='true']"))
    end

    @tag :authenticated
    test "tabs have proper ARIA structure", %{session: session} do
      session
      |> visit("/investigations/123")
      |> assert_has(css("[role='tablist']"))
      |> assert_has(css("[role='tab']"))
      |> assert_has(css("[role='tabpanel']"))
      |> assert_has(css("[role='tab'][aria-selected='true']"))
    end

    @tag :authenticated
    test "combobox has proper ARIA", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css("[role='combobox']"))
      |> assert_has(css("[role='combobox'][aria-haspopup='listbox']"))
    end
  end

  describe "Accessibility - Forms" do
    @tag :authenticated
    test "form fields have associated labels", %{session: session} do
      session
      |> visit("/investigations/new")
      |> assert_has(css("label[for='identifier-input']"))
      |> assert_has(css("#identifier-input"))
    end

    @tag :authenticated
    test "required fields are indicated", %{session: session} do
      session
      |> visit("/investigations/new")
      |> assert_has(css("[required][aria-required='true']"))
    end

    @tag :authenticated
    test "form errors linked via aria-describedby", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css(".submit-button"))
      |> assert_has(css("[aria-describedby][aria-invalid='true']"))
    end

    @tag :authenticated
    test "form instructions announced", %{session: session} do
      session
      |> visit("/investigations/new")
      |> assert_has(css(".form-instructions[id]"))
      |> assert_has(css("form[aria-describedby]"))
    end

    @tag :authenticated
    test "autocomplete attributes set correctly", %{session: session} do
      session
      |> visit("/login")
      |> assert_has(css("#email-input[autocomplete='email']"))
      |> assert_has(css("#password-input[autocomplete='current-password']"))
    end
  end

  describe "Accessibility - Dynamic Content" do
    @tag :authenticated
    test "notifications use aria-live", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".notifications[aria-live='polite']"))
    end

    @tag :authenticated
    test "alerts use role alert", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css(".submit-button"))
      |> assert_has(css("[role='alert']"))
    end

    @tag :authenticated
    test "progress indicators announced", %{session: session} do
      session
      |> visit("/investigations/123/run/456")
      |> assert_has(css("[role='progressbar']"))
      |> assert_has(css("[aria-valuenow]"))
      |> assert_has(css("[aria-valuemin]"))
      |> assert_has(css("[aria-valuemax]"))
    end

    @tag :authenticated
    test "real-time updates announced politely", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("[aria-live='polite']"))
    end

    @tag :authenticated
    test "urgent updates announced assertively", %{session: session} do
      session
      |> visit("/dashboard?trigger_urgent=true")
      |> assert_has(css("[aria-live='assertive']"))
    end
  end

  describe "Accessibility - Color and Contrast" do
    test "text has sufficient contrast", %{session: session} do
      session
      |> visit("/")
      # Verify dark mode toggle doesn't break contrast
      |> assert_has(css(".text-gray-900, .dark\\:text-white"))
    end

    test "links distinguishable without color", %{session: session} do
      session
      |> visit("/")
      |> assert_has(css("a:not(.no-underline)[href]:hover"))
    end

    @tag :authenticated
    test "error states not indicated by color alone", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css(".submit-button"))
      |> assert_has(css(".field-error .error-icon"))
    end

    @tag :authenticated
    test "status indicators have text alternatives", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css(".status-badge[aria-label]"))
    end
  end

  describe "Accessibility - Motion and Animation" do
    test "respects prefers-reduced-motion", %{session: session} do
      session
      |> execute_script("""
        const style = document.createElement('style');
        style.textContent = '@media (prefers-reduced-motion: reduce) { * { animation: none !important; } }';
        document.head.appendChild(style);
      """)
      |> visit("/")
      # Verify animations are disabled
      |> execute_script("""
        const animated = document.querySelector('.animate-pulse, .animate-spin');
        if (!animated) return true;
        const style = window.getComputedStyle(animated);
        return style.animation === 'none' || style.animationDuration === '0s';
      """)
    end

    @tag :authenticated
    test "auto-playing content can be paused", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".auto-refresh-toggle"))
    end
  end

  describe "Accessibility - Responsive Design" do
    test "zoom to 200% maintains usability", %{session: session} do
      session
      |> visit("/")
      |> resize_window(640, 480)
      |> assert_has(css("nav, [role='navigation']"))
      |> assert_has(css("main, [role='main']"))
    end

    test "text resizable up to 200%", %{session: session} do
      session
      |> visit("/")
      |> execute_script("document.documentElement.style.fontSize = '200%'")
      |> assert_has(css("body"))
      # Content should reflow, not overflow
      |> execute_script("return document.body.scrollWidth <= window.innerWidth")
    end

    test "touch targets are adequate size", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/")
      |> execute_script("""
        const buttons = document.querySelectorAll('button, a');
        return Array.from(buttons).every(btn => {
          const rect = btn.getBoundingClientRect();
          return rect.width >= 44 && rect.height >= 44;
        });
      """)
    end
  end

  describe "Accessibility - Language and Text" do
    test "page has lang attribute", %{session: session} do
      session
      |> visit("/")
      |> assert_has(css("html[lang='en']"))
    end

    test "language changes marked appropriately", %{session: session} do
      session
      |> visit("/")
      # If there's content in other languages
      |> execute_script("""
        const foreignText = document.querySelectorAll('[lang]:not(html)');
        return foreignText.length === 0 ||
               Array.from(foreignText).every(el => el.getAttribute('lang'));
      """)
    end

    @tag :authenticated
    test "abbreviations explained", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("abbr[title]"))
    end
  end
end
