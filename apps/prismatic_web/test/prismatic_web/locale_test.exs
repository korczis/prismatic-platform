defmodule PrismaticWeb.LocaleTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias PrismaticWeb.Locale

  doctest PrismaticWeb.Locale

  describe "supported_locales/0" do
    test "returns en and cs" do
      assert Locale.supported_locales() == ["en", "cs"]
    end
  end

  describe "default_locale/0" do
    test "returns en" do
      assert Locale.default_locale() == "en"
    end
  end

  describe "valid_locale?/1" do
    test "returns true for supported locales" do
      assert Locale.valid_locale?("en")
      assert Locale.valid_locale?("cs")
    end

    test "returns false for unsupported locales" do
      refute Locale.valid_locale?("de")
      refute Locale.valid_locale?("fr")
      refute Locale.valid_locale?("")
      refute Locale.valid_locale?(nil)
    end
  end

  describe "sanitize/1" do
    test "returns locale if supported" do
      assert Locale.sanitize("en") == "en"
      assert Locale.sanitize("cs") == "cs"
    end

    test "returns default for unsupported locales" do
      assert Locale.sanitize("de") == "en"
      assert Locale.sanitize("") == "en"
      assert Locale.sanitize(nil) == "en"
      assert Locale.sanitize("invalid") == "en"
    end
  end

  describe "resolve_from_session/1" do
    test "returns locale from session map" do
      assert Locale.resolve_from_session(%{"locale" => "cs"}) == "cs"
      assert Locale.resolve_from_session(%{"locale" => "en"}) == "en"
    end

    test "returns default for missing or invalid session locale" do
      assert Locale.resolve_from_session(%{}) == "en"
      assert Locale.resolve_from_session(%{"locale" => "de"}) == "en"
      assert Locale.resolve_from_session(%{"locale" => nil}) == "en"
    end
  end

  describe "label/1" do
    test "returns human-readable labels" do
      assert Locale.label("en") == "English"
      assert Locale.label("cs") == "Čeština"
    end

    test "returns English for unknown locales" do
      assert Locale.label("xx") == "English"
    end
  end

  describe "flag/1" do
    test "returns flag emoji for supported locales" do
      assert Locale.flag("en") == "🇬🇧"
      assert Locale.flag("cs") == "🇨🇿"
    end
  end

  describe "parse_accept_language/1" do
    test "parses simple language tag" do
      assert Locale.parse_accept_language(["cs"]) == "cs"
      assert Locale.parse_accept_language(["en"]) == "en"
    end

    test "parses language with region" do
      assert Locale.parse_accept_language(["cs-CZ"]) == "cs"
      assert Locale.parse_accept_language(["en-US"]) == "en"
    end

    test "parses multiple languages with quality values" do
      assert Locale.parse_accept_language(["cs-CZ,cs;q=0.9,en;q=0.8"]) == "cs"
      assert Locale.parse_accept_language(["en-US,en;q=0.9,cs;q=0.5"]) == "en"
    end

    test "prefers higher quality value" do
      assert Locale.parse_accept_language(["de;q=0.9,cs;q=0.8,en;q=0.7"]) == "cs"
    end

    test "returns nil for unsupported languages" do
      assert Locale.parse_accept_language(["de-DE"]) == nil
      assert Locale.parse_accept_language(["fr,de;q=0.9"]) == nil
    end

    test "returns nil for empty list" do
      assert Locale.parse_accept_language([]) == nil
    end
  end
end
