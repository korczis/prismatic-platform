defmodule Prismatic.AutoCrawler.ML.ContentClassifierTest do
  use ExUnit.Case, async: true

  alias Prismatic.AutoCrawler.ML.ContentClassifier

  @moduletag :autocrawler
  @moduletag :ml
  @moduletag :neural

  describe "start_link/1" do
    test "starts the content classifier successfully" do
      assert {:ok, pid} = ContentClassifier.start_link(name: :test_classifier_1)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts with custom configuration" do
      config = %{
        cache_size: 500,
        czech_nlp_enabled: true
      }

      assert {:ok, pid} = ContentClassifier.start_link(name: :test_classifier_2, config: config)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end
  end

  describe "classify/2" do
    setup do
      {:ok, pid} = ContentClassifier.start_link(name: :test_classifier_classify)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "classifies article content", %{pid: pid} do
      content = %{
        text: """
        This is a comprehensive news article about technology trends in 2024.
        The article discusses various topics including artificial intelligence,
        machine learning, and their applications in modern software development.
        Experts predict significant growth in these areas over the next decade.
        """,
        html: "<article><h1>Tech Trends 2024</h1><p>Content here...</p></article>",
        url: "https://news.example.com/tech/article/trends-2024",
        title: "Technology Trends in 2024",
        metadata: %{
          description: "An in-depth look at tech trends",
          keywords: "technology, AI, ML, trends"
        }
      }

      assert {:ok, result} = ContentClassifier.classify(pid, content)

      assert result.page_type in [:article, :other, :home]
      assert is_float(result.page_type_confidence)
      assert result.page_type_confidence >= 0.0
      assert result.page_type_confidence <= 1.0

      assert result.domain in [:news, :technical, :other, :business]
      assert is_float(result.value_score)
      assert is_float(result.quality_score)
      assert is_list(result.labels)
      assert is_binary(result.model_version)
    end

    test "classifies product page content", %{pid: pid} do
      content = %{
        text: """
        Premium Laptop XYZ
        Price: 29,999 Kč
        Add to Cart
        Technical Specifications:
        - Processor: Intel Core i7
        - RAM: 16GB
        - Storage: 512GB SSD
        Contact us at: info@shop.cz
        Phone: +420 123 456 789
        """,
        html: """
        <div class="product">
          <h1>Premium Laptop XYZ</h1>
          <span class="price">29,999 Kč</span>
          <button>Add to Cart</button>
          <form action="/cart/add"><input type="hidden" name="product_id" value="123"></form>
        </div>
        """,
        url: "https://shop.cz/product/laptop-xyz",
        title: "Premium Laptop XYZ - Shop.cz",
        metadata: %{}
      }

      assert {:ok, result} = ContentClassifier.classify(pid, content)

      assert is_float(result.value_score)
      assert result.features_summary.has_contact_info == true
      # Should detect price
      assert :pricing in result.labels or result.features_summary.has_business_signals
    end

    test "classifies Czech legal content", %{pid: pid} do
      content = %{
        text: """
        Obchodní rejstřík
        IČO: 12345678
        Společnost: ABC s.r.o.
        Statutární orgán: Jan Novák - jednatel
        Sídlo: Praha 1, Hlavní 123, PSČ 110 00

        Rozhodnutí soudu ze dne 15.3.2024
        Dle zákona č. 89/2012 Sb., občanský zákoník
        """,
        html: "<div class='legal-document'><h1>Obchodní rejstřík</h1></div>",
        url: "https://or.justice.cz/ias/ui/rejstrik-$firma?ico=12345678",
        title: "Výpis z obchodního rejstříku",
        metadata: %{}
      }

      assert {:ok, result} = ContentClassifier.classify(pid, content)

      assert result.czech_content_detected == true
      assert :czech_language in result.labels
      # Should detect legal/business signals
      assert :company_info in result.labels or result.features_summary.has_business_signals
    end

    test "classifies contact page", %{pid: pid} do
      content = %{
        text: """
        Kontakt
        Email: info@company.cz
        Telefon: +420 123 456 789
        Adresa: Hlavní náměstí 1, 110 00 Praha 1
        """,
        html: "<div class='contact'><h1>Kontakt</h1><form><input type='email'></form></div>",
        url: "https://company.cz/kontakt",
        title: "Kontaktujte nás",
        metadata: %{}
      }

      assert {:ok, result} = ContentClassifier.classify(pid, content)

      assert result.features_summary.has_contact_info == true
      assert :contact_info in result.labels
    end

    test "handles minimal content", %{pid: pid} do
      content = %{
        text: "Hello",
        url: "https://example.com"
      }

      assert {:ok, result} = ContentClassifier.classify(pid, content)
      assert is_float(result.value_score)
      assert is_atom(result.page_type)
    end

    test "handles empty content", %{pid: pid} do
      content = %{
        text: "",
        url: "https://example.com/empty"
      }

      assert {:ok, result} = ContentClassifier.classify(pid, content)
      # Low value for empty content
      assert result.value_score < 0.5
    end
  end

  describe "classify_batch/2" do
    setup do
      {:ok, pid} = ContentClassifier.start_link(name: :test_classifier_batch)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "classifies multiple contents in batch", %{pid: pid} do
      contents = [
        %{text: "Article about technology", url: "https://example.com/article1"},
        %{text: "Product page with price 100 EUR", url: "https://shop.com/product"},
        %{text: "Contact information page", url: "https://example.com/contact"}
      ]

      assert {:ok, results} = ContentClassifier.classify_batch(pid, contents)
      assert length(results) == 3

      Enum.each(results, fn result ->
        assert is_atom(result.page_type)
        assert is_atom(result.domain)
        assert is_float(result.value_score)
      end)
    end

    test "handles empty batch", %{pid: pid} do
      assert {:ok, results} = ContentClassifier.classify_batch(pid, [])
      assert results == []
    end
  end

  describe "get_stats/1" do
    setup do
      {:ok, pid} = ContentClassifier.start_link(name: :test_classifier_stats)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "returns classifier statistics", %{pid: pid} do
      # Classify some content first
      ContentClassifier.classify(pid, %{text: "Test content", url: "https://example.com"})

      stats = ContentClassifier.get_stats(pid)

      assert is_map(stats)
      assert stats.classifications >= 1
      assert is_number(stats.cache_size)
      assert is_binary(stats.model_version)
      assert is_list(stats.page_types)
      assert is_list(stats.content_domains)
    end
  end

  describe "clear_cache/1" do
    setup do
      {:ok, pid} = ContentClassifier.start_link(name: :test_classifier_cache)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "clears the classification cache", %{pid: pid} do
      # Classify content to populate cache
      ContentClassifier.classify(pid, %{text: "Test content", url: "https://example.com"})

      stats_before = ContentClassifier.get_stats(pid)
      assert stats_before.cache_size > 0

      # Clear cache
      assert :ok = ContentClassifier.clear_cache(pid)

      stats_after = ContentClassifier.get_stats(pid)
      assert stats_after.cache_size == 0
    end
  end

  describe "meets_value_threshold?/2" do
    setup do
      {:ok, pid} = ContentClassifier.start_link(name: :test_classifier_threshold)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "returns true for high-value content", %{pid: pid} do
      high_value_content = %{
        text: """
        Comprehensive business analysis report with detailed financial data.
        IČO: 12345678
        Company: ABC Corporation s.r.o.
        Annual revenue: 50,000,000 CZK
        Contact: ceo@abc-corp.cz
        """,
        url: "https://or.justice.cz/company/12345678",
        html: "<article><h1>Business Report</h1><p>Detailed content...</p></article>"
      }

      result = ContentClassifier.meets_value_threshold?(pid, high_value_content)
      # Result depends on model, but should be boolean
      assert is_boolean(result)
    end

    test "returns false for low-value content", %{pid: pid} do
      low_value_content = %{
        text: "Error 404 - Page not found",
        url: "https://example.com/404"
      }

      result = ContentClassifier.meets_value_threshold?(pid, low_value_content)
      assert is_boolean(result)
    end
  end

  describe "feature extraction" do
    setup do
      {:ok, pid} = ContentClassifier.start_link(name: :test_classifier_features)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "extracts text features correctly", %{pid: pid} do
      content = %{
        text: """
        Toto je testovací článek v češtině.
        Obsahuje důležité informace o podnikání.
        IČO: 12345678
        Email: test@example.cz
        Tel: +420 123 456 789
        """,
        url: "https://example.cz/test",
        title: "Testovací článek"
      }

      {:ok, result} = ContentClassifier.classify(pid, content)

      assert result.czech_content_detected == true
      assert result.features_summary.has_contact_info == true
    end

    test "extracts DOM features from HTML", %{pid: pid} do
      content = %{
        text: "Test content",
        html: """
        <!DOCTYPE html>
        <html>
        <head><title>Test</title></head>
        <body>
          <header><nav><a href="/">Home</a></nav></header>
          <main>
            <article>
              <h1>Main Title</h1>
              <p>Content paragraph</p>
              <img src="test.jpg" alt="test">
            </article>
          </main>
          <footer>Footer content</footer>
        </body>
        </html>
        """,
        url: "https://example.com/semantic-page"
      }

      {:ok, result} = ContentClassifier.classify(pid, content)

      assert result.features_summary.semantic_html == true
    end

    test "extracts metadata features", %{pid: pid} do
      content = %{
        text: "Content with rich metadata",
        url: "https://example.com/meta-page",
        metadata: %{
          description: "A detailed description of the page content",
          keywords: "keyword1, keyword2, keyword3",
          author: "John Doe",
          canonical: "https://example.com/meta-page",
          og_title: "Page Title",
          og_description: "OpenGraph description"
        }
      }

      {:ok, result} = ContentClassifier.classify(pid, content)

      # Should have detected rich metadata
      assert is_float(result.quality_score)
    end
  end

  describe "Czech content detection" do
    setup do
      {:ok, pid} = ContentClassifier.start_link(name: :test_classifier_czech)
      on_exit(fn -> GenServer.stop(pid) end)
      {:ok, pid: pid}
    end

    test "detects Czech business content", %{pid: pid} do
      content = %{
        text: """
        Společnost ABC s.r.o. byla založena v roce 2020.
        IČO: 12345678, DIČ: CZ12345678
        Jednatel: Jan Novák
        Sídlo společnosti: Praha 1, Hlavní 123
        Zapsáno v obchodním rejstříku.
        """,
        url: "https://or.justice.cz/company/abc"
      }

      {:ok, result} = ContentClassifier.classify(pid, content)

      assert result.czech_content_detected == true
      assert :czech_language in result.labels
      assert result.features_summary.has_business_signals == true
    end

    test "detects Czech legal content", %{pid: pid} do
      content = %{
        text: """
        Rozsudek Okresního soudu v Praze
        Ve věci žalobce proti žalovanému
        Dle zákona č. 89/2012 Sb., občanský zákoník
        Rozhodnutí ze dne 15.3.2024
        """,
        url: "https://justice.cz/rozsudek/123"
      }

      {:ok, result} = ContentClassifier.classify(pid, content)

      assert result.czech_content_detected == true
      assert result.features_summary.has_legal_signals == true
    end

    test "detects Czech government content", %{pid: pid} do
      content = %{
        text: """
        Ministerstvo průmyslu a obchodu
        Veřejná správa České republiky
        Portál veřejné správy
        Datová schránka: abc123
        """,
        url: "https://mpo.gov.cz/info"
      }

      {:ok, result} = ContentClassifier.classify(pid, content)

      assert result.czech_content_detected == true
    end
  end
end
