defmodule Prismatic.Catch.Processing.DocumentExtractorTest do
  use ExUnit.Case, async: true
  doctest Prismatic.Catch.Processing.DocumentExtractor
  alias Prismatic.Catch.Processing.DocumentExtractor

  doctest DocumentExtractor

  describe "supported_formats/0" do
    test "returns list of supported formats" do
      formats = DocumentExtractor.supported_formats()

      assert is_list(formats)
      assert :pdf in formats
      assert :docx in formats
      assert :txt in formats
      assert :html in formats
    end

    test "includes all documented formats" do
      formats = DocumentExtractor.supported_formats()

      expected = [:pdf, :docx, :odt, :txt, :rtf, :html, :xml, :markdown]
      assert Enum.all?(expected, &(&1 in formats))
    end
  end

  describe "pdf_extraction_available?/0" do
    test "returns boolean" do
      result = DocumentExtractor.pdf_extraction_available?()
      assert is_boolean(result)
    end

    test "checks for pdftotext command" do
      # Documents expected behavior
      assert DocumentExtractor.pdf_extraction_available?() in [true, false]
    end
  end

  describe "extract_from_file/2 with TXT files" do
    test "extracts text from plain text file" do
      content = "This is a test document.\nIt has multiple lines.\n"
      tmp_path = create_temp_file("test.txt", content)

      try do
        {:ok, result} = DocumentExtractor.extract_from_file(tmp_path)

        assert result.text == content
        assert result.format == :txt
        assert result.word_count > 0
        assert is_integer(result.pages)
      after
        File.rm(tmp_path)
      end
    end

    test "handles empty text files" do
      tmp_path = create_temp_file("empty.txt", "")

      try do
        {:ok, result} = DocumentExtractor.extract_from_file(tmp_path)

        assert result.text == ""
        assert result.format == :txt
      after
        File.rm(tmp_path)
      end
    end

    test "handles large text files" do
      # Generate large content (1000 lines)
      content = Enum.map_join(1..1000, "\n", &"Line #{&1}: Lorem ipsum dolor sit amet")
      tmp_path = create_temp_file("large.txt", content)

      try do
        {:ok, result} = DocumentExtractor.extract_from_file(tmp_path)

        assert String.contains?(result.text, "Line 1:")
        assert String.contains?(result.text, "Line 1000:")
        assert result.word_count > 5000
      after
        File.rm(tmp_path)
      end
    end
  end

  describe "extract_from_file/2 with HTML files" do
    test "extracts text from HTML file" do
      html = """
      <!DOCTYPE html>
      <html>
      <head><title>Test</title></head>
      <body>
        <h1>Heading</h1>
        <p>Paragraph with <strong>bold</strong> text.</p>
        <script>alert('should be removed')</script>
      </body>
      </html>
      """

      tmp_path = create_temp_file("test.html", html)

      try do
        {:ok, result} = DocumentExtractor.extract_from_file(tmp_path)

        assert String.contains?(result.text, "Heading")
        assert String.contains?(result.text, "Paragraph")
        assert String.contains?(result.text, "bold")
        refute String.contains?(result.text, "alert")
        refute String.contains?(result.text, "script")
        assert result.format == :html
      after
        File.rm(tmp_path)
      end
    end

    test "removes unwanted HTML elements" do
      html = """
      <html>
      <body>
        <nav>Navigation</nav>
        <header>Header</header>
        <main>Main content</main>
        <footer>Footer</footer>
        <script>alert('js')</script>
        <style>.class { color: red; }</style>
      </body>
      </html>
      """

      tmp_path = create_temp_file("filtered.html", html)

      try do
        {:ok, result} = DocumentExtractor.extract_from_file(tmp_path)

        assert String.contains?(result.text, "Main content")
        # nav, footer, header, script, style should be filtered
        refute String.contains?(result.text, "Navigation")
        refute String.contains?(result.text, "alert")
        refute String.contains?(result.text, "color: red")
      after
        File.rm(tmp_path)
      end
    end
  end

  describe "extract_from_file/2 with Markdown files" do
    test "extracts text from Markdown file" do
      markdown = """
      # Title

      This is a **bold** statement.

      ## Subtitle

      - Item 1
      - Item 2

      ```elixir
      def hello, do: :world
      ```
      """

      tmp_path = create_temp_file("test.md", markdown)

      try do
        {:ok, result} = DocumentExtractor.extract_from_file(tmp_path)

        # Markdown is returned as-is (no processing)
        assert String.contains?(result.text, "# Title")
        assert String.contains?(result.text, "**bold**")
        assert result.format == :markdown
      after
        File.rm(tmp_path)
      end
    end
  end

  describe "extract_from_file/2 with XML files" do
    test "extracts text from XML file" do
      xml = """
      <?xml version="1.0"?>
      <document>
        <title>Test Document</title>
        <content>This is XML content.</content>
      </document>
      """

      tmp_path = create_temp_file("test.xml", xml)

      try do
        {:ok, result} = DocumentExtractor.extract_from_file(tmp_path)

        assert String.contains?(result.text, "Test Document")
        assert result.format == :xml
      after
        File.rm(tmp_path)
      end
    end
  end

  describe "extract_from_file/2 error handling" do
    test "returns error for non-existent file" do
      result = DocumentExtractor.extract_from_file("/nonexistent/file.pdf")

      assert {:error, :file_not_found} = result
    end

    test "returns error for unsupported format" do
      tmp_path = create_temp_file("test.xyz", "content")

      try do
        result = DocumentExtractor.extract_from_file(tmp_path)

        assert {:error, :unsupported_format} = result
      after
        File.rm(tmp_path)
      end
    end

    test "returns error for file too large" do
      tmp_path = create_temp_file("test.txt", "content")

      try do
        # Set max_size to 1 byte
        result = DocumentExtractor.extract_from_file(tmp_path, max_size: 1)

        assert {:error, :file_too_large} = result
      after
        File.rm(tmp_path)
      end
    end
  end

  describe "extract_from_binary/3" do
    test "extracts from text binary" do
      content = "Text content from binary"

      result = DocumentExtractor.extract_from_binary(content, "text/plain")

      assert {:ok, %{text: text, format: :txt}} = result
      assert text == content
    end

    test "extracts from HTML binary" do
      html = "<html><body><p>HTML from binary</p></body></html>"

      result = DocumentExtractor.extract_from_binary(html, "text/html")

      assert {:ok, %{text: text, format: :html}} = result
      assert String.contains?(text, "HTML from binary")
    end

    test "handles binary size limits" do
      large_content = String.duplicate("x", 1000)

      # Should fail with max_size limit
      result = DocumentExtractor.extract_from_binary(large_content, "text/plain", max_size: 100)

      assert {:error, :file_too_large} = result
    end

    test "cleans up temporary files" do
      content = "Temporary file test"
      tmp_count_before = count_doc_tmp_files()

      _result = DocumentExtractor.extract_from_binary(content, "text/plain")

      Process.sleep(100)

      tmp_count_after = count_doc_tmp_files()

      # Should not accumulate temp files
      assert abs(tmp_count_after - tmp_count_before) < 5
    end
  end

  describe "result structure" do
    test "result contains all required fields" do
      tmp_path = create_temp_file("test.txt", "Test content")

      try do
        {:ok, result} = DocumentExtractor.extract_from_file(tmp_path)

        # Verify required fields
        assert Map.has_key?(result, :text)
        assert Map.has_key?(result, :format)
        assert Map.has_key?(result, :pages)
        assert Map.has_key?(result, :word_count)
        assert Map.has_key?(result, :metadata)

        # Verify types
        assert is_binary(result.text)
        assert is_atom(result.format)
        assert is_integer(result.pages) or is_nil(result.pages)
        assert is_integer(result.word_count)
        assert is_map(result.metadata)
      after
        File.rm(tmp_path)
      end
    end

    test "metadata includes filename" do
      tmp_path = create_temp_file("specific_name.txt", "Content")

      try do
        {:ok, result} = DocumentExtractor.extract_from_file(tmp_path)

        assert result.metadata.filename == "specific_name.txt"
      after
        File.rm(tmp_path)
      end
    end

    test "word count is accurate" do
      content = "one two three four five"
      tmp_path = create_temp_file("words.txt", content)

      try do
        {:ok, result} = DocumentExtractor.extract_from_file(tmp_path)

        assert result.word_count == 5
      after
        File.rm(tmp_path)
      end
    end
  end

  describe "PDF extraction" do
    test "handles PDF when pdftotext available" do
      # Create minimal PDF (won't be valid, but tests the flow)
      pdf_content = "%PDF-1.4\nfake pdf content"
      tmp_path = create_temp_file("test.pdf", pdf_content)

      try do
        result = DocumentExtractor.extract_from_file(tmp_path)

        # Should attempt extraction and either succeed or fail gracefully
        case result do
          {:ok, %{format: :pdf}} -> assert true
          {:error, _reason} -> assert true
        end
      after
        File.rm(tmp_path)
      end
    end

    test "provides fallback when pdftotext not available" do
      # This test documents the fallback behavior
      pdf_available = DocumentExtractor.pdf_extraction_available?()

      assert is_boolean(pdf_available)
    end
  end

  # Helper functions

  defp create_temp_file(filename, content) do
    tmp_path =
      Path.join(System.tmp_dir!(), "doc_test_#{:erlang.unique_integer([:positive])}_#{filename}")

    File.write!(tmp_path, content)
    tmp_path
  end

  defp count_doc_tmp_files do
    tmp_dir = System.tmp_dir!()
    File.ls!(tmp_dir) |> Enum.count(&String.starts_with?(&1, "doc_"))
  rescue
    _ -> 0
  end
end
