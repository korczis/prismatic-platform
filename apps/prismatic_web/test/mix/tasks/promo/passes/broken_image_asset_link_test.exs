defmodule Mix.Tasks.Promo.Passes.BrokenImageAssetLinkTest do
  @moduledoc """
  Tests for the broken-image-asset-link detector pass.

  See `Mix.Tasks.Promo.Passes.BrokenImageAssetLink` for the bug-class
  writeup. The pass is detect-only — image paths cannot be safely
  guessed by autofix.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Promo.Passes.BrokenImageAssetLink

  setup do
    # Build a synthetic repo layout matching the real tree:
    #   <tmp>/.git/
    #   <tmp>/sites/promo/static/
    #   <tmp>/apps/prismatic_web/priv/static/
    #   <tmp>/apps/prismatic_web/priv/content/   (= content_root)
    tmp = Path.join(System.tmp_dir!(), "broken_image_#{System.unique_integer([:positive])}")
    File.mkdir_p!(Path.join(tmp, ".git"))
    File.mkdir_p!(Path.join(tmp, "sites/promo/static/img"))
    File.mkdir_p!(Path.join(tmp, "apps/prismatic_web/priv/static"))
    content_root = Path.join(tmp, "apps/prismatic_web/priv/content")
    File.mkdir_p!(content_root)

    on_exit(fn -> File.rm_rf!(tmp) end)
    {:ok, tmp: tmp, content_root: content_root}
  end

  test "id and name", _ do
    assert BrokenImageAssetLink.id() == :broken_image_asset_link
    assert BrokenImageAssetLink.name() == "BROKEN_IMAGE_ASSET_LINK"
  end

  test "detects broken absolute path in markdown", %{content_root: cr} do
    file = Path.join(cr, "a.md")
    File.write!(file, "Some text.\n\n![alt](/img/missing.png)\n")

    {:violations, viols} = BrokenImageAssetLink.run([file], content_root: cr, check: true)
    assert length(viols) == 1
    [v] = viols
    assert v.pass == :broken_image_asset_link
    assert v.message =~ "/img/missing.png"
    assert v.message =~ "markdown image ref"
  end

  test "detects broken bare-relative path", %{content_root: cr} do
    file = Path.join(cr, "a.md")
    File.write!(file, "![alt](missing.png)\n")

    {:violations, viols} = BrokenImageAssetLink.run([file], content_root: cr, check: true)
    assert length(viols) == 1
  end

  test "passes valid absolute path resolved against sites/promo/static", %{tmp: tmp, content_root: cr} do
    File.write!(Path.join(tmp, "sites/promo/static/img/logo.png"), "binary")

    file = Path.join(cr, "a.md")
    File.write!(file, "![alt](/img/logo.png)\n")

    assert {:ok, 0} = BrokenImageAssetLink.run([file], content_root: cr, check: true)
  end

  test "passes valid relative path resolved against priv/static", %{tmp: tmp, content_root: cr} do
    File.write!(Path.join(tmp, "apps/prismatic_web/priv/static/foo.png"), "binary")

    file = Path.join(cr, "a.md")
    File.write!(file, "![alt](foo.png)\n")

    assert {:ok, 0} = BrokenImageAssetLink.run([file], content_root: cr, check: true)
  end

  test "skips https external URLs", %{content_root: cr} do
    file = Path.join(cr, "a.md")
    File.write!(file, "![alt](https://cdn.example.com/img.png)\n")
    assert {:ok, 0} = BrokenImageAssetLink.run([file], content_root: cr, check: true)
  end

  test "skips http, //, data:, mailto: prefixes", %{content_root: cr} do
    file = Path.join(cr, "a.md")

    File.write!(file, """
    ![](http://insecure.example.com/img.png)
    ![](//cdn.example.com/img.png)
    ![](data:image/png;base64,iVBORw0KGgo)
    """)

    assert {:ok, 0} = BrokenImageAssetLink.run([file], content_root: cr, check: true)
  end

  test "skips refs inside fenced code blocks", %{content_root: cr} do
    file = Path.join(cr, "a.md")

    File.write!(file, """
    Example:

    ```md
    ![alt](/img/missing.png)
    ```

    Done.
    """)

    assert {:ok, 0} = BrokenImageAssetLink.run([file], content_root: cr, check: true)
  end

  test "detects broken frontmatter image field", %{content_root: cr} do
    file = Path.join(cr, "a.md")

    File.write!(file, """
    +++
    title = "Foo"
    [extra]
    image = "/img/missing-hero.png"
    +++

    Body.
    """)

    {:violations, viols} = BrokenImageAssetLink.run([file], content_root: cr, check: true)
    assert length(viols) == 1
    [v] = viols
    assert v.message =~ "/img/missing-hero.png"
    assert v.message =~ "frontmatter image field"
  end

  test "passes valid frontmatter image field", %{tmp: tmp, content_root: cr} do
    File.write!(Path.join(tmp, "sites/promo/static/img/hero.png"), "binary")

    file = Path.join(cr, "a.md")

    File.write!(file, """
    +++
    title = "Foo"
    [extra]
    image = "/img/hero.png"
    +++

    Body.
    """)

    assert {:ok, 0} = BrokenImageAssetLink.run([file], content_root: cr, check: true)
  end

  test "respects exemption marker", %{content_root: cr} do
    file = Path.join(cr, "a.md")

    File.write!(file, """
    <!-- NLLB:IMG_OK -->

    ![alt](/img/totally-missing.png)
    """)

    assert {:ok, 0} = BrokenImageAssetLink.run([file], content_root: cr, check: true)
  end

  test "handles ![alt](path \"title\") syntax", %{content_root: cr} do
    file = Path.join(cr, "a.md")
    File.write!(file, ~s|![alt](/img/missing.png "Logo title")\n|)

    {:violations, viols} = BrokenImageAssetLink.run([file], content_root: cr, check: true)
    assert length(viols) == 1
  end

  test "handles nested [![alt](img.png)](link) — inner image checked", %{content_root: cr} do
    file = Path.join(cr, "a.md")
    File.write!(file, "[![alt](/img/inner-missing.png)](https://example.com)\n")

    {:violations, viols} = BrokenImageAssetLink.run([file], content_root: cr, check: true)
    assert length(viols) == 1
    [v] = viols
    assert v.message =~ "/img/inner-missing.png"
  end

  test "strips query string and fragment before resolution", %{tmp: tmp, content_root: cr} do
    File.write!(Path.join(tmp, "sites/promo/static/img/logo.png"), "binary")

    file = Path.join(cr, "a.md")

    File.write!(file, """
    ![v2](/img/logo.png?v=2)
    ![anchor](/img/logo.png#fragment)
    """)

    assert {:ok, 0} = BrokenImageAssetLink.run([file], content_root: cr, check: true)
  end

  test "non-check mode is a no-op (no autofix)", %{content_root: cr} do
    file = Path.join(cr, "a.md")
    contents = "![alt](/img/missing.png)\n"
    File.write!(file, contents)

    # Default mode (check: false) returns {:ok, 0} and does not modify file.
    assert {:ok, 0} = BrokenImageAssetLink.run([file], content_root: cr)
    assert File.read!(file) == contents
  end

  test "check mode reports both md ref and frontmatter ref together", %{content_root: cr} do
    file = Path.join(cr, "a.md")

    File.write!(file, """
    +++
    title = "Foo"
    [extra]
    image = "/img/missing-hero.png"
    +++

    ![alt](/img/missing-body.png)
    """)

    {:violations, viols} = BrokenImageAssetLink.run([file], content_root: cr, check: true)
    assert length(viols) == 2
    paths = Enum.map(viols, & &1.message)
    assert Enum.any?(paths, &String.contains?(&1, "/img/missing-hero.png"))
    assert Enum.any?(paths, &String.contains?(&1, "/img/missing-body.png"))
  end
end
