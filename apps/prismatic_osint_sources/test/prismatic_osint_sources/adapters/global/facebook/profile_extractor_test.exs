defmodule PrismaticOsintSources.Adapters.Global.Facebook.ProfileExtractorTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.Facebook.ProfileExtractor

  doctest ProfileExtractor

  @fixtures Path.join(__DIR__, "fixtures")

  defp fixture(name), do: File.read!(Path.join(@fixtures, name))

  defp profile_html(body, title \\ "Alex Example | Facebook") do
    """
    <html><head><title>#{title}</title></head>
    <body><div role="main"><h1>Alex Example</h1>#{body}</div></body></html>
    """
  end

  describe "extract_from_html/2 on a public profile" do
    setup do
      {:ok, profile} =
        ProfileExtractor.extract_from_html(fixture("public_profile.html"),
          url: "https://www.facebook.com/alex.example.fixture"
        )

      %{profile: profile}
    end

    test "name comes from the profile heading, not a concatenation with <title>", %{
      profile: profile
    } do
      assert profile.name == "Alex Example"
      assert profile.profile_url == "https://www.facebook.com/alex.example.fixture"
    end

    test "reads the Intro card facts that :has-text() selectors never matched", %{
      profile: profile
    } do
      assert profile.bio == "Synthetic fixture persona. Coffee, maps and open data."
      assert profile.location == "Prague, Czech Republic"
      assert profile.hometown == "Brno, Czech Republic"
      assert profile.work == "Acme Fixture s.r.o."
      assert profile.education == "Example University"
    end

    test "parses the suffixed follower count and ignores counts inside posts", %{
      profile: profile
    } do
      assert profile.followers_count == 1200
      assert profile.likes_count == nil
    end

    test "has no invented headline", %{profile: profile} do
      assert profile.headline == nil
    end
  end

  describe "extract_from_html/2 on a Czech public page behind a login overlay" do
    setup do
      assert {:ok, profile} = ProfileExtractor.extract_from_html(fixture("public_page_cs.html"))
      %{profile: profile}
    end

    test "login overlay does not hide a page that has a profile heading", %{profile: profile} do
      assert profile.name == "Příkladová Kavárna Fixture"
    end

    test "parses Czech counts with tis. suffix and non-breaking-space grouping", %{
      profile: profile
    } do
      assert profile.likes_count == 1200
      assert profile.followers_count == 12_345
    end

    test "headline is the page category and bio comes from the Úvod card", %{profile: profile} do
      assert profile.headline == "Kavárna"
      assert profile.bio == "Fiktivní kavárna pro testovací data."
    end
  end

  describe "extract_from_html/2 on pages that are not profiles" do
    test "login wall is an error, not a profile named 'Log into Facebook'" do
      assert {:error, :login_wall} =
               ProfileExtractor.extract_from_html(fixture("login_wall.html"))
    end

    test "bare login form without a profile heading is a login wall" do
      assert {:error, :login_wall} =
               ProfileExtractor.extract_from_html(fixture("login_form_only.html"))
    end

    test "security checkpoint is an error even when a heading is present" do
      assert {:error, :checkpoint} =
               ProfileExtractor.extract_from_html(fixture("checkpoint.html"))
    end

    test "content-unavailable page is an error" do
      assert {:error, :content_unavailable} =
               ProfileExtractor.extract_from_html(fixture("content_unavailable.html"))
    end

    test "a login title behind the site suffix is a login wall (#2086 7h)" do
      # main read "Log in to Facebook | Facebook" as :no_profile_markers
      assert {:error, :login_wall} =
               ProfileExtractor.extract_from_html(fixture("login_wall_suffixed_title.html"))

      assert {:error, :login_wall} =
               ProfileExtractor.extract_posts_from_html(fixture("login_wall_suffixed_title.html"))
    end

    test "page with no profile marker is an error" do
      assert {:error, :no_profile_markers} =
               ProfileExtractor.extract_from_html(fixture("no_profile_markers.html"))
    end

    test "empty HTML is an error" do
      assert {:error, :empty_html} = ProfileExtractor.extract_from_html("")
    end
  end

  describe "extract_from_html/2 count edge cases" do
    test "a preceding year does not merge into the follower count" do
      html = profile_html("<span>Joined 2023</span> <span>13,456 followers</span>")
      assert {:ok, %{followers_count: 13_456}} = ProfileExtractor.extract_from_html(html)
    end

    test "unparseable count is nil, never a guess" do
      html = profile_html("<span>1.5 followers</span>")
      assert {:ok, %{followers_count: nil}} = ProfileExtractor.extract_from_html(html)
    end

    test "fact-prefixed text outside the Intro card is never a profile fact" do
      # a business page: a price, a menu line and a post preview all open with
      # a fact prefix, and none of them is a hometown, a school or a place
      html =
        profile_html("""
        <span>From 120 Kč</span> <li>From our menu: soup of the day</li>
        <span>Studies at night are open again</span> <span>Lives in a tent, apparently</span>
        """)

      assert {:ok, profile} = ProfileExtractor.extract_from_html(html)
      assert profile.hometown == nil
      assert profile.education == nil
      assert profile.location == nil
    end

    test "ASCII-space digit groups are ambiguous: nil, never merged or truncated (#2086 7g)" do
      # main merged "Posts 7" and "120 followers" into 7120
      html = profile_html("<span>Posts 7 120 followers</span>")
      assert {:ok, %{followers_count: nil}} = ProfileExtractor.extract_from_html(html)
    end

    test "non-breaking-space digit groups still parse (positive control for 7g)" do
      html = profile_html("<span>12\u00A0345 followers</span>")
      assert {:ok, %{followers_count: 12_345}} = ProfileExtractor.extract_from_html(html)
    end

    test "og:title is the name fallback when there is no heading" do
      html = """
      <html><head><title>Facebook</title>
      <meta property="og:title" content="Casey Fixture"></head><body></body></html>
      """

      assert {:ok, %{name: "Casey Fixture"}} = ProfileExtractor.extract_from_html(html)
    end
  end

  describe "parse_count/1" do
    test "handles suffixes, decimals and thousands separators" do
      assert ProfileExtractor.parse_count("12") == 12
      assert ProfileExtractor.parse_count("1,234") == 1234
      assert ProfileExtractor.parse_count("1.234.567") == 1_234_567
      assert ProfileExtractor.parse_count("12 345") == 12_345
      assert ProfileExtractor.parse_count("1.2K") == 1200
      assert ProfileExtractor.parse_count("1.3k") == 1300
      assert ProfileExtractor.parse_count("3M") == 3_000_000
      assert ProfileExtractor.parse_count("2.5B") == 2_500_000_000
      assert ProfileExtractor.parse_count("1,2 tis.") == 1200
      assert ProfileExtractor.parse_count("4 mil.") == 4_000_000
    end

    test "returns nil for anything ambiguous or non-numeric" do
      assert ProfileExtractor.parse_count(nil) == nil
      assert ProfileExtractor.parse_count("") == nil
      assert ProfileExtractor.parse_count("n/a") == nil
      assert ProfileExtractor.parse_count("1.5") == nil
      assert ProfileExtractor.parse_count("1,23") == nil
      assert ProfileExtractor.parse_count("12X") == nil
    end

    test "ASCII-space grouping is ambiguous and yields nil (#2086 7g)" do
      assert ProfileExtractor.parse_count("1 234") == nil
      assert ProfileExtractor.parse_count("7 120") == nil
      assert ProfileExtractor.parse_count("1 234 567") == nil
      assert ProfileExtractor.parse_count("1 234K") == nil
      # non-breaking spaces (U+00A0, U+202F) are Facebook's grouping and still parse
      assert ProfileExtractor.parse_count("1\u00A0234") == 1_234
      assert ProfileExtractor.parse_count("1\u202F234\u202F567") == 1_234_567
      # a space between the number and its suffix is not grouping
      assert ProfileExtractor.parse_count("4 mil.") == 4_000_000
      assert ProfileExtractor.parse_count("1,2 tis.") == 1_200
    end

    test "resolves ',' vs '.' before a suffix deterministically" do
      assert ProfileExtractor.parse_count("1.2K") == 1_200
      assert ProfileExtractor.parse_count("1,2K") == 1_200
      assert ProfileExtractor.parse_count("1,25K") == 1_250
      # ',' followed by exactly three digits groups thousands
      assert ProfileExtractor.parse_count("1,234K") == 1_234_000
      assert ProfileExtractor.parse_count("12,345M") == 12_345_000_000
      # '.' before a suffix is always a decimal point
      assert ProfileExtractor.parse_count("1.234K") == 1_234
      assert ProfileExtractor.parse_count("3M") == 3_000_000
      assert ProfileExtractor.parse_count("12") == 12
    end

    test "multiple separators are thousands groups without a suffix, ambiguous with one" do
      assert ProfileExtractor.parse_count("1.234.567") == 1_234_567
      assert ProfileExtractor.parse_count("1,234,567") == 1_234_567
      assert ProfileExtractor.parse_count("1.234.567K") == nil
      assert ProfileExtractor.parse_count("1,234,567M") == nil
    end

    test "scales decimals with exact integer rounding" do
      assert ProfileExtractor.parse_count("1.15K") == 1_150
      assert ProfileExtractor.parse_count("2.5B") == 2_500_000_000
      assert ProfileExtractor.parse_count("1.0005K") == 1_001
      assert ProfileExtractor.parse_count("0.1M") == 100_000
    end

    test "garbage and non-ASCII digits yield nil instead of raising" do
      for input <- ["garbage", "K", "1..2K", "1.K", ".5K", "1.2.K", "abcK", "--3M"] do
        assert ProfileExtractor.parse_count(input) == nil, "expected nil for #{inspect(input)}"
      end

      # Unicode-mode \d matches Arabic-Indic digits; they must not crash parsing.
      assert ProfileExtractor.parse_count("١٢") == nil
      assert ProfileExtractor.parse_count("١٫٢K") == nil
      assert ProfileExtractor.parse_count("١,٢K") == nil
    end
  end

  describe "extract_from_html/2 Intro card (#2086 7e, 7f)" do
    test "a bio opening with a fact prefix is the bio, not a hometown" do
      assert {:ok, profile} = ProfileExtractor.extract_from_html(fixture("intro_from_bio.html"))

      assert profile.hometown == nil
      assert profile.bio == "From Prague with love"
      assert profile.location == "Brno, Czech Republic"
    end

    test "unlinked list facts and linked facts with trailing detail are kept" do
      assert {:ok, profile} =
               ProfileExtractor.extract_from_html(fixture("intro_unlinked_facts.html"))

      assert profile.bio == "From Prague with love"
      assert profile.hometown == "Ostrava"
      assert profile.education == "Gymnázium Fixture"
      assert profile.work == "Acme Fixture s.r.o. in Prague"
    end

    test "category, contact and count lines before the bio are never the bio" do
      assert {:ok, profile} =
               ProfileExtractor.extract_from_html(fixture("intro_category_contact.html"))

      assert profile.bio == "Fiktivní restaurace pro testovací data."
      assert profile.headline == "Restaurace"
      assert profile.location == "Praha"
    end

    test "an Intro card with only a category line has no bio" do
      html =
        profile_html("""
        <div><h2><span>Intro</span></h2><span dir="auto">Page · Coffee shop</span></div>
        """)

      assert {:ok, %{bio: nil, headline: "Coffee shop"}} =
               ProfileExtractor.extract_from_html(html)
    end
  end

  describe "extract_posts_from_html/1 post units (#2086 7a-7c)" do
    test "article units that yield nothing are unparsed, not an empty feed" do
      # main returned {:ok, []} because a feed container was present
      assert {:error, {:no_posts, :unparsed_articles}} =
               ProfileExtractor.extract_posts_from_html(fixture("feed_unparsed_articles.html"))
    end

    test "readable posts are returned when other units are unreadable" do
      html = """
      <html><head><title>Alex Example | Facebook</title></head><body><div role="feed">
      <div role="article"><h3>Alex Example</h3><div dir="auto">Readable post.</div></div>
      <div role="article"><img src="https://scontent.example/x.jpg" alt=""></div>
      </div></body></html>
      """

      assert {:ok, [%{content: "Readable post."}]} =
               ProfileExtractor.extract_posts_from_html(html)
    end

    test "a userContentWrapper inside an article is that post, not a second post" do
      html = fixture("nested_user_content_wrapper.html")
      assert {:ok, [post]} = ProfileExtractor.extract_posts_from_html(html)

      assert post.author_name == "Alex Example"
      assert post.content == "One post rendered inside a legacy content wrapper."
    end

    test "identical sibling posts are both kept" do
      assert {:ok, [first, second]} =
               ProfileExtractor.extract_posts_from_html(fixture("identical_posts.html"))

      assert first == second
      assert first.content == "Good morning!"
    end

    test "a top-level post equal to a nested comment elsewhere is still a post" do
      assert {:ok, [first, second]} =
               ProfileExtractor.extract_posts_from_html(
                 fixture("top_level_equals_nested_comment.html")
               )

      assert first.author_name == "Alex Example"
      assert first.content == "A post with one comment."
      assert second.author_name == "Blake Fixture"
      assert second.content == "Same words."
    end
  end

  describe "extract_posts_from_html/1" do
    setup do
      assert {:ok, posts} = ProfileExtractor.extract_posts_from_html(fixture("feed.html"))
      %{posts: posts}
    end

    test "returns only top-level posts, not nested comments", %{posts: posts} do
      assert length(posts) == 2
      refute Enum.any?(posts, &String.contains?(&1.content, "nested comment"))
      refute Enum.any?(posts, &(&1.author_name == "Blake Fixture"))
    end

    test "author, URLs and content come from the post, without duplication", %{posts: posts} do
      [first, second] = posts

      assert first.author_name == "Alex Example"
      assert first.author_url == "https://www.facebook.com/alex.example.fixture"

      assert first.post_url ==
               "https://www.facebook.com/alex.example.fixture/posts/pfbid0Fixture1"

      assert first.content == "Synthetic post about open data meetups."

      assert second.content == "Second synthetic post.\nWith a second paragraph."
    end

    test "reaction counts are parsed from aria-labels", %{posts: [first, _second]} do
      assert first.reaction_counts == %{"like" => 1234, "love" => 56, "total" => 1300}
    end

    test "unparseable reactions are omitted, never fabricated", %{posts: [_first, second]} do
      assert second.reaction_counts == %{}
    end

    test "total reactions fall back to visible text" do
      html = """
      <html><head><title>Alex Example | Facebook</title></head><body><div role="feed">
      <div role="article"><h3>Alex Example</h3><div dir="auto">Post.</div>
      <span>All reactions:</span> <span>2,5 tis.</span></div></div></body></html>
      """

      assert {:ok, [post]} = ProfileExtractor.extract_posts_from_html(html)
      assert post.reaction_counts == %{"total" => 2500}
    end

    test "unknown author is nil, not a placeholder name" do
      html = """
      <html><head><title>Alex Example | Facebook</title></head><body><div role="feed">
      <div role="article"><div dir="auto">Anonymous text.</div></div></div></body></html>
      """

      assert {:ok, [%{author_name: nil, content: "Anonymous text."}]} =
               ProfileExtractor.extract_posts_from_html(html)
    end

    test "login wall is an error, not an empty feed" do
      assert {:error, :login_wall} =
               ProfileExtractor.extract_posts_from_html(fixture("login_wall.html"))
    end

    test "empty feed container is a genuine empty result" do
      assert {:ok, []} = ProfileExtractor.extract_posts_from_html(fixture("empty_feed.html"))
    end

    test "no feed container and no articles means the markup changed" do
      assert {:error, {:no_posts, :markup_changed}} =
               ProfileExtractor.extract_posts_from_html(fixture("no_feed.html"))
    end
  end
end
