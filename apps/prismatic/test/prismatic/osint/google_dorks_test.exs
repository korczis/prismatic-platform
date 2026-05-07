defmodule Prismatic.OSINT.GoogleDorksTest do
  doctest Prismatic.OSINT.GoogleDorks

  use Prismatic.DataCase

  alias Prismatic.OSINT.{GoogleDork, GoogleDorks}

  @valid_attrs %{
    name: "Test Dork",
    description: "A test Google Dork",
    category: "Testing",
    query_template: "site:{{domain}} test",
    variables: [
      %{
        "name" => "domain",
        "type" => "text",
        "description" => "Target domain",
        "example" => "test.com"
      }
    ],
    tags: ["test", "example"],
    difficulty: "beginner",
    use_case: "Testing purposes",
    author: "Test Suite",
    popularity_score: 1
  }

  @invalid_attrs %{
    name: nil,
    query_template: nil
  }

  describe "list_google_dorks/0" do
    test "returns all google_dorks" do
      google_dork = google_dork_fixture()
      assert GoogleDorks.list_google_dorks() == [google_dork]
    end
  end

  describe "list_google_dorks/1 with pagination" do
    test "returns paginated results" do
      _dork1 = google_dork_fixture(%{name: "First Dork", popularity_score: 100})
      _dork2 = google_dork_fixture(%{name: "Second Dork", popularity_score: 90})
      _dork3 = google_dork_fixture(%{name: "Third Dork", popularity_score: 80})

      {dorks, pagination} = GoogleDorks.list_google_dorks(page: 1, per_page: 2)

      assert length(dorks) == 2
      assert pagination.total == 3
      assert pagination.page == 1
      assert pagination.per_page == 2
      assert pagination.total_pages == 2
    end

    test "applies search filter" do
      _dork1 = google_dork_fixture(%{name: "PDF Search", description: "Find PDF files"})
      _dork2 = google_dork_fixture(%{name: "Login Search", description: "Find login pages"})

      {dorks, _pagination} = GoogleDorks.list_google_dorks(search: "PDF")

      assert length(dorks) == 1
      assert List.first(dorks).name == "PDF Search"
    end

    test "applies category filter" do
      _dork1 = google_dork_fixture(%{name: "Security Dork", category: "Security"})
      _dork2 = google_dork_fixture(%{name: "Files Dork", category: "Files"})

      {dorks, _pagination} = GoogleDorks.list_google_dorks(category: "Security")

      assert length(dorks) == 1
      assert List.first(dorks).category == "Security"
    end

    test "applies difficulty filter" do
      _dork1 = google_dork_fixture(%{name: "Easy Dork", difficulty: "beginner"})
      _dork2 = google_dork_fixture(%{name: "Hard Dork", difficulty: "expert"})

      {dorks, _pagination} = GoogleDorks.list_google_dorks(difficulty: "expert")

      assert length(dorks) == 1
      assert List.first(dorks).difficulty == "expert"
    end

    test "applies tag filter" do
      _dork1 = google_dork_fixture(%{name: "PDF Dork", tags: ["pdf", "files"]})
      _dork2 = google_dork_fixture(%{name: "SQL Dork", tags: ["sql", "database"]})

      {dorks, _pagination} = GoogleDorks.list_google_dorks(tag: "pdf")

      assert length(dorks) == 1
      assert List.first(dorks).name == "PDF Dork"
    end

    test "combines multiple filters" do
      _dork1 =
        google_dork_fixture(%{
          name: "Security PDF Search",
          category: "Security",
          difficulty: "intermediate",
          tags: ["pdf", "security"]
        })

      _dork2 =
        google_dork_fixture(%{
          name: "Files PDF Search",
          category: "Files",
          difficulty: "beginner",
          tags: ["pdf", "files"]
        })

      {dorks, _pagination} =
        GoogleDorks.list_google_dorks(
          category: "Security",
          difficulty: "intermediate",
          tag: "pdf"
        )

      assert length(dorks) == 1
      assert List.first(dorks).name == "Security PDF Search"
    end

    test "returns empty results when no matches" do
      _dork = google_dork_fixture()

      {dorks, pagination} = GoogleDorks.list_google_dorks(search: "nonexistent")

      assert dorks == []
      assert pagination.total == 0
    end
  end

  describe "get_google_dork!/1" do
    test "returns the google_dork with given id" do
      google_dork = google_dork_fixture()
      assert GoogleDorks.get_google_dork!(google_dork.id) == google_dork
    end

    test "raises when google_dork not found" do
      assert_raise Ecto.NoResultsError, fn ->
        GoogleDorks.get_google_dork!(Ecto.UUID.generate())
      end
    end
  end

  describe "get_google_dork_by_slug/1" do
    test "returns the google_dork with matching slug" do
      google_dork = google_dork_fixture(%{name: "Find PDF Files"})
      assert GoogleDorks.get_google_dork_by_slug("find-pdf-files") == google_dork
    end

    test "returns nil when slug not found" do
      assert GoogleDorks.get_google_dork_by_slug("nonexistent-slug") == nil
    end
  end

  describe "create_google_dork/1" do
    test "with valid data creates a google_dork" do
      assert {:ok, %GoogleDork{} = google_dork} = GoogleDorks.create_google_dork(@valid_attrs)
      assert google_dork.name == "Test Dork"
      assert google_dork.description == "A test Google Dork"
      assert google_dork.category == "Testing"
      assert google_dork.query_template == "site:{{domain}} test"
      assert google_dork.tags == ["test", "example"]
      assert google_dork.difficulty == "beginner"
      assert google_dork.popularity_score == 1
    end

    test "with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = GoogleDorks.create_google_dork(@invalid_attrs)
    end

    test "validates required fields" do
      {:error, changeset} = GoogleDorks.create_google_dork(%{})
      assert %{name: ["can't be blank"]} = errors_on(changeset)
      assert %{query_template: ["can't be blank"]} = errors_on(changeset)
    end
  end

  describe "update_google_dork/2" do
    test "with valid data updates the google_dork" do
      google_dork = google_dork_fixture()
      update_attrs = %{name: "Updated Name", popularity_score: 50}

      assert {:ok, %GoogleDork{} = google_dork} =
               GoogleDorks.update_google_dork(google_dork, update_attrs)

      assert google_dork.name == "Updated Name"
      assert google_dork.popularity_score == 50
    end

    test "with invalid data returns error changeset" do
      google_dork = google_dork_fixture()

      assert {:error, %Ecto.Changeset{}} =
               GoogleDorks.update_google_dork(google_dork, @invalid_attrs)

      assert google_dork == GoogleDorks.get_google_dork!(google_dork.id)
    end
  end

  describe "delete_google_dork/1" do
    test "deletes the google_dork" do
      google_dork = google_dork_fixture()
      assert {:ok, %GoogleDork{}} = GoogleDorks.delete_google_dork(google_dork)
      assert_raise Ecto.NoResultsError, fn -> GoogleDorks.get_google_dork!(google_dork.id) end
    end
  end

  describe "change_google_dork/1" do
    test "returns a google_dork changeset" do
      google_dork = google_dork_fixture()
      assert %Ecto.Changeset{} = GoogleDorks.change_google_dork(google_dork)
    end
  end

  describe "list_categories/0" do
    test "returns unique categories" do
      _dork1 = google_dork_fixture(%{category: "Security"})
      _dork2 = google_dork_fixture(%{category: "Files"})
      # Duplicate
      _dork3 = google_dork_fixture(%{category: "Security"})

      categories = GoogleDorks.list_categories()
      # Including "Testing" from fixtures
      assert length(categories) == 3
      assert "Security" in categories
      assert "Files" in categories
    end

    test "excludes nil categories" do
      _dork1 = google_dork_fixture(%{category: "Valid"})
      _dork2 = google_dork_fixture(%{category: nil})

      categories = GoogleDorks.list_categories()
      refute nil in categories
    end

    test "returns categories in alphabetical order" do
      _dork1 = google_dork_fixture(%{category: "Zebra"})
      _dork2 = google_dork_fixture(%{category: "Alpha"})

      categories = GoogleDorks.list_categories()
      assert categories == Enum.sort(categories)
    end
  end

  describe "list_tags/0" do
    test "returns unique tags from all dorks" do
      _dork1 = google_dork_fixture(%{tags: ["pdf", "files"]})
      _dork2 = google_dork_fixture(%{tags: ["sql", "database"]})
      # pdf is duplicate
      _dork3 = google_dork_fixture(%{tags: ["pdf", "security"]})

      tags = GoogleDorks.list_tags()
      assert "pdf" in tags
      assert "files" in tags
      assert "sql" in tags
      assert "database" in tags
      assert "security" in tags
    end

    test "returns tags in alphabetical order" do
      _dork1 = google_dork_fixture(%{tags: ["zebra", "alpha", "beta"]})

      tags = GoogleDorks.list_tags()
      assert tags == Enum.sort(tags)
    end
  end

  describe "increment_popularity/1" do
    test "increments popularity score by 1" do
      google_dork = google_dork_fixture(%{popularity_score: 10})

      assert {:ok, updated_dork} = GoogleDorks.increment_popularity(google_dork)
      assert updated_dork.popularity_score == 11
    end

    test "handles popularity score of 0" do
      google_dork = google_dork_fixture(%{popularity_score: 0})

      assert {:ok, updated_dork} = GoogleDorks.increment_popularity(google_dork)
      assert updated_dork.popularity_score == 1
    end
  end

  # Helper function to create google_dork fixtures
  defp google_dork_fixture(attrs \\ %{}) do
    attrs =
      @valid_attrs
      |> Map.merge(attrs)
      |> ensure_unique_name()

    {:ok, google_dork} = GoogleDorks.create_google_dork(attrs)
    google_dork
  end

  defp ensure_unique_name(attrs) do
    name = Map.get(attrs, :name, "Test Dork")
    unique_name = "#{name}_#{System.unique_integer([:positive])}"
    Map.put(attrs, :name, unique_name)
  end
end
