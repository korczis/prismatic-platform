defmodule Prismatic.OSINT.SourceNormalizerTest do
  @moduledoc """
  Tests for the OSINT Source Normalizer module.

  Tests URL canonicalization, domain similarity detection, source merging,
  and quality scoring functionality.
  """

  use ExUnit.Case, async: true

  alias Prismatic.OSINT.SourceNormalizer

  describe "normalize_url/1" do
    test "normalizes scheme to lowercase" do
      assert SourceNormalizer.normalize_url("HTTP://example.com") =~ "https://example.com"
      assert SourceNormalizer.normalize_url("HTTPS://example.com") == "https://example.com"
    end

    test "removes www prefix" do
      assert SourceNormalizer.normalize_url("https://www.example.com") == "https://example.com"
      assert SourceNormalizer.normalize_url("http://www.test.org/path") =~ "test.org"
    end

    test "removes trailing slashes" do
      assert SourceNormalizer.normalize_url("https://example.com/") == "https://example.com"

      assert SourceNormalizer.normalize_url("https://example.com/path/") ==
               "https://example.com/path"
    end

    test "sorts query parameters alphabetically" do
      result = SourceNormalizer.normalize_url("https://example.com?b=2&a=1")
      assert result == "https://example.com?a=1&b=2"
    end

    test "removes tracking parameters" do
      result =
        SourceNormalizer.normalize_url(
          "https://example.com?page=1&utm_source=email&utm_medium=social"
        )

      assert result == "https://example.com?page=1"
    end

    test "removes fbclid and gclid" do
      result = SourceNormalizer.normalize_url("https://example.com?id=123&fbclid=abc&gclid=xyz")
      assert result == "https://example.com?id=123"
    end

    test "handles nil and empty strings" do
      assert SourceNormalizer.normalize_url(nil) == ""
      assert SourceNormalizer.normalize_url("") == ""
    end

    test "adds https scheme if missing" do
      assert SourceNormalizer.normalize_url("example.com") == "https://example.com"
      assert SourceNormalizer.normalize_url("//example.com") == "https://example.com"
    end

    test "preserves path correctly" do
      assert SourceNormalizer.normalize_url("https://example.com/path/to/page") ==
               "https://example.com/path/to/page"
    end

    test "removes fragments" do
      assert SourceNormalizer.normalize_url("https://example.com#section") ==
               "https://example.com"
    end
  end

  describe "extract_domain/1" do
    test "extracts domain from full URL" do
      assert SourceNormalizer.extract_domain("https://www.linkedin.com/in/user") == "linkedin.com"
      assert SourceNormalizer.extract_domain("http://api.example.org/v1") == "api.example.org"
    end

    test "removes www prefix" do
      assert SourceNormalizer.extract_domain("https://www.facebook.com") == "facebook.com"
    end

    test "handles plain domain input" do
      assert SourceNormalizer.extract_domain("linkedin") == "linkedin"
      assert SourceNormalizer.extract_domain("example.com") == "example.com"
    end

    test "handles nil and empty strings" do
      assert SourceNormalizer.extract_domain(nil) == ""
      assert SourceNormalizer.extract_domain("") == ""
    end
  end

  describe "calculate_domain_similarity/2" do
    test "returns 1.0 for identical domains" do
      assert SourceNormalizer.calculate_domain_similarity("linkedin.com", "linkedin.com") == 1.0
    end

    test "returns 1.0 for www variants" do
      assert SourceNormalizer.calculate_domain_similarity("linkedin.com", "www.linkedin.com") ==
               1.0

      assert SourceNormalizer.calculate_domain_similarity("www.facebook.com", "facebook.com") ==
               1.0
    end

    test "returns high similarity for minor typos" do
      similarity = SourceNormalizer.calculate_domain_similarity("linkedin.com", "linkdin.com")
      assert similarity >= 0.85
    end

    test "returns low similarity for different domains" do
      similarity = SourceNormalizer.calculate_domain_similarity("google.com", "facebook.com")
      assert similarity < 0.5
    end

    test "handles empty strings" do
      assert SourceNormalizer.calculate_domain_similarity("", "example.com") == 0.0
      assert SourceNormalizer.calculate_domain_similarity("example.com", "") == 0.0
    end

    test "handles non-string input" do
      assert SourceNormalizer.calculate_domain_similarity(nil, "example.com") == 0.0
      assert SourceNormalizer.calculate_domain_similarity("example.com", nil) == 0.0
    end

    test "applies variant bonus for mobile/api variants" do
      similarity1 =
        SourceNormalizer.calculate_domain_similarity("mobile.example.com", "m.example.com")

      similarity2 = SourceNormalizer.calculate_domain_similarity("random1.com", "random2.com")
      assert similarity1 >= similarity2
    end
  end

  describe "merge_duplicate_sources/1" do
    test "returns empty map for empty list" do
      assert SourceNormalizer.merge_duplicate_sources([]) == %{}
    end

    test "returns single source with aliases for single item list" do
      source = %{
        id: "src_1",
        source_name: "LinkedIn",
        official_url: "https://linkedin.com",
        reliability: "High"
      }

      result = SourceNormalizer.merge_duplicate_sources([source])
      assert result.id == "src_1"
      assert result.aliases == []
    end

    test "merges multiple sources selecting highest quality as canonical" do
      sources = [
        %{
          id: "src_1",
          source_name: "LinkedIn Basic",
          official_url: "https://www.linkedin.com",
          source_type: "Community",
          reliability: "Medium"
        },
        %{
          id: "src_2",
          source_name: "LinkedIn Professional",
          official_url: "https://linkedin.com",
          source_type: "Commercial",
          reliability: "High",
          api_url: "https://api.linkedin.com"
        }
      ]

      result = SourceNormalizer.merge_duplicate_sources(sources)
      assert result.merged_count == 2
      assert is_float(result.quality_score)
      assert is_list(result.aliases)
      assert result.merged_at != nil
    end

    test "preserves aliases from merged sources" do
      sources = [
        %{
          id: "src_1",
          source_name: "Main Source",
          official_url: "https://main.com",
          reliability: "High"
        },
        %{
          id: "src_2",
          source_name: "Alias Source",
          official_url: "https://alias.com",
          reliability: "Low"
        }
      ]

      result = SourceNormalizer.merge_duplicate_sources(sources)
      assert !Enum.empty?(result.aliases)
    end
  end

  describe "assign_quality_score/1" do
    test "adds quality_score to source" do
      source = %{
        source_type: "Government Registry",
        reliability: "High",
        status: "Active"
      }

      result = SourceNormalizer.assign_quality_score(source)
      assert Map.has_key?(result, :quality_score)
      assert is_float(result.quality_score)
      assert result.quality_score >= 0.0 and result.quality_score <= 1.0
    end

    test "scores government sources higher" do
      govt_source = %{source_type: "Government Registry", reliability: "High"}
      community_source = %{source_type: "Community", reliability: "Medium"}

      govt_result = SourceNormalizer.assign_quality_score(govt_source)
      community_result = SourceNormalizer.assign_quality_score(community_source)

      assert govt_result.quality_score > community_result.quality_score
    end
  end

  describe "calculate_quality_score/1" do
    test "returns score between 0 and 1" do
      source = %{
        source_type: "Government",
        reliability: "High",
        status: "Active",
        api_url: "https://api.example.com",
        data_formats: ["JSON", "XML"]
      }

      score = SourceNormalizer.calculate_quality_score(source)
      assert score >= 0.0 and score <= 1.0
    end

    test "handles empty source" do
      score = SourceNormalizer.calculate_quality_score(%{})
      assert score >= 0.0 and score <= 1.0
    end

    test "scores API availability higher" do
      with_api = %{api_url: "https://api.example.com", official_url: "https://example.com"}
      without_api = %{official_url: "https://example.com"}

      assert SourceNormalizer.calculate_quality_score(with_api) >
               SourceNormalizer.calculate_quality_score(without_api)
    end

    test "scores multiple data formats higher" do
      multiple_formats = %{data_formats: ["JSON", "XML", "CSV"]}
      single_format = %{data_formats: ["HTML"]}

      assert SourceNormalizer.calculate_quality_score(multiple_formats) >=
               SourceNormalizer.calculate_quality_score(single_format)
    end
  end

  describe "cluster_similar_sources/2" do
    test "clusters sources by domain similarity" do
      sources = [
        %{id: "1", official_url: "https://linkedin.com"},
        %{id: "2", official_url: "https://www.linkedin.com"},
        %{id: "3", official_url: "https://facebook.com"}
      ]

      clusters = SourceNormalizer.cluster_similar_sources(sources, similarity_threshold: 0.85)
      assert is_list(clusters)
    end

    test "returns empty list for empty input" do
      clusters = SourceNormalizer.cluster_similar_sources([])
      assert clusters == []
    end

    test "respects max_cluster_size option" do
      sources =
        Enum.map(1..20, fn i ->
          %{id: "#{i}", official_url: "https://example#{i}.com"}
        end)

      clusters = SourceNormalizer.cluster_similar_sources(sources, max_cluster_size: 5)
      assert Enum.all?(clusters, fn cluster -> length(cluster) <= 5 end)
    end
  end

  describe "generate_deduplication_report/2" do
    test "generates report with correct statistics" do
      original = Enum.map(1..100, fn i -> %{id: "#{i}"} end)
      deduplicated = Enum.map(1..75, fn i -> %{id: "#{i}"} end)

      report = SourceNormalizer.generate_deduplication_report(original, deduplicated)

      assert report.original_count == 100
      assert report.deduplicated_count == 75
      assert report.duplicates_removed == 25
      assert report.reduction_percentage == 25.0
    end

    test "handles empty inputs" do
      report = SourceNormalizer.generate_deduplication_report([], [])

      assert report.original_count == 0
      assert report.deduplicated_count == 0
      assert report.reduction_percentage == 0.0
    end

    test "includes top duplicates info" do
      original = [%{id: "1"}]

      deduplicated = [
        %{id: "1", merged_count: 5, aliases: ["a", "b"]},
        %{id: "2", merged_count: 3, aliases: ["c"]}
      ]

      report = SourceNormalizer.generate_deduplication_report(original, deduplicated)
      assert is_list(report.top_duplicates)
    end
  end
end
