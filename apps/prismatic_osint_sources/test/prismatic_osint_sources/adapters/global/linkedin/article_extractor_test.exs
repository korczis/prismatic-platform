defmodule PrismaticOsintSources.Adapters.Global.LinkedIn.ArticleExtractorTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.LinkedIn.ArticleExtractor

  @fixtures Path.join(__DIR__, "fixtures")
  @url "https://www.linkedin.com/pulse/registries-do-not-lie-jana-novakova-abc1?trk=feed"

  setup_all do
    %{
      article: File.read!(Path.join(@fixtures, "sample_article.html")),
      list: File.read!(Path.join(@fixtures, "sample_article_list.html"))
    }
  end

  describe "extract_article/2 on the logged-in reader markup" do
    test "header fields", %{article: html} do
      assert {:ok, a} = ArticleExtractor.extract_article(html, @url)

      assert a.url == "https://www.linkedin.com/pulse/registries-do-not-lie-jana-novakova-abc1/"
      assert a.title == "Registries do not lie, parsers do"
      assert a.subtitle == "What twenty years of company registers taught us"
      assert a.published_on == ~D[2024-03-03]
      assert a.published_text == "March 3, 2024"
    end

    test "author comes from the author block, badge text excluded", %{article: html} do
      {:ok, a} = ArticleExtractor.extract_article(html, @url)

      assert a.author == %{
               name: "Jana Nováková",
               headline: "Head of Due Diligence, Example a.s.",
               profile_url: "https://www.linkedin.com/in/jana-novakova-osint/"
             }
    end

    test "body text keeps block structure and drops scripts and embeds", %{article: html} do
      {:ok, a} = ArticleExtractor.extract_article(html, @url)

      assert String.split(a.body_text, "\n\n") == [
               "Most bad findings start as a parser that returned nothing.",
               "When a source changes its schema, an adapter that swallows the error reports a clean result.",
               "That is the silent false negative, and it is the worst answer a screening tool can give.",
               "We check every empty result against a positive control.",
               "That is the silent false negative, and it is the worst answer a screening tool can give.",
               "- Fail loudly on parse errors.",
               "- Keep the raw response.",
               "- Hash the evidence.",
               "- Record when it was fetched.",
               "Read more on the follow-up."
             ]

      refute a.body_text =~ "tracking"
    end

    test "a paragraph repeated as a pull quote is kept both times", %{article: html} do
      # The pull quote duplicates a paragraph verbatim; comparing nodes by value
      # would drop one of them.
      {:ok, a} = ArticleExtractor.extract_article(html, @url)

      quote =
        "That is the silent false negative, and it is the worst answer a screening tool can give."

      assert a.body_text |> String.split("\n\n") |> Enum.count(&(&1 == quote)) == 2
    end

    test "word count, links and raw body html", %{article: html} do
      {:ok, a} = ArticleExtractor.extract_article(html, @url)

      assert a.word_count == a.body_text |> String.split(~r/\s+/u, trim: true) |> length()

      assert a.links == [
               "https://example.com/positive-control",
               "https://www.linkedin.com/pulse/another-article-jana-novakova/"
             ]

      assert a.body_html =~ "<strong>schema</strong>"

      assert a.link_anchors == [
               %{text: "positive control", url: "https://example.com/positive-control"},
               %{
                 text: "the follow-up",
                 url: "https://www.linkedin.com/pulse/another-article-jana-novakova/"
               }
             ]
    end
  end

  describe "extract_article/2 fallbacks and refusals" do
    test "public markup: JSON-LD and og: meta" do
      html = """
      <html><head>
        <link rel="canonical" href="https://www.linkedin.com/pulse/public-piece-someone/">
        <meta property="og:title" content="Public piece">
        <script type="application/ld+json">
          {"@context":"https://schema.org","@type":"Article","headline":"Public piece",
           "datePublished":"2023-11-05T08:00:00.000+00:00",
           "author":{"@type":"Person","name":"Some One","url":"https://cz.linkedin.com/in/some-one"}}
        </script>
      </head><body><div class="reader-article-content"><p>Body text here.</p></div></body></html>
      """

      assert {:ok, a} = ArticleExtractor.extract_article(html, "https://x/pulse/ignored")
      assert a.url == "https://www.linkedin.com/pulse/public-piece-someone/"
      assert a.title == "Public piece"
      assert a.published_on == ~D[2023-11-05]
      assert a.author.name == "Some One"
      assert a.author.profile_url == "https://www.linkedin.com/in/some-one/"
      assert a.body_text == "Body text here."
    end

    test "a login wall is not an article" do
      html = ~s(<html><body><h1>Sign in</h1><form><input name="session_key"></form></body></html>)
      assert {:error, :not_an_article} = ArticleExtractor.extract_article(html, @url)
    end

    test "an article page whose body markup changed is not an article" do
      html =
        ~s(<html><body><h1 class="reader-article-header__title">T</h1><div class="new-body"><p>x</p></div></body></html>)

      assert {:error, :not_an_article} = ArticleExtractor.extract_article(html, @url)
    end

    test "empty input" do
      assert {:error, :empty_html} = ArticleExtractor.extract_article("", @url)
    end
  end

  describe "extract_article_list/1" do
    test "cards with title, snippet, read time; URLs normalized and deduplicated", %{list: html} do
      assert {:ok, items} = ArticleExtractor.extract_article_list(html)

      assert items == [
               %{
                 url: "https://www.linkedin.com/pulse/registries-do-not-lie-jana-novakova-abc1/",
                 title: "Registries do not lie, parsers do",
                 snippet: "Most bad findings start as a parser that returned nothing.",
                 read_time: "4 min read"
               },
               %{
                 url: "https://www.linkedin.com/pulse/second-piece-jana-novakova/",
                 title: "A second piece",
                 snippet: nil,
                 read_time: "12 min read"
               }
             ]
    end

    test "article links without recognizable cards are an error, not an empty list" do
      html = ~s(<html><body><div class="new-card"><a href="/pulse/x/">x</a></div></body></html>)

      assert {:error, {:no_article_items, :markup_changed}} =
               ArticleExtractor.extract_article_list(html)
    end

    test "a page with no article links at all is an error too" do
      assert {:error, {:no_article_items, :no_article_links}} =
               ArticleExtractor.extract_article_list("<html><body>nothing</body></html>")
    end
  end

  describe "helpers" do
    test "normalize_article_url/1" do
      assert ArticleExtractor.normalize_article_url("https://cz.linkedin.com/pulse/a-b?x=1#y") ==
               "https://www.linkedin.com/pulse/a-b/"

      assert ArticleExtractor.normalize_article_url("https://www.linkedin.com/in/x/") ==
               "https://www.linkedin.com/in/x/"
    end

    test "parse_date/1" do
      assert ArticleExtractor.parse_date("February 10, 2020") == ~D[2020-02-10]
      assert ArticleExtractor.parse_date("Published Sep 5, 2026") == ~D[2026-09-05]
      assert ArticleExtractor.parse_date("February 30, 2020") == nil
      assert ArticleExtractor.parse_date("yesterday") == nil
      assert ArticleExtractor.parse_date(nil) == nil
    end
  end
end
