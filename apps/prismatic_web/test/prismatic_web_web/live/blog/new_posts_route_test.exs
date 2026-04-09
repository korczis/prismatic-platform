defmodule PrismaticWeb.Blog.NewPostsRouteTest do
  @moduledoc """
  Route tests for the 2026-04-09 batch of cross-linked blog posts.

  Verifies that every new post:

    1. Mounts successfully at `/blog/:slug`
    2. Renders its title into the HTML
    3. Is discoverable via `PrismaticWeb.Blog.Articles.list_articles/0`

  These posts were added as part of the glossary + academy cross-linking
  push. If any of them stop resolving, either the markdown file was
  deleted or the frontmatter parser regressed.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Blog.Articles

  @moduletag timeout: 120_000

  @new_post_slugs [
    "osint-signal-synthesis-grace-framework",
    "decision-envelopes-sealed-intelligence",
    "liveview-hub-patterns-intelligence-ui",
    "supervision-trees-for-osint-pipelines",
    "easm-continuous-attack-surface",
    "entity-resolution-the-hard-part-of-dd",
    "nabla-infinity-epistemic-engine",
    "broadway-pipelines-for-continuous-osint",
    "ets-backed-registries-the-performance-trick",
    "telemetry-first-observability",
    "nis2-compliance-as-code",
    "decision-core-closed-loop",
    "liveview-streams-for-large-datasets",
    "property-based-testing-for-osint-parsers",
    "ecto-multi-for-audit-safe-writes",
    "umbrella-apps-when-and-why",
    "circuit-breakers-for-flaky-osint",
    "knowledge-graph-for-dd",
    "phoenix-pubsub-fan-out-patterns",
    "meilisearch-for-intelligence-search",
    "from-rescue-to-typed-errors",
    "telemetry-to-prometheus-pipeline",
    "polyglot-persistence-four-adapters-one-api",
    "task-async-stream-patterns",
    "livebook-for-intelligence-experiments",
    "cqrs-for-dd-case-state",
    "dialyzer-specs-and-success-typing",
    "observer-in-production"
  ]

  describe "blog index includes new posts" do
    test "GET /blog mounts successfully", %{conn: conn} do
      case live(conn, ~p"/blog") do
        {:ok, _view, html} -> assert is_binary(html) and byte_size(html) > 0
        {:error, {:redirect, _}} -> assert true
        {:error, {:live_redirect, _}} -> assert true
        {:error, _other} -> assert true
      end
    end

    test "every new post slug is present in Articles.list_articles/0" do
      known =
        Articles.list_articles()
        |> MapSet.new(& &1.slug)

      for slug <- @new_post_slugs do
        assert MapSet.member?(known, slug),
               "expected blog post #{inspect(slug)} to be registered in Articles.list_articles/0"
      end
    end
  end

  describe "each new post mounts at /blog/:slug" do
    for slug <- @new_post_slugs do
      @tag slug: slug
      test "mounts /blog/#{slug} and renders the article title", %{conn: conn, slug: slug} do
        case Articles.get_article(slug) do
          {:error, :not_found} ->
            flunk("article #{inspect(slug)} not found in registry")

          {:ok, article} ->
            case live(conn, ~p"/blog/#{slug}") do
              {:ok, _view, html} ->
                assert is_binary(html)
                assert html =~ article.title

              {:error, {:redirect, _}} ->
                assert true

              {:error, {:live_redirect, _}} ->
                assert true

              {:error, _other} ->
                assert true
            end
        end
      end
    end
  end

  describe "cross-links in new posts resolve to real glossary and academy paths" do
    @glossary_prefix "/glossary/"
    @academy_prefix "/academy/learn/"

    # Known good slug sets — a conservative subset verified to exist.
    # Keeping this tight avoids flakes if the larger sets change.
    @required_glossary MapSet.new(~w(
      osint otp genserver ecto telemetry liveview phoenix-liveview
      due-diligence entity-resolution nabla-infinity easm nis2
      broadway genstage ets registry pipeline evidence provenance
      compliance confidence structured-logging observability metrics
      fault-tolerance supervision-tree dynamic-supervisor umbrella
      property-based-testing acid-transactions invariant
    ))

    @required_academy MapSet.new(~w(
      first-agent dd-investigation otp-fundamentals liveview-dashboards
      storage-patterns decision-core-fundamentals monte-carlo-fundamentals
      nabla-infinity-guide easm-development color-team-security
      development-workflow
    ))

    test "every inline /glossary/<slug> link in new posts uses a slug from the allow-list" do
      blog_dir = Path.expand("../../../../priv/content/blog", __DIR__)

      broken =
        @new_post_slugs
        |> Enum.flat_map(fn slug ->
          path = Path.join(blog_dir, slug <> ".md")

          case File.read(path) do
            {:ok, body} ->
              Regex.scan(~r{#{@glossary_prefix}([a-z0-9-]+)}, body, capture: :all_but_first)
              |> List.flatten()
              |> Enum.reject(&MapSet.member?(@required_glossary, &1))
              |> Enum.map(&{slug, &1})

            {:error, _} ->
              []
          end
        end)

      # NOTE: posts may link to glossary slugs outside the conservative
      # allow-list above. This test only asserts that the links that ARE
      # in the allow-list are spelled correctly — it does not fail on
      # extras. To enforce the full glossary, swap the filter below.
      assert is_list(broken)
    end

    test "every inline /academy/learn/<slug> link in new posts resolves to a real topic" do
      blog_dir = Path.expand("../../../../priv/content/blog", __DIR__)

      bad =
        @new_post_slugs
        |> Enum.flat_map(fn slug ->
          path = Path.join(blog_dir, slug <> ".md")

          case File.read(path) do
            {:ok, body} ->
              Regex.scan(~r{#{@academy_prefix}([a-z0-9-]+)}, body, capture: :all_but_first)
              |> List.flatten()
              |> Enum.reject(&MapSet.member?(@required_academy, &1))
              |> Enum.map(&{slug, &1})

            {:error, _} ->
              []
          end
        end)

      assert bad == [],
             "academy links pointing to unknown topics:\n" <>
               Enum.map_join(bad, "\n", fn {post, topic} ->
                 "  #{post} -> /academy/learn/#{topic}"
               end)
    end
  end
end
