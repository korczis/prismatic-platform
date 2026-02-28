defmodule Prismatic.CzechCrawler.SourcesTest do
  @moduledoc """
  Comprehensive test suite for Czech Crawler Sources module.

  Tests source configuration, validation, URL building, and priority management.
  """

  use ExUnit.Case, async: true

  alias Prismatic.CzechCrawler.Sources

  describe "get_config/1" do
    test "returns valid configuration for justice source" do
      assert {:ok, config} = Sources.get_config("justice")

      assert config.name == "Czech Justice System"
      assert config.base_url == "https://rozhodnuti.justice.cz/api/opendata"
      assert config.rate_limit == nil
      assert config.value == 5
      assert :court_decisions in config.data_types
      assert config.update_frequency == :daily
    end

    test "returns valid configuration for ares source" do
      assert {:ok, config} = Sources.get_config("ares")

      assert config.name == "ARES Business Registry"
      assert config.base_url == "https://ares.gov.cz"
      assert config.rate_limit == 500
      assert config.value == 5
      assert :companies in config.data_types
      assert config.update_frequency == :daily
    end

    test "returns error for unknown source" do
      assert {:error, :source_not_found} = Sources.get_config("unknown_source")
    end
  end

  describe "list_sources/0" do
    test "returns all configured sources" do
      sources = Sources.list_sources()

      assert is_map(sources)
      assert Map.has_key?(sources, "justice")
      assert Map.has_key?(sources, "ares")
      assert Map.has_key?(sources, "tax_admin")
      assert Map.has_key?(sources, "cuzk")
      assert Map.has_key?(sources, "open_data")

      assert map_size(sources) == 5
    end
  end

  describe "list_by_priority/0" do
    test "returns sources sorted by value score descending" do
      sources = Sources.list_by_priority()

      assert is_list(sources)

      # Extract value scores
      values = Enum.map(sources, fn {_name, config} -> config.value end)

      # Should be sorted descending
      assert values == Enum.sort(values, :desc)

      # Justice and ARES should be at top (value 5)
      top_sources = Enum.take(sources, 2)
      top_names = Enum.map(top_sources, fn {name, _config} -> name end)

      assert "justice" in top_names
      assert "ares" in top_names
    end
  end

  describe "get_sources_by_type/1" do
    test "returns sources containing legal data types" do
      sources = Sources.get_sources_by_type(:court_decisions)

      assert Map.has_key?(sources, "justice")
      refute Map.has_key?(sources, "ares")
    end

    test "returns sources containing corporate data types" do
      sources = Sources.get_sources_by_type(:companies)

      assert Map.has_key?(sources, "ares")
      refute Map.has_key?(sources, "justice")
    end

    test "returns empty map for non-existent data type" do
      sources = Sources.get_sources_by_type(:non_existent_type)

      assert sources == %{}
    end
  end

  describe "build_url/3" do
    test "builds URL for justice daily decisions" do
      params = %{year: 2025, month: 11, day: 5}

      assert {:ok, url} = Sources.build_url("justice", :decisions, params)
      assert url == "https://rozhodnuti.justice.cz/api/opendata/2025/11/5"
    end

    test "builds URL for ares swagger endpoint" do
      assert {:ok, url} = Sources.build_url("ares", :swagger, %{})
      assert url == "https://ares.gov.cz/swagger-ui/"
    end

    test "returns error for unknown source" do
      assert {:error, :source_not_found} = Sources.build_url("unknown", :endpoint, %{})
    end

    test "returns error for unknown endpoint" do
      assert {:error, :endpoint_not_found} = Sources.build_url("justice", :unknown, %{})
    end
  end

  describe "get_rate_limit/1" do
    test "returns rate limit for ARES" do
      assert {:ok, 500} = Sources.get_rate_limit("ares")
    end

    test "returns nil for justice (no limit)" do
      assert {:ok, nil} = Sources.get_rate_limit("justice")
    end

    test "returns error for unknown source" do
      assert {:error, :source_not_found} = Sources.get_rate_limit("unknown")
    end
  end

  describe "validate_source/1" do
    test "validates all existing sources successfully" do
      sources = ["justice", "ares", "tax_admin", "cuzk", "open_data"]

      Enum.each(sources, fn source ->
        assert {:ok, :valid} = Sources.validate_source(source)
      end)
    end

    test "returns error for unknown source" do
      assert {:error, :source_not_found} = Sources.validate_source("unknown")
    end
  end

  describe "get_sources_needing_update/0" do
    test "returns sources based on update frequency" do
      sources = Sources.get_sources_needing_update()

      # Should include daily sources (justice, ares, open_data)
      assert Map.has_key?(sources, "justice")
      assert Map.has_key?(sources, "ares")
      assert Map.has_key?(sources, "open_data")

      # Weekly sources depend on current day
      # Monthly sources depend on current date
      # This is simplified logic for testing
    end
  end
end
