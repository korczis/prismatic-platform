defmodule PrismaticDd.Sources.CzechSourcesTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Sources.CzechSources

  describe "ares_url/1" do
    test "generates correct ARES URL for ICO" do
      assert CzechSources.ares_url("27074358") ==
               "https://ares.gov.cz/ekonomicky-subjekt/27074358"
    end
  end

  describe "justice_url/1" do
    test "generates correct Justice.cz URL for ICO" do
      assert CzechSources.justice_url("27074358") ==
               "https://or.justice.cz/ias/ui/rejstrik-firma?ico=27074358"
    end
  end

  describe "podnikatel_url/1" do
    test "generates correct Podnikatel.cz URL for ICO" do
      assert CzechSources.podnikatel_url("27074358") ==
               "https://www.podnikatel.cz/profil/27074358"
    end
  end

  describe "firmy_url/1" do
    test "generates correct Firmy.cz URL for ICO" do
      assert CzechSources.firmy_url("27074358") ==
               "https://www.firmy.cz/detail/27074358"
    end
  end

  describe "all_sources/1" do
    test "returns all source URLs for ICO" do
      sources = CzechSources.all_sources("27074358")

      assert sources.ares == "https://ares.gov.cz/ekonomicky-subjekt/27074358"

      assert sources.justice ==
               "https://or.justice.cz/ias/ui/rejstrik-firma?ico=27074358"

      assert sources.podnikatel == "https://www.podnikatel.cz/profil/27074358"
      assert sources.firmy == "https://www.firmy.cz/detail/27074358"
    end
  end

  describe "source_metadata/1" do
    test "returns correct metadata for ARES" do
      metadata = CzechSources.source_metadata(:ares)

      assert metadata.name == "ARES"
      assert metadata.description == "Official Czech Business Register"
      assert metadata.type == :official
    end

    test "returns correct metadata for Justice.cz" do
      metadata = CzechSources.source_metadata(:justice)

      assert metadata.name == "Justice.cz"
      assert metadata.description == "Czech Court Register"
      assert metadata.type == :official
    end

    test "returns correct metadata for Podnikatel.cz" do
      metadata = CzechSources.source_metadata(:podnikatel)

      assert metadata.name == "Podnikatel.cz"
      assert metadata.description == "Business Information Aggregator"
      assert metadata.type == :commercial
    end

    test "returns correct metadata for Firmy.cz" do
      metadata = CzechSources.source_metadata(:firmy)

      assert metadata.name == "Firmy.cz"
      assert metadata.description == "Czech Company Directory"
      assert metadata.type == :commercial
    end
  end
end
