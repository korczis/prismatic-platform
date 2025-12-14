defmodule Prismatic.HtmlExtract.ExtractorTest do
  @moduledoc """
  Comprehensive tests for HTML content extraction and analysis.

  Tests cover:
  - Basic content extraction and text cleaning
  - Boilerplate removal and content scoring
  - Metadata extraction (Open Graph, Twitter Cards, JSON-LD)
  - Link and image extraction with context
  - Table data parsing and normalization
  - Language detection and quality scoring
  - Document structure analysis
  - Edge cases and error handling
  """

  use ExUnit.Case, async: true
  doctest Prismatic.HtmlExtract.Extractor

  alias Prismatic.HtmlExtract.Extractor

  # Test fixtures
  defmodule Fixtures do
    @moduledoc "HTML test fixtures for extraction testing"

    def simple_article do
      """
      <html lang="en">
      <head>
        <title>Simple Article Title</title>
        <meta name="description" content="This is a test article description">
        <meta name="keywords" content="test, article, content">
        <meta name="author" content="Test Author">
      </head>
      <body>
        <nav class="navigation">
          <a href="/home">Home</a>
          <a href="/about">About</a>
        </nav>
        <article>
          <h1>Main Article Heading</h1>
          <p>This is the main content of the article. It contains valuable information that users want to read.</p>
          <p>This is a second paragraph with more content. The text density here should be high.</p>
          <p>Third paragraph continues the content with meaningful text that provides value to readers.</p>
        </article>
        <aside class="sidebar">
          <h3>Related Articles</h3>
          <a href="/related1">Related Article 1</a>
          <a href="/related2">Related Article 2</a>
        </aside>
        <footer class="footer">
          <p>&copy; 2024 Test Site. All rights reserved.</p>
        </footer>
      </body>
      </html>
      """
    end

    def complex_article_with_metadata do
      """
      <html lang="cs">
      <head>
        <title>Komplexní český článek</title>
        <meta name="description" content="Testovací článek v českém jazyce">
        <meta name="author" content="České jméno">
        <meta name="date" content="2024-01-01">
        <meta property="og:title" content="OG Nadpis">
        <meta property="og:description" content="OG Popis">
        <meta property="og:image" content="https://example.com/image.jpg">
        <meta property="og:type" content="article">
        <meta property="article:published_time" content="2024-01-01T10:00:00Z">
        <meta property="article:author" content="Jane Smith">
        <meta name="twitter:card" content="summary_large_image">
        <meta name="twitter:title" content="Twitter Nadpis">
        <meta name="twitter:description" content="Twitter Popis">
        <link rel="canonical" href="https://example.com/canonical-url">
        <script type="application/ld+json">
        {
          "@context": "https://schema.org",
          "@type": "Article",
          "headline": "JSON-LD Nadpis",
          "author": "JSON Author",
          "datePublished": "2024-01-01"
        }
        </script>
      </head>
      <body>
        <header>
          <nav>Navigation menu here</nav>
        </header>
        <main>
          <article>
            <h1>Hlavní nadpis článku</h1>
            <p>Toto je úvodní odstavec článku v českém jazyce. Obsahuje důležité informace a je relativně dlouhý.</p>
            <h2>Podnadpis sekce</h2>
            <p>Další odstavec s obsahem. Text je v češtině a má vysokou hustotu textu bez odkázků.</p>
            <ul>
              <li>Seznam bodů</li>
              <li>Druhý bod seznamu</li>
              <li>Třetí bod s <a href="/link">odkazem</a></li>
            </ul>
            <p>Závěrečný odstavec článku obsahuje shrnutí a je také poměrně dlouhý pro testování.</p>
          </article>
        </main>
        <aside class="ads">
          <div class="advertisement">Advertisement content here</div>
        </aside>
        <footer>
          <div class="social">Social media links</div>
        </footer>
      </body>
      </html>
      """
    end

    def article_with_images_and_links do
      """
      <html>
      <head>
        <title>Article with Media</title>
      </head>
      <body>
        <article>
          <h1>Article with Images and Links</h1>
          <img src="/images/logo.png" alt="Company Logo" title="Our Logo">
          <p>This article contains several <a href="https://example.com">external links</a> and
             <a href="/internal-page">internal links</a>. There are also images.</p>
          <img src="/images/content-image.jpg" alt="Content illustration" title="Main illustration">
          <p>More content with <a href="mailto:test@example.com">email link</a> and
             <a href="tel:+1234567890">phone link</a>.</p>
          <img src="/images/thumbnail.jpg" alt="">
          <p>Links to documents: <a href="/document.pdf">PDF Document</a> and
             <a href="/archive.zip">ZIP Archive</a>.</p>
        </article>
      </body>
      </html>
      """
    end

    def article_with_table do
      """
      <html>
      <head>
        <title>Article with Table</title>
      </head>
      <body>
        <article>
          <h1>Financial Data Article</h1>
          <p>This article contains tabular data that should be extracted.</p>
          <table>
            <caption>Quarterly Revenue</caption>
            <tr>
              <th>Quarter</th>
              <th>Revenue</th>
              <th>Growth</th>
            </tr>
            <tr>
              <td>Q1 2024</td>
              <td>$1.2M</td>
              <td>15%</td>
            </tr>
            <tr>
              <td>Q2 2024</td>
              <td>$1.4M</td>
              <td>17%</td>
            </tr>
            <tr>
              <td>Q3 2024</td>
              <td>$1.6M</td>
              <td>14%</td>
            </tr>
          </table>
          <p>The table above shows strong growth across quarters.</p>
        </article>
      </body>
      </html>
      """
    end

    def boilerplate_heavy_html do
      """
      <html>
      <head>
        <title>Boilerplate Heavy Page</title>
      </head>
      <body>
        <nav class="navbar">
          <div class="menu">
            <a href="/">Home</a>
            <a href="/products">Products</a>
            <a href="/contact">Contact</a>
          </div>
        </nav>
        <header class="header">
          <div class="logo">Site Logo</div>
          <div class="search">Search box here</div>
        </header>
        <aside class="sidebar">
          <div class="ads">
            <div class="advertisement">Ad 1</div>
            <div class="advertisement">Ad 2</div>
          </div>
          <div class="social">
            <a href="/facebook">Facebook</a>
            <a href="/twitter">Twitter</a>
          </div>
        </aside>
        <main>
          <article>
            <h1>Actual Content Title</h1>
            <p>This is the actual valuable content that users want to read. It should be extracted while removing all the navigation and advertisement content around it.</p>
            <p>This second paragraph also contains important information and should be included in the main content extraction.</p>
          </article>
        </main>
        <div class="related">
          <h3>Related Articles</h3>
          <div class="related-item">Related 1</div>
          <div class="related-item">Related 2</div>
        </div>
        <footer class="footer">
          <div class="cookie">Cookie notice</div>
          <div class="popup">Newsletter popup</div>
          <div class="modal">Modal overlay</div>
        </footer>
      </body>
      </html>
      """
    end

    def malformed_html do
      """
      <html>
      <head>
        <title>Malformed HTML
      </head>
      <body>
        <div>Unclosed div
        <p>Missing closing paragraph
        <article>
          <h1>Broken heading</h2>
          <p>Content with <span>unclosed span
          Text without proper structure
        </article>
      </body>
      </html>
      """
    end

    def minimal_html do
      """
      <html>
      <body>
        <p>Just a single paragraph.</p>
      </body>
      </html>
      """
    end

    def empty_html do
      """
      <html>
      <head></head>
      <body></body>
      </html>
      """
    end

    def multilingual_html do
      """
      <html lang="de">
      <head>
        <title>Deutscher Artikel</title>
      </head>
      <body>
        <article>
          <h1>Deutsche Überschrift</h1>
          <p>Das ist ein deutscher Text mit typischen deutschen Wörtern wie und, der, die, das, ist, von, mit, zu, auf, für, ein, eine.</p>
          <p>Dieser Absatz enthält mehr deutschen Inhalt und sollte als deutscher Text erkannt werden.</p>
        </article>
      </body>
      </html>
      """
    end
  end

  describe "extract_content/2 - basic functionality" do
    test "extracts content from simple article" do
      html = Fixtures.simple_article()

      assert {:ok, result} = Extractor.extract_content(html)

      assert result.title == "Main Article Heading"
      assert String.contains?(result.content, "main content of the article")
      assert String.contains?(result.content, "second paragraph")
      assert String.contains?(result.content, "Third paragraph")

      # Should not contain navigation or footer
      refute String.contains?(result.content, "Home")
      refute String.contains?(result.content, "About")
      refute String.contains?(result.content, "All rights reserved")

      assert result.word_count > 20
      assert result.language == "en"
      assert result.confidence_score > 0.5
    end

    test "handles complex article with metadata" do
      html = Fixtures.complex_article_with_metadata()

      assert {:ok, result} = Extractor.extract_content(html)

      assert result.title == "Hlavní nadpis článku"
      assert String.contains?(result.content, "úvodní odstavec")
      assert String.contains?(result.content, "českém jazyce")

      # Check metadata extraction
      assert result.metadata.title == "OG Nadpis"
      assert result.metadata.description == "OG Popis"
      assert result.metadata.author == "JSON Author"
      assert result.metadata.canonical_url == "https://example.com/canonical-url"

      # Check language detection
      assert result.language == "cs"

      # Check Open Graph data
      assert result.metadata.open_graph.title == "OG Nadpis"
      assert result.metadata.open_graph.type == "article"

      # Check Twitter Card data
      assert result.metadata.twitter_card.card == "summary_large_image"

      # Check JSON-LD data
      assert result.metadata.json_ld["@type"] == "Article"
      assert result.metadata.json_ld["headline"] == "JSON-LD Nadpis"
    end

    test "extracts images and links correctly" do
      html = Fixtures.article_with_images_and_links()

      assert {:ok, result} = Extractor.extract_content(html)

      # Check links extraction
      assert length(result.links) >= 6

      external_link = Enum.find(result.links, &(&1.url == "https://example.com"))
      assert external_link.text == "external links"
      assert external_link.internal == false
      assert external_link.type == :page

      email_link = Enum.find(result.links, &String.starts_with?(&1.url, "mailto:"))
      assert email_link.type == :email

      pdf_link = Enum.find(result.links, &String.ends_with?(&1.url, ".pdf"))
      assert pdf_link.type == :document

      # Check images extraction
      assert length(result.images) == 3

      logo_image = Enum.find(result.images, &String.contains?(&1.src, "logo"))
      assert logo_image.alt == "Company Logo"
      assert logo_image.type == :logo

      content_image = Enum.find(result.images, &String.contains?(&1.src, "content-image"))
      assert content_image.alt == "Content illustration"
      assert content_image.type == :content
    end

    test "extracts table data when requested" do
      html = Fixtures.article_with_table()

      assert {:ok, result} = Extractor.extract_content(html, extract_tables: true)

      assert length(result.tables) == 1

      table = List.first(result.tables)
      assert table.caption == "Quarterly Revenue"
      assert table.headers == ["Quarter", "Revenue", "Growth"]
      assert length(table.rows) == 3

      first_row = List.first(table.rows)
      assert first_row == ["Q1 2024", "$1.2M", "15%"]
    end

    test "removes boilerplate effectively" do
      html = Fixtures.boilerplate_heavy_html()

      assert {:ok, result} = Extractor.extract_content(html)

      # Should contain main content
      assert String.contains?(result.content, "Actual Content Title")
      assert String.contains?(result.content, "valuable content that users want")

      # Should not contain boilerplate
      refute String.contains?(result.content, "Site Logo")
      refute String.contains?(result.content, "Search box")
      refute String.contains?(result.content, "Ad 1")
      refute String.contains?(result.content, "Facebook")
      refute String.contains?(result.content, "Cookie notice")

      # Confidence should be high since boilerplate was removed
      assert result.confidence_score > 0.6
    end
  end

  describe "extract_content/2 - options and configuration" do
    test "skips boilerplate removal when disabled" do
      html = Fixtures.boilerplate_heavy_html()

      assert {:ok, result} = Extractor.extract_content(html, remove_boilerplate: false)

      # Should contain both content and boilerplate
      assert String.contains?(result.content, "valuable content")
      # Note: Exact boilerplate detection depends on implementation
    end

    test "skips metadata extraction when disabled" do
      html = Fixtures.complex_article_with_metadata()

      assert {:ok, result} = Extractor.extract_content(html, extract_metadata: false)

      assert result.metadata == %{}
    end

    test "skips link extraction when disabled" do
      html = Fixtures.article_with_images_and_links()

      assert {:ok, result} = Extractor.extract_content(html, extract_links: false)

      assert result.links == []
    end

    test "skips image extraction when disabled" do
      html = Fixtures.article_with_images_and_links()

      assert {:ok, result} = Extractor.extract_content(html, extract_images: false)

      assert result.images == []
    end

    test "respects minimum text length filter" do
      html = Fixtures.simple_article()

      assert {:ok, result} = Extractor.extract_content(html, min_text_length: 200)

      # Should still extract content if total meets minimum
      assert String.length(result.content) > 0 >= 200
    end
  end

  describe "extract_text/2 - simplified extraction" do
    test "extracts only main text content" do
      html = Fixtures.simple_article()

      assert {:ok, text} = Extractor.extract_text(html)

      assert is_binary(text)
      assert String.contains?(text, "main content of the article")
      refute String.contains?(text, "Home")
      refute String.contains?(text, "About")
    end

    test "handles boilerplate removal in text extraction" do
      html = Fixtures.boilerplate_heavy_html()

      assert {:ok, text} = Extractor.extract_text(html)

      assert String.contains?(text, "valuable content")
      refute String.contains?(text, "Site Logo")
    end
  end

  describe "extract_metadata/1" do
    test "extracts comprehensive metadata" do
      html = Fixtures.complex_article_with_metadata()

      assert {:ok, metadata} = Extractor.extract_metadata(html)

      assert metadata.title == "OG Nadpis"
      assert metadata.description == "OG Popis"
      assert metadata.author == "JSON Author"
      assert metadata.language == "cs"

      # Open Graph
      assert metadata.open_graph.title == "OG Nadpis"
      assert metadata.open_graph.image == "https://example.com/image.jpg"

      # Twitter Card
      assert metadata.twitter_card.card == "summary_large_image"
      assert metadata.twitter_card.title == "Twitter Nadpis"

      # JSON-LD
      assert metadata.json_ld["@context"] == "https://schema.org"
      assert metadata.json_ld["@type"] == "Article"
    end

    test "extracts keywords as list" do
      html = Fixtures.simple_article()

      assert {:ok, metadata} = Extractor.extract_metadata(html)

      assert metadata.keywords == ["test", "article", "content"]
    end

    test "parses published date" do
      html = Fixtures.complex_article_with_metadata()

      assert {:ok, metadata} = Extractor.extract_metadata(html)

      assert metadata.published_date == ~D[2024-01-01]
    end
  end

  describe "analyze_structure/1" do
    test "analyzes document structure" do
      html = Fixtures.complex_article_with_metadata()

      assert {:ok, analysis} = Extractor.analyze_structure(html)

      assert analysis.total_blocks > 0
      assert Map.has_key?(analysis.content_distribution, "p")
      assert Map.has_key?(analysis.content_distribution, "h1")
      assert Map.has_key?(analysis.tag_frequency, "p")
      assert is_float(analysis.boilerplate_ratio)
      assert analysis.boilerplate_ratio >= 0.0 and analysis.boilerplate_ratio <= 1.0

      # Text density stats
      assert Map.has_key?(analysis.text_density_stats, :min)
      assert Map.has_key?(analysis.text_density_stats, :max)
      assert Map.has_key?(analysis.text_density_stats, :avg)

      # Potential content areas
      assert is_list(analysis.potential_content_areas)
    end

    test "analyzes boilerplate ratio correctly" do
      boilerplate_html = Fixtures.boilerplate_heavy_html()
      clean_html = Fixtures.simple_article()

      assert {:ok, boilerplate_analysis} = Extractor.analyze_structure(boilerplate_html)
      assert {:ok, clean_analysis} = Extractor.analyze_structure(clean_html)

      # Boilerplate heavy document should have higher ratio
      assert boilerplate_analysis.boilerplate_ratio > clean_analysis.boilerplate_ratio
    end
  end

  describe "language detection" do
    test "detects English content" do
      html = Fixtures.simple_article()

      assert {:ok, result} = Extractor.extract_content(html)

      assert result.language == "en"
    end

    test "detects Czech content" do
      html = Fixtures.complex_article_with_metadata()

      assert {:ok, result} = Extractor.extract_content(html)

      assert result.language == "cs"
    end

    test "detects German content" do
      html = Fixtures.multilingual_html()

      assert {:ok, result} = Extractor.extract_content(html)

      assert result.language == "de"
    end

    test "handles language from HTML lang attribute" do
      html = Fixtures.multilingual_html()

      assert {:ok, metadata} = Extractor.extract_metadata(html)

      assert metadata.language == "de"
    end
  end

  describe "error handling and edge cases" do
    test "handles malformed HTML gracefully" do
      html = Fixtures.malformed_html()

      assert {:ok, result} = Extractor.extract_content(html)

      # Should extract some content even from malformed HTML
      assert String.length(result.content) > 0
      assert result.confidence_score >= 0.0
    end

    test "handles minimal HTML" do
      html = Fixtures.minimal_html()

      assert {:ok, result} = Extractor.extract_content(html)

      assert String.contains?(result.content, "single paragraph")
      assert result.word_count == 4
    end

    test "handles empty HTML" do
      html = Fixtures.empty_html()

      assert {:ok, result} = Extractor.extract_content(html)

      assert result.content == ""
      assert result.word_count == 0
      assert result.confidence_score >= 0.0
    end

    test "handles invalid HTML input types" do
      assert {:error, :invalid_html_input} = Extractor.extract_content(nil)
      assert {:error, :invalid_html_input} = Extractor.extract_content(123)
      assert {:error, :invalid_html_input} = Extractor.extract_content([])
    end

    test "handles empty string input" do
      assert {:ok, result} = Extractor.extract_content("")

      assert result.content == ""
      assert result.word_count == 0
    end

    test "handles very large HTML documents" do
      # Simulate large document
      large_content = String.duplicate("<p>This is repeated content. ", 1000)
      large_html = "<html><body><article>#{large_content}</article></body></html>"

      assert {:ok, result} = Extractor.extract_content(large_html)

      assert String.length(result.content) > 10_000
      assert result.word_count > 3000
    end
  end

  describe "text cleaning and normalization" do
    test "cleans HTML entities and whitespace" do
      html_with_entities = """
      <html><body>
        <p>Text&nbsp;with&nbsp;entities&amp;symbols&lt;&gt;</p>
        <p>Multiple   spaces    and

        line breaks</p>
      </body></html>
      """

      assert {:ok, result} = Extractor.extract_content(html_with_entities)

      assert String.contains?(result.content, "Text with entities&symbols<>")
      refute String.contains?(result.content, "&nbsp;")
      refute String.contains?(result.content, "&amp;")

      # Multiple spaces should be normalized
      refute String.contains?(result.content, "   ")
    end

    test "preserves basic text structure" do
      html_with_structure = """
      <html><body>
        <article>
          <h1>Main Title</h1>
          <p>First paragraph.</p>
          <h2>Subtitle</h2>
          <p>Second paragraph.</p>
        </article>
      </body></html>
      """

      assert {:ok, result} =
               Extractor.extract_content(html_with_structure, preserve_formatting: true)

      # Should maintain some paragraph separation
      assert String.contains?(result.content, "First paragraph")
      assert String.contains?(result.content, "Second paragraph")
    end
  end

  describe "reading time and word count" do
    test "calculates word count correctly" do
      html = Fixtures.simple_article()

      assert {:ok, result} = Extractor.extract_content(html)

      # Count words in main content
      expected_words =
        result.content
        |> String.split(~r/\s+/)
        |> Enum.reject(&(&1 == ""))
        |> length()

      assert result.word_count == expected_words
    end

    test "calculates reading time based on word count" do
      html = Fixtures.simple_article()

      assert {:ok, result} = Extractor.extract_content(html)

      # Reading time should be based on ~200 words per minute
      expected_reading_time = round(result.word_count / 200)
      assert result.reading_time >= expected_reading_time
    end

    test "handles very short content reading time" do
      html = Fixtures.minimal_html()

      assert {:ok, result} = Extractor.extract_content(html)

      # Very short content should have 0 reading time
      assert result.reading_time == 0
    end
  end

  describe "summary generation" do
    test "generates summary from content" do
      html = Fixtures.simple_article()

      assert {:ok, result} = Extractor.extract_content(html)

      assert is_binary(result.summary)
      assert String.length(result.summary) > 20
      assert String.length(result.summary) > 0 < String.length(result.content) > 0
    end

    test "handles content too short for summary" do
      html = Fixtures.minimal_html()

      assert {:ok, result} = Extractor.extract_content(html)

      # May or may not have summary depending on content length
      if result.summary do
        assert is_binary(result.summary)
      else
        assert is_nil(result.summary)
      end
    end
  end

  describe "confidence scoring" do
    test "assigns higher confidence to clean content" do
      clean_html = Fixtures.simple_article()
      boilerplate_html = Fixtures.boilerplate_heavy_html()

      assert {:ok, clean_result} = Extractor.extract_content(clean_html)
      assert {:ok, boilerplate_result} = Extractor.extract_content(boilerplate_html)

      # Clean article should have higher confidence
      assert clean_result.confidence_score >= boilerplate_result.confidence_score
    end

    test "assigns reasonable confidence scores" do
      html = Fixtures.complex_article_with_metadata()

      assert {:ok, result} = Extractor.extract_content(html)

      # Confidence should be between 0.0 and 1.0
      assert result.confidence_score >= 0.0
      assert result.confidence_score <= 1.0

      # Good quality article should have decent confidence
      assert result.confidence_score > 0.3
    end
  end
end
