defmodule PrismaticDd.Decision.InputNormalizerTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.InputNormalizer

  # ---------------------------------------------------------------------------
  # Test Helpers
  # ---------------------------------------------------------------------------

  @reference_time ~U[2026-04-01 12:00:00Z]

  defp normalize(inputs, opts \\ []) do
    InputNormalizer.normalize(inputs, Keyword.put_new(opts, :reference_time, @reference_time))
  end

  # ---------------------------------------------------------------------------
  # normalize/2 - input types
  # ---------------------------------------------------------------------------

  describe "normalize/2 with :text type" do
    test "normalizes plain text input" do
      inputs = [%{type: :text, content: "Company ABC reported revenue.", origin: "report"}]
      assert {:ok, [result]} = normalize(inputs)

      assert result.original_type == :text
      assert result.normalized_text == "Company ABC reported revenue."
      assert result.source_metadata.origin == "report"
      assert result.source_metadata.origin_type == :text
      assert result.source_metadata.reliability_hint == 0.4
      assert is_binary(result.content_hash)
      assert String.starts_with?(result.id, "inp_0_")
    end

    test "strips HTML tags from text content" do
      inputs = [%{type: :text, content: "<p>Hello <b>world</b></p>", origin: "web"}]
      assert {:ok, [result]} = normalize(inputs)
      assert result.normalized_text == "Hello world"
    end

    test "normalizes whitespace in text content" do
      inputs = [%{type: :text, content: "Multiple   spaces\tand\ttabs", origin: "src"}]
      assert {:ok, [result]} = normalize(inputs)
      assert result.normalized_text == "Multiple spaces and tabs"
    end
  end

  describe "normalize/2 with :osint_finding type" do
    test "extracts title and description from OSINT map" do
      content = %{title: "Risk Alert", description: "Found sanctions match", source_module: "OfacSdn"}
      inputs = [%{type: :osint_finding, content: content, origin: "osint"}]
      assert {:ok, [result]} = normalize(inputs)

      assert result.original_type == :osint_finding
      assert result.structured_data["title"] == "Risk Alert"
      assert result.structured_data["description"] == "Found sanctions match"
      assert result.structured_data["source_module"] == "OfacSdn"
      assert result.source_metadata.reliability_hint == 0.6
    end
  end

  describe "normalize/2 with :structured type" do
    test "stringifies keys and preserves structure" do
      content = %{"revenue" => 1_000_000, "year" => 2025}
      inputs = [%{type: :structured, content: content, origin: "annual_report"}]
      assert {:ok, [result]} = normalize(inputs)

      assert result.original_type == :structured
      assert result.structured_data["revenue"] == 1_000_000
      assert result.structured_data["year"] == 2025
      assert result.source_metadata.reliability_hint == 0.8
    end
  end

  describe "normalize/2 with :unstructured type" do
    test "normalizes binary text content" do
      inputs = [%{type: :unstructured, content: "Raw document text content.", origin: "doc"}]
      assert {:ok, [result]} = normalize(inputs)

      assert result.original_type == :unstructured
      assert result.normalized_text == "Raw document text content."
      assert result.source_metadata.reliability_hint == 0.3
    end
  end

  describe "normalize/2 with :evidence type" do
    test "extracts evidence fields from map content" do
      content = %{description: "Legal compliance check", evidence_type: "legal", data: %{status: "clean"}}
      inputs = [%{type: :evidence, content: content, origin: "legal_review"}]
      assert {:ok, [result]} = normalize(inputs)

      assert result.original_type == :evidence
      assert result.structured_data["evidence_type"] == "legal"
      assert result.structured_data["description"] == "Legal compliance check"
      assert result.source_metadata.reliability_hint == 0.7
    end
  end

  # ---------------------------------------------------------------------------
  # normalize/2 - edge cases
  # ---------------------------------------------------------------------------

  describe "normalize/2 edge cases" do
    test "handles empty input list" do
      assert {:ok, []} = normalize([])
    end

    test "returns error for input missing :type" do
      inputs = [%{content: "No type here"}]
      assert {:error, {:invalid_input, _details}} = normalize(inputs)
    end

    test "returns error for input missing :content" do
      inputs = [%{type: :text}]
      assert {:error, {:invalid_input, _details}} = normalize(inputs)
    end

    test "returns error for invalid type atom" do
      inputs = [%{type: :invalid_type, content: "test"}]
      assert {:error, {:invalid_input, _details}} = normalize(inputs)
    end

    test "normalizes multiple inputs preserving order" do
      inputs = [
        %{type: :text, content: "First", origin: "a"},
        %{type: :text, content: "Second", origin: "b"},
        %{type: :text, content: "Third", origin: "c"}
      ]

      assert {:ok, results} = normalize(inputs)
      assert length(results) == 3
      assert Enum.at(results, 0).normalized_text == "First"
      assert Enum.at(results, 1).normalized_text == "Second"
      assert Enum.at(results, 2).normalized_text == "Third"
    end

    test "uses reference_time when no timestamp is provided" do
      inputs = [%{type: :text, content: "No timestamp", origin: "src"}]
      assert {:ok, [result]} = normalize(inputs)
      assert result.temporal_marker == @reference_time
    end

    test "parses ISO 8601 timestamp from input" do
      inputs = [%{type: :text, content: "test", timestamp: "2025-06-15T10:00:00Z", origin: "src"}]
      assert {:ok, [result]} = normalize(inputs)
      assert result.temporal_marker == ~U[2025-06-15 10:00:00Z]
    end

    test "accepts DateTime struct as timestamp" do
      ts = ~U[2025-03-01 08:30:00Z]
      inputs = [%{type: :text, content: "test", timestamp: ts, origin: "src"}]
      assert {:ok, [result]} = normalize(inputs)
      assert result.temporal_marker == ts
    end
  end

  # ---------------------------------------------------------------------------
  # deduplicate/1
  # ---------------------------------------------------------------------------

  describe "deduplicate/1" do
    test "merges inputs with identical content hashes" do
      # Build two inputs with the same content -> same hash
      # Disable dedup to get both, then test deduplicate/1 manually
      {:ok, [a, _b]} =
        normalize(
          [
            %{type: :text, content: "Identical content", origin: "src1"},
            %{type: :text, content: "Identical content", origin: "src2"}
          ],
          deduplicate: false
        )

      # Force same content_hash for test
      b = %{a | id: "b", source_metadata: %{a.source_metadata | origin: "src2", provenance_chain: ["src2"]}}

      result = InputNormalizer.deduplicate([a, b])
      assert length(result) == 1

      merged = hd(result)
      assert length(merged.source_metadata.provenance_chain) == 2
      assert "src1" in merged.source_metadata.provenance_chain
      assert "src2" in merged.source_metadata.provenance_chain
    end

    test "averages reliability hints when merging" do
      {:ok, [base]} = normalize([%{type: :text, content: "test", origin: "s1"}])

      a = %{base | source_metadata: %{base.source_metadata | reliability_hint: 0.4, provenance_chain: ["s1"]}}
      b = %{base | id: "b", source_metadata: %{base.source_metadata | reliability_hint: 0.8, provenance_chain: ["s2"]}}

      [merged] = InputNormalizer.deduplicate([a, b])
      assert_in_delta merged.source_metadata.reliability_hint, 0.6, 0.001
    end

    test "keeps earliest temporal marker when merging" do
      {:ok, [base]} = normalize([%{type: :text, content: "test", origin: "s1"}])

      early = ~U[2025-01-01 00:00:00Z]
      late = ~U[2026-01-01 00:00:00Z]

      a = %{base | temporal_marker: late, source_metadata: %{base.source_metadata | provenance_chain: ["s1"]}}
      b = %{base | id: "b", temporal_marker: early, source_metadata: %{base.source_metadata | provenance_chain: ["s2"]}}

      [merged] = InputNormalizer.deduplicate([a, b])
      assert merged.temporal_marker == early
    end

    test "preserves unique inputs" do
      {:ok, normalized} =
        normalize([
          %{type: :text, content: "Unique content A", origin: "s1"},
          %{type: :text, content: "Unique content B", origin: "s2"}
        ])

      result = InputNormalizer.deduplicate(normalized)
      assert length(result) == 2
    end
  end

  # ---------------------------------------------------------------------------
  # extract_temporal_markers/1
  # ---------------------------------------------------------------------------

  describe "extract_temporal_markers/1" do
    test "extracts ISO 8601 dates" do
      text = "Filed on 2025-03-15 and updated 2025-06-01."
      result = InputNormalizer.extract_temporal_markers(text)
      assert length(result) == 2
      assert ~U[2025-03-15 00:00:00Z] in result
      assert ~U[2025-06-01 00:00:00Z] in result
    end

    test "extracts ISO 8601 datetimes" do
      text = "Event at 2025-03-15T14:30:00Z was recorded."
      result = InputNormalizer.extract_temporal_markers(text)
      assert ~U[2025-03-15 14:30:00Z] in result
    end

    test "extracts European date format (DD.MM.YYYY)" do
      text = "Registered on 15.03.2025 in Prague."
      result = InputNormalizer.extract_temporal_markers(text)
      assert length(result) >= 1
      assert ~U[2025-03-15 00:00:00Z] in result
    end

    test "extracts European date format with slashes (DD/MM/YYYY)" do
      text = "Date: 15/03/2025"
      result = InputNormalizer.extract_temporal_markers(text)
      assert ~U[2025-03-15 00:00:00Z] in result
    end

    test "returns empty list for text without dates" do
      assert InputNormalizer.extract_temporal_markers("No dates here.") == []
    end

    test "deduplicates and sorts results" do
      text = "Date 2025-06-01 appears twice: 2025-06-01 and earlier 2025-01-01."
      result = InputNormalizer.extract_temporal_markers(text)
      assert result == Enum.uniq(result)
      assert result == Enum.sort(result, {:asc, DateTime})
    end
  end

  # ---------------------------------------------------------------------------
  # Reliability hints and freshness
  # ---------------------------------------------------------------------------

  describe "reliability hints by source type" do
    test "assigns correct reliability hints per type" do
      types_and_hints = [
        {:structured, 0.8},
        {:evidence, 0.7},
        {:osint_finding, 0.6},
        {:text, 0.4},
        {:unstructured, 0.3}
      ]

      for {type, expected_hint} <- types_and_hints do
        content =
          case type do
            :osint_finding -> %{title: "t", description: "d"}
            :structured -> %{"key" => "value"}
            :evidence -> %{description: "desc", evidence_type: "legal"}
            _ -> "text content"
          end

        {:ok, [result]} = normalize([%{type: type, content: content, origin: "src"}])
        assert result.source_metadata.reliability_hint == expected_hint, "Expected #{expected_hint} for #{type}"
      end
    end
  end

  describe "freshness calculation" do
    test "freshness is 1.0 for current timestamp" do
      inputs = [%{type: :text, content: "test", timestamp: @reference_time, origin: "src"}]
      assert {:ok, [result]} = normalize(inputs)
      assert_in_delta result.source_metadata.freshness, 1.0, 0.001
    end

    test "freshness decreases for older timestamps" do
      old_time = DateTime.add(@reference_time, -180 * 86_400, :second)
      inputs = [%{type: :text, content: "test", timestamp: old_time, origin: "src"}]
      assert {:ok, [result]} = normalize(inputs)
      assert result.source_metadata.freshness < 0.5
    end
  end

  # ---------------------------------------------------------------------------
  # Content hash determinism
  # ---------------------------------------------------------------------------

  describe "content hash determinism" do
    test "same content produces same hash" do
      {:ok, [a]} = normalize([%{type: :text, content: "Deterministic content", origin: "src"}])
      {:ok, [b]} = normalize([%{type: :text, content: "Deterministic content", origin: "src"}])
      assert a.content_hash == b.content_hash
    end

    test "different content produces different hash" do
      {:ok, [a]} = normalize([%{type: :text, content: "Content A", origin: "src"}])
      {:ok, [b]} = normalize([%{type: :text, content: "Content B", origin: "src"}])
      refute a.content_hash == b.content_hash
    end
  end
end
