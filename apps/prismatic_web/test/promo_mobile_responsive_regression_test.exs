defmodule PromoMobileResponsiveRegressionTest do
  @moduledoc """
  Regression test for the promo-site mobile-responsivity fix.

  Issue: Static Zola promo site at sites/promo/ was not mobile-friendly
  despite having a correct viewport meta tag and Tailwind/Flowbite stack.
  Root cause: 212 markdown files (mostly glossary) contained 3-4 column
  tables that rendered as default `display: table`. On viewports < 640px
  these tables forced the whole document wider than the screen, breaking
  mobile layout.

  Fix:
    1. prose.css `.prose table` got `display: block; overflow-x: auto;
       max-width: 100%;` so wide tables scroll inside their container.
    2. flowbite-custom.css got a global safety net:
         - html, body { overflow-x: hidden; max-width: 100% }
         - fluid media defaults (img, svg, video, iframe, embed, object)
         - .prose overflow-wrap: break-word for long unbreakable strings.

  Each test asserts ONE invariant from the fix. If a future refactor
  removes any rule, the corresponding test fails — preventing regression.

  These are deterministic file-content assertions (no Zola build, no
  browser, no CSS parser). Mirrors the bash regression suite at
  test/scripts/test-promo-mobile-responsive.sh and shares the same
  invariants — both run in CI for defense in depth.
  """

  use ExUnit.Case, async: true

  @repo_root Path.expand("../../..", __DIR__)
  @prose_css Path.join(@repo_root, "sites/promo/static/css/prose.css")
  @flowbite_custom_css Path.join(@repo_root, "sites/promo/static/css/flowbite-custom.css")
  @base_html Path.join(@repo_root, "sites/promo/templates/base.html")
  @application_teaser Path.join(@repo_root, "sites/promo/templates/macros/application-teaser.html")

  # Extracts the first `.prose table { ... }` block from prose.css.
  defp prose_table_block do
    @prose_css
    |> File.read!()
    |> String.split(~r/\.prose table\s*\{/, parts: 2)
    |> List.last()
    |> String.split("}", parts: 2)
    |> List.first()
  end

  # Extracts the first `selector { ... }` block whose first selector matches
  # the given prefix (e.g. "html," or "img,") from flowbite-custom.css.
  defp css_block_starting_with(prefix) do
    @flowbite_custom_css
    |> File.read!()
    |> String.split(~r/\n(?=#{Regex.escape(prefix)})/, parts: 2)
    |> List.last()
    |> String.split("}", parts: 2)
    |> List.first()
  end

  describe "prose.css: .prose table mobile-safe overflow" do
    test "uses display: block to enable horizontal overflow" do
      assert prose_table_block() =~ ~r/display:\s*block/,
             ".prose table must use display: block for overflow-x to work"
    end

    test "declares overflow-x: auto" do
      assert prose_table_block() =~ ~r/overflow-x:\s*auto/,
             ".prose table must declare overflow-x: auto so wide tables scroll"
    end

    test "caps width at 100% of container" do
      assert prose_table_block() =~ ~r/max-width:\s*100%/,
             ".prose table must declare max-width: 100% to stay inside container"
    end
  end

  describe "flowbite-custom.css: viewport safety net" do
    test "html/body block sets overflow-x: hidden" do
      block = css_block_starting_with("html,")

      assert block =~ ~r/overflow-x:\s*hidden/,
             "html/body must declare overflow-x: hidden as safety net"
    end

    test "media-element block sets max-width: 100%" do
      block = css_block_starting_with("img,")

      assert block =~ ~r/max-width:\s*100%/,
             "img/svg/video/iframe/embed/object must default to fluid sizing"
    end

    test "prose elements use overflow-wrap: break-word" do
      content = File.read!(@flowbite_custom_css)

      assert content =~ ~r/overflow-wrap:\s*break-word/,
             "long unbreakable strings (URLs, hashes) must wrap inside prose"
    end
  end

  describe "base.html: viewport meta tag" do
    test "declares a viewport meta tag" do
      content = File.read!(@base_html)

      assert content =~ ~r/name=["']viewport["']/,
             "base.html must contain <meta name=\"viewport\" ...>"
    end

    test "viewport content uses width=device-width" do
      content = File.read!(@base_html)

      assert content =~ ~r/content=["']width=device-width/,
             "viewport meta must use width=device-width for mobile rendering"
    end
  end

  describe "application-teaser.html: responsive interactive demo grids" do
    test "no parent grid uses fixed grid-cols-N (3..9) without responsive prefix" do
      content = File.read!(@application_teaser)

      refute content =~ ~r/class="grid grid-cols-[3-9][^"]*"/,
             "application-teaser parent grids must use grid-cols-1 lg:grid-cols-N " <>
               "so canvases stack vertically on mobile instead of being crushed"
    end

    test "no col-span child uses unprefixed col-span-N (2..9)" do
      content = File.read!(@application_teaser)

      refute content =~ ~r/class="col-span-[2-9]/,
             "application-teaser col-span children must use lg:col-span-N " <>
               "so they collapse to single-column under lg breakpoint"
    end
  end

  describe "form inputs: iOS auto-zoom prevention (≥16px font)" do
    test "no <input>/<select>/<textarea> uses text-xs or text-sm in templates" do
      templates_dir = Path.join(@repo_root, "sites/promo/templates")

      offenders =
        templates_dir
        |> Path.join("**/*.html")
        |> Path.wildcard()
        |> Enum.flat_map(fn file ->
          file
          |> File.read!()
          |> then(fn body ->
            Regex.scan(
              ~r/<(?:input|select|textarea)\b[^>]*?\bclass="[^"]*?\btext-(?:xs|sm)\b[^"]*"/s,
              body
            )
            |> Enum.map(fn _ -> file end)
          end)
        end)

      assert offenders == [],
             "Found <input>/<select>/<textarea> with text-xs/text-sm — would " <>
               "trigger iOS Safari auto-zoom on focus. Files: " <>
               (offenders |> Enum.uniq() |> Enum.join(", "))
    end
  end

  describe "navbar dropdown items: 44px touch target (Apple HIG)" do
    test "no dropdown item uses py-2 with text-sm text-gray-300" do
      content = File.read!(@base_html)

      refute content =~ ~r/class="flex items-center gap-2.5 px-3 py-2 text-sm text-gray-300/,
             "navbar dropdown items must use py-3 + min-h-[44px] to meet " <>
               "Apple HIG 44pt minimum touch target"
    end
  end
end
