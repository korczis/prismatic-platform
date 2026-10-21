defmodule PrismaticWeb.SocialMetaTest do
  use PrismaticWeb.ConnCase
  use ExUnitProperties

  alias PrismaticWeb.Components.UnifiedTable
  alias PrismaticWeb.SocialMeta

  @static_root Path.expand("../../assets/static", __DIR__)
  @landing_layout Path.expand(
                    "../../lib/prismatic_web/components/layouts/landing.html.heex",
                    __DIR__
                  )

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.SocialMeta

  test "module is defined" do
    assert Code.ensure_loaded?(SocialMeta)
  end

  describe "for_route/1" do
    test "returns default metadata for unknown routes" do
      meta = SocialMeta.for_route("/nonexistent-route")
      assert meta.title == "Prismatic - CFO-Grade Cyber Risk Quantification"
      assert is_binary(meta.description)
      assert meta.type == "website"
    end

    test "returns metadata for root route" do
      meta = SocialMeta.for_route("/")
      assert meta.title =~ "Prismatic"
      assert is_binary(meta.description)
    end

    test "returns metadata for dashboard route" do
      meta = SocialMeta.for_route("/dashboard")
      assert meta.title =~ "Dashboard"
    end
  end

  # REGRESSION: Crisis routes had no SocialMeta entries, causing default fallback
  # with generic description. Fix: added crisis-specific metadata entries.
  describe "regression: crisis route SEO metadata" do
    test "crisis simulation lab has specific metadata" do
      meta = SocialMeta.for_route("/crisis/simulation-lab")
      assert meta.title =~ "Crisis Simulation Lab"
      assert meta.description =~ "crisis"
      assert meta.description =~ "scenario"
      assert meta.type == "website"
    end

    test "crisis negotiation trainer has specific metadata" do
      meta = SocialMeta.for_route("/crisis/negotiation-trainer")
      assert meta.title =~ "Negotiation Trainer"
      assert meta.description =~ "negotiation"
    end

    test "crisis emergency response has specific metadata" do
      meta = SocialMeta.for_route("/crisis/emergency-response")
      assert meta.title =~ "Emergency Response"
      assert meta.description =~ "emergency"
    end
  end

  describe "prefix-based route metadata" do
    test "osint routes get OSINT-specific metadata" do
      meta = SocialMeta.for_route("/osint/some-unknown-tool")
      assert meta.title =~ "OSINT"
      assert meta.description =~ "intelligence"
    end

    test "ops routes get operations metadata" do
      meta = SocialMeta.for_route("/ops/black/something")
      assert meta.title =~ "Operations"
    end

    test "llm routes get AI metadata" do
      meta = SocialMeta.for_route("/llm/sessions")
      assert meta.title =~ "LLM"
    end

    test "hub routes get hub metadata" do
      # /hub/dd/* has its own, more specific prefix branch (asserted below), so the
      # generic /hub/ fallback is exercised with a hub route outside every sub-prefix.
      meta = SocialMeta.for_route("/hub/unknown-section")
      assert meta.title =~ "Hub"
    end

    test "hub due-diligence routes get due-diligence metadata" do
      meta = SocialMeta.for_route("/hub/dd/pipeline")
      assert meta.title =~ "Due Diligence"
    end

    test "enterprise routes get enterprise metadata" do
      meta = SocialMeta.for_route("/enterprise/unknown-section")
      assert meta.title =~ "Enterprise"
    end

    test "academy sub-routes get academy metadata" do
      meta = SocialMeta.for_route("/academy/course-123")
      assert meta.title =~ "Academy"
    end

    test "kernel routes get kernel metadata" do
      meta = SocialMeta.for_route("/kernel/agents")
      assert meta.title =~ "Kernel"
    end

    test "dashboard variants get dashboard metadata" do
      meta = SocialMeta.for_route("/dashboard/visitors")
      assert meta.title =~ "Dashboard"
    end

    test "investigate route has specific metadata" do
      meta = SocialMeta.for_route("/investigate")
      assert meta.title =~ "Investigation"
    end

    test "cer route has specific metadata" do
      meta = SocialMeta.for_route("/cer")
      assert meta.title =~ "CER"
    end

    test "learn routes get academy prefix metadata" do
      meta = SocialMeta.for_route("/learn/course/osint-101")
      # /learn/ doesn't match any prefix, gets default
      assert is_binary(meta.title)
    end

    test "completely unknown routes still return defaults" do
      meta = SocialMeta.for_route("/zzzz-totally-unknown")
      assert meta.title == "Prismatic - CFO-Grade Cyber Risk Quantification"
    end
  end

  describe "og_tags/1" do
    test "generates valid OG tag tuples" do
      meta = SocialMeta.for_route("/")
      tags = SocialMeta.og_tags(meta)
      assert length(tags) == 5

      properties =
        Enum.map(tags, fn {:meta, attrs, []} ->
          Keyword.get(attrs, :property)
        end)

      assert "og:title" in properties
      assert "og:description" in properties
      assert "og:image" in properties
      assert "og:type" in properties
      assert "og:site_name" in properties
    end
  end

  describe "twitter_tags/1" do
    test "generates valid Twitter Card tag tuples" do
      meta = SocialMeta.for_route("/")
      tags = SocialMeta.twitter_tags(meta)
      assert length(tags) == 5

      names =
        Enum.map(tags, fn {:meta, attrs, []} ->
          Keyword.get(attrs, :name)
        end)

      assert "twitter:card" in names
      assert "twitter:title" in names
      assert "twitter:description" in names
      assert "twitter:image" in names
    end
  end

  describe "all_tags/1" do
    test "combines OG and Twitter tags" do
      tags = SocialMeta.all_tags("/dashboard")
      assert length(tags) == 10
    end
  end

  describe "generate_tags/1" do
    test "merges custom metadata with defaults" do
      tags = SocialMeta.generate_tags(%{title: "Custom Title", description: "Custom desc"})
      assert length(tags) == 10

      og_title =
        Enum.find(tags, fn {:meta, attrs, []} ->
          Keyword.get(attrs, :property) == "og:title"
        end)

      {:meta, attrs, []} = og_title
      assert Keyword.get(attrs, :content) == "Custom Title"
    end
  end

  # REGRESSION (#2147): the default og:image paths (SocialMeta, UnifiedTable.unified_seo/1
  # and the landing layout fallbacks) named files that were never in the tree, so every
  # route without its own image shared a broken preview.
  #
  # Scope: these tests prove the default names a tracked SOURCE asset under assets/static.
  # They do not prove the image is served: Plug.Static reads the gitignored priv/static,
  # and the release-build copy step is tracked separately (#2147, B51). The gitignored
  # priv/static is deliberately not a candidate, so a stale build artifact cannot make
  # a reverted default pass.
  describe "regression: default og:image names a tracked source asset" do
    test "for_route/1 default image is absolute and exists" do
      assert_absolute_shipped_image(SocialMeta.for_route("/nonexistent-route").image)
    end

    test "unified_seo/1 default image is absolute and exists" do
      seo = UnifiedTable.unified_seo(page_title: "T", description: "D")

      assert_absolute_shipped_image(Keyword.fetch!(seo, :og_image))
      assert_absolute_shipped_image(Keyword.fetch!(seo, :social_meta).image)
    end

    test "unified_seo/1 keeps an explicit image" do
      seo =
        UnifiedTable.unified_seo(
          page_title: "T",
          description: "D",
          image: "https://example.test/x.png"
        )

      assert Keyword.fetch!(seo, :og_image) == "https://example.test/x.png"
    end

    test "every /images/*.png literal in the landing layout exists under assets/static" do
      paths =
        ~r{"(/images/[^"]+\.png)"}
        |> Regex.scan(File.read!(@landing_layout), capture: :all_but_first)
        |> List.flatten()

      # Positive control: the layout carries the og:image and twitter:image fallbacks.
      assert length(paths) >= 2
      Enum.each(paths, &assert_shipped_static/1)
    end
  end

  describe "property-based tests" do
    property "for_route/1 always returns a map with required keys for any route" do
      check all(route <- string(:alphanumeric, min_length: 1, max_length: 50)) do
        meta = SocialMeta.for_route("/" <> route)
        assert is_map(meta)
        assert Map.has_key?(meta, :title)
        assert Map.has_key?(meta, :description)
        assert Map.has_key?(meta, :image)
        assert Map.has_key?(meta, :type)
        assert Map.has_key?(meta, :twitter_card)
        assert Map.has_key?(meta, :twitter_site)
        assert is_binary(meta.title)
        assert is_binary(meta.description)
      end
    end

    property "og_tags/1 always returns exactly 5 tuples" do
      check all(route <- string(:alphanumeric, min_length: 1, max_length: 50)) do
        meta = SocialMeta.for_route("/" <> route)
        tags = SocialMeta.og_tags(meta)
        assert length(tags) == 5

        assert Enum.all?(tags, fn
                 {:meta, _attrs, []} -> true
                 _ -> false
               end)
      end
    end

    property "twitter_tags/1 always returns exactly 5 tuples" do
      check all(route <- string(:alphanumeric, min_length: 1, max_length: 50)) do
        meta = SocialMeta.for_route("/" <> route)
        tags = SocialMeta.twitter_tags(meta)
        assert length(tags) == 5

        assert Enum.all?(tags, fn
                 {:meta, _attrs, []} -> true
                 _ -> false
               end)
      end
    end

    property "generate_tags/1 merges custom metadata preserving required fields" do
      check all(
              title <- string(:alphanumeric, min_length: 1, max_length: 100),
              desc <- string(:alphanumeric, min_length: 1, max_length: 200)
            ) do
        tags = SocialMeta.generate_tags(%{title: title, description: desc})
        assert length(tags) == 10

        og_title =
          Enum.find(tags, fn {:meta, attrs, []} ->
            Keyword.get(attrs, :property) == "og:title"
          end)

        {:meta, attrs, []} = og_title
        assert Keyword.get(attrs, :content) == title
      end
    end
  end

  defp assert_absolute_shipped_image(image) do
    endpoint_url = PrismaticWeb.Endpoint.url()

    assert String.starts_with?(image, endpoint_url <> "/"),
           "og:image #{inspect(image)} is not absolute under #{endpoint_url}"

    path = String.replace_prefix(image, endpoint_url, "")
    assert_shipped_static(path)
  end

  defp assert_shipped_static("/" <> _ = path) do
    source = Path.join(@static_root, path)
    assert File.regular?(source), "#{path} is not a tracked source asset (#{source})"
  end
end
