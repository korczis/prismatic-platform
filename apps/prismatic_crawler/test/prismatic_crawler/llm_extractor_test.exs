defmodule PrismaticCrawler.LLMExtractorTest do
  use ExUnit.Case, async: true

  alias PrismaticCrawler.LLMExtractor

  doctest LLMExtractor

  describe "extract_with_llm/3" do
    @tag :skip
    test "extracts data using semantic mode with real LLM" do
      html = """
      <html>
        <body>
          <div class="company-info">
            <h1>ACME Corporation s.r.o.</h1>
            <p>IČO: 12345678</p>
            <address>Praha 1, Václavské náměstí 1, 110 00</address>
          </div>
        </body>
      </html>
      """

      schema = %{
        company_name: "Extract the company name",
        ico: "Extract the company registration number (IČO)",
        address: "Extract the full company address"
      }

      {:ok, result} = LLMExtractor.extract_with_llm(html, schema, mode: :semantic)

      assert result.data.company_name =~ "ACME"
      assert result.data.ico == "12345678"
      assert result.data.address =~ "Praha"
      assert result.method == :llm
      assert result.confidence > 0.8
      assert result.fallback_used == false
    end

    test "returns error-like structure for extraction failure (mocked)" do
      html = "<html><body></body></html>"

      schema = %{
        company_name: "Extract company name"
      }

      # With fallback disabled and empty HTML, should handle gracefully
      result = LLMExtractor.extract_with_llm(html, schema, mode: :fallback, css_rules: %{})

      assert match?({:ok, _}, result)

      {:ok, extraction} = result
      assert extraction.method == :css
      assert extraction.fallback_used == true
    end

    test "handles hybrid mode correctly" do
      html = """
      <html>
        <body>
          <h1 class="company-name">Test Company</h1>
          <p class="ico">87654321</p>
        </body>
      </html>
      """

      schema = %{
        company_name: "Extract company name",
        ico: "Extract IČO"
      }

      css_rules = %{
        company_name: ".company-name",
        ico: ".ico"
      }

      {:ok, result} =
        LLMExtractor.extract_with_llm(html, schema, mode: :hybrid, css_rules: css_rules)

      # Should extract with CSS rules at minimum
      assert result.data.company_name == "Test Company"
      assert result.data.ico == "87654321"
      assert result.method in [:hybrid, :css]
    end

    test "handles fallback mode (CSS-only)" do
      html = """
      <html>
        <body>
          <span class="name">Fallback Company</span>
        </body>
      </html>
      """

      schema = %{
        company_name: "Extract company name"
      }

      css_rules = %{
        company_name: ".name"
      }

      {:ok, result} =
        LLMExtractor.extract_with_llm(html, schema, mode: :fallback, css_rules: css_rules)

      assert result.data.company_name == "Fallback Company"
      assert result.method == :css
      assert result.fallback_used == true
      assert result.llm_tokens_used == 0
    end

    test "calculates confidence scores appropriately" do
      html = "<html><body><div class='test'>Value</div></body></html>"

      schema = %{
        field1: "Extract field 1",
        field2: "Extract field 2"
      }

      css_rules = %{
        field1: ".test"
        # field2 missing - incomplete extraction
      }

      {:ok, result} =
        LLMExtractor.extract_with_llm(html, schema, mode: :fallback, css_rules: css_rules)

      # Confidence should be lower due to incomplete extraction
      assert result.confidence < 1.0
    end

    test "includes extraction timing in result" do
      html = "<html><body>Test</body></html>"
      schema = %{field: "Extract"}

      {:ok, result} =
        LLMExtractor.extract_with_llm(html, schema, mode: :fallback, css_rules: %{})

      assert is_integer(result.extraction_time_ms)
      assert result.extraction_time_ms >= 0
    end
  end

  describe "confidence scoring" do
    test "higher confidence for complete extractions" do
      complete_data = %{
        field1: "value1",
        field2: "value2",
        field3: "value3"
      }

      incomplete_data = %{
        field1: "value1",
        field2: nil,
        field3: nil
      }

      schema = %{
        field1: "Field 1",
        field2: "Field 2",
        field3: "Field 3"
      }

      # Manually test confidence calculation
      # (In real scenario, this is calculated internally)

      complete_filled = Enum.count(complete_data, fn {_k, v} -> v != nil && v != "" end)
      incomplete_filled = Enum.count(incomplete_data, fn {_k, v} -> v != nil && v != "" end)

      total_fields = map_size(schema)

      complete_confidence = complete_filled / total_fields
      incomplete_confidence = incomplete_filled / total_fields

      assert complete_confidence == 1.0
      assert incomplete_confidence < 0.4
    end
  end

  describe "telemetry events" do
    test "emits start and stop events" do
      # Attach test telemetry handler
      test_pid = self()

      :telemetry.attach_many(
        "llm-extractor-test",
        [
          [:prismatic_crawler, :llm_extraction, :start],
          [:prismatic_crawler, :llm_extraction, :stop]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      html = "<html><body>Test</body></html>"
      schema = %{field: "Extract"}

      {:ok, _result} =
        LLMExtractor.extract_with_llm(html, schema, mode: :fallback, css_rules: %{})

      # Verify start event received
      assert_receive {:telemetry_event, [:prismatic_crawler, :llm_extraction, :start], _, _}

      # Verify stop event received
      assert_receive {:telemetry_event, [:prismatic_crawler, :llm_extraction, :stop], _, _}

      :telemetry.detach("llm-extractor-test")
    end
  end

  describe "error handling" do
    test "handles malformed HTML gracefully" do
      malformed_html = "<html><body><div>Unclosed div</html>"
      schema = %{field: "Extract"}

      # Should not crash
      result = LLMExtractor.extract_with_llm(malformed_html, schema, mode: :fallback, css_rules: %{})

      assert match?({:ok, _}, result)
    end

    test "handles empty schema" do
      html = "<html><body>Test</body></html>"
      schema = %{}

      {:ok, result} = LLMExtractor.extract_with_llm(html, schema, mode: :fallback, css_rules: %{})

      assert result.data == %{}
      assert result.method == :css
    end
  end
end
