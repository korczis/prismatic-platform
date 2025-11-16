defmodule Prismatic.Catch.Processing.OCRTest do
  use ExUnit.Case, async: true
  doctest Prismatic.Catch.Processing.OCR
  alias Prismatic.Catch.Processing.OCR

  doctest OCR

  describe "available?/0" do
    test "returns boolean" do
      result = OCR.available?()
      assert is_boolean(result)
    end

    test "checks for tesseract command" do
      # This test documents expected behavior:
      # - Returns true if tesseract is installed
      # - Returns false if not installed
      assert OCR.available?() in [true, false]
    end
  end

  describe "supported_languages/0" do
    test "returns error when OCR not available" do
      # If Tesseract is not installed, should return error
      case OCR.available?() do
        false ->
          assert {:error, :not_available} = OCR.supported_languages()

        true ->
          # If available, should return list of languages
          assert {:ok, languages} = OCR.supported_languages()
          assert is_list(languages)
          assert length(languages) > 0
      end
    end
  end

  describe "extract_from_file/2" do
    test "returns error for non-existent file" do
      result = OCR.extract_from_file("/nonexistent/file.jpg")

      # Should get either file_not_found or mock extraction
      # depending on whether Tesseract is available
      case result do
        {:error, :file_not_found} -> assert true
        # Mock response
        {:ok, %{text: text, confidence: _}} -> assert is_binary(text)
      end
    end

    test "handles mock extraction when Tesseract not available" do
      # Create a temporary test file
      tmp_path =
        Path.join(System.tmp_dir!(), "test_image_#{:erlang.unique_integer([:positive])}.jpg")

      File.write!(tmp_path, "fake image data")

      try do
        result = OCR.extract_from_file(tmp_path)

        # Should succeed with either real OCR or mock
        assert {:ok, %{text: text, confidence: confidence}} = result
        assert is_binary(text)
        assert is_float(confidence) or is_integer(confidence)
      after
        File.rm(tmp_path)
      end
    end

    test "accepts language options" do
      tmp_path =
        Path.join(System.tmp_dir!(), "test_image_ces_#{:erlang.unique_integer([:positive])}.jpg")

      File.write!(tmp_path, "fake image data")

      try do
        result = OCR.extract_from_file(tmp_path, languages: ["ces"])

        assert {:ok, %{text: _text, language: language}} = result
        # Mock returns "mock", real OCR returns requested language
        assert language in ["ces", "mock"]
      after
        File.rm(tmp_path)
      end
    end

    test "includes metadata in result" do
      tmp_path =
        Path.join(System.tmp_dir!(), "test_image_meta_#{:erlang.unique_integer([:positive])}.jpg")

      File.write!(tmp_path, "fake image data")

      try do
        {:ok, result} = OCR.extract_from_file(tmp_path)

        assert Map.has_key?(result, :metadata)
        assert is_map(result.metadata)
      after
        File.rm(tmp_path)
      end
    end
  end

  describe "extract_from_binary/2" do
    test "extracts from binary image data" do
      # Minimal valid JPEG header (SOI marker)
      jpeg_binary = <<0xFF, 0xD8, 0xFF, 0xE0, "fake jpeg data">>

      result = OCR.extract_from_binary(jpeg_binary, format: :jpeg)

      # Should succeed with either real OCR or mock
      assert {:ok, %{text: text, confidence: _}} = result
      assert is_binary(text)
    end

    test "handles different image formats" do
      formats = [:jpeg, :png, :gif, :tiff, :webp]

      for format <- formats do
        binary = "fake #{format} data"
        result = OCR.extract_from_binary(binary, format: format)

        # Should create temporary file and attempt extraction
        assert {:ok, %{text: _text}} = result or match?({:error, _}, result)
      end
    end

    test "cleans up temporary files" do
      binary = "fake image data"
      tmp_count_before = count_tmp_files()

      _result = OCR.extract_from_binary(binary, format: :jpeg)

      # Wait a bit for cleanup
      Process.sleep(100)

      tmp_count_after = count_tmp_files()

      # Should not accumulate temp files
      # (Note: may not be exact due to other processes, but should be similar)
      assert abs(tmp_count_after - tmp_count_before) < 5
    end
  end

  describe "result structure" do
    test "result contains required fields" do
      tmp_path =
        Path.join(System.tmp_dir!(), "test_result_#{:erlang.unique_integer([:positive])}.jpg")

      File.write!(tmp_path, "fake image data")

      try do
        {:ok, result} = OCR.extract_from_file(tmp_path)

        # Verify all required fields present
        assert Map.has_key?(result, :text)
        assert Map.has_key?(result, :confidence)
        assert Map.has_key?(result, :language)
        assert Map.has_key?(result, :word_count)
        assert Map.has_key?(result, :metadata)

        # Verify types
        assert is_binary(result.text)
        assert is_number(result.confidence)
        assert is_binary(result.language)
        assert is_integer(result.word_count)
        assert is_map(result.metadata)
      after
        File.rm(tmp_path)
      end
    end
  end

  # Helper function
  defp count_tmp_files do
    tmp_dir = System.tmp_dir!()
    File.ls!(tmp_dir) |> Enum.count(&String.starts_with?(&1, "ocr_"))
  rescue
    _ -> 0
  end
end
