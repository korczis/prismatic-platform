defmodule PrismaticOsintSources.Adapters.Global.LinkedIn.ProfileExtractorTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.LinkedIn.ProfileExtractor

  @fixture_path Path.join([__DIR__, "fixtures", "sample_profile.html"])

  setup_all do
    %{html: File.read!(@fixture_path)}
  end

  describe "extract_from_html/1" do
    test "extracts core fields from JSON-LD", %{html: html} do
      assert {:ok, profile} = ProfileExtractor.extract_from_html(html)

      assert profile.full_name == "Tomáš Korčák"
      assert profile.headline == "Founder"
      assert profile.location == "Prague, Czechia"
      assert profile.profile_url == "https://www.linkedin.com/in/korczis/"
      assert profile.avatar_url == "https://media.licdn.com/dms/image/fixture-avatar.jpg"
    end

    test "derives current company from worksFor list", %{html: html} do
      {:ok, profile} = ProfileExtractor.extract_from_html(html)
      assert profile.current_company == "Able Security s.r.o."
      assert profile.current_title == "Founder"
    end

    test "captures full experience list with both organizations", %{html: html} do
      {:ok, profile} = ProfileExtractor.extract_from_html(html)
      assert length(profile.experience) == 2
      names = Enum.map(profile.experience, & &1.name)
      assert "Able Security s.r.o." in names
      assert "Prismatic Platform" in names
    end

    test "captures education entries", %{html: html} do
      {:ok, profile} = ProfileExtractor.extract_from_html(html)
      assert [edu] = profile.education
      assert edu.name == "Czech Technical University"
    end

    test "captures connections from visible-DOM fallback", %{html: html} do
      {:ok, profile} = ProfileExtractor.extract_from_html(html)
      assert profile.connections =~ "500+"
    end

    test "falls back to og:title when JSON-LD is absent" do
      html = """
      <html><head>
        <meta property="og:title" content="Jane Doe | LinkedIn">
        <meta property="og:description" content="Engineer at Acme">
        <meta property="og:url" content="https://www.linkedin.com/in/jane-doe/">
      </head><body><h1>Jane Doe</h1></body></html>
      """

      assert {:ok, profile} = ProfileExtractor.extract_from_html(html)
      assert profile.full_name == "Jane Doe"
      assert profile.headline == "Engineer at Acme"
      assert profile.profile_url == "https://www.linkedin.com/in/jane-doe/"
    end

    test "falls back to <title> when og:title is absent" do
      html = "<html><head><title>John Smith — LinkedIn</title></head><body></body></html>"
      assert {:ok, profile} = ProfileExtractor.extract_from_html(html)
      assert profile.full_name == "John Smith"
    end

    test "returns :empty_html error for empty input" do
      assert {:error, :empty_html} = ProfileExtractor.extract_from_html("")
    end

    test "returns :empty_html for non-binary input" do
      assert {:error, :empty_html} = ProfileExtractor.extract_from_html(nil)
    end

    test "returns nil fields gracefully for non-LinkedIn HTML" do
      assert {:ok, profile} = ProfileExtractor.extract_from_html("<html><body>hi</body></html>")
      assert profile.full_name == nil
      assert profile.headline == nil
      assert profile.experience == []
      assert profile.education == []
    end
  end
end
