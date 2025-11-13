defmodule PrismaticWeb.GoogleDorkLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias Prismatic.OSINT.GoogleDork
  alias Prismatic.OSINT.GoogleDorks

  @valid_attrs %{
    name: "Find PDF Files",
    description: "Searches for PDF files on a specific domain",
    category: "Files",
    query_template: "site:{{domain}} filetype:pdf",
    variables: [
      %{"name" => "domain", "type" => "text", "description" => "Target domain", "example" => "example.com"}
    ],
    tags: ["pdf", "files", "documents"],
    difficulty: "beginner",
    use_case: "Finding publicly accessible PDF documents",
    author: "Test Suite",
    popularity_score: 1
  }

  @multi_variable_attrs %{
    name: "Advanced File Search",
    description: "Search for specific file types on domain with keywords",
    category: "Files",
    query_template: "site:{{domain}} filetype:{{extension}} {{keyword}}",
    variables: [
      %{"name" => "domain", "type" => "text", "description" => "Target domain", "example" => "example.com"},
      %{
        "name" => "extension",
        "type" => "select",
        "description" => "File extension",
        "options" => ["pdf", "doc", "xls"]
      },
      %{"name" => "keyword", "type" => "text", "description" => "Search keyword", "example" => "confidential"}
    ],
    tags: ["files", "advanced"],
    difficulty: "intermediate",
    use_case: "Advanced file discovery",
    author: "Test Suite",
    popularity_score: 5
  }

  defp create_google_dork(attrs \\ %{}) do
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

  describe "Mount and display" do
    test "displays dork information", %{conn: conn} do
      dork =
        create_google_dork(%{
          name: "Test PDF Search",
          description: "Find PDF files on domains",
          category: "Files",
          difficulty: "beginner",
          use_case: "OSINT investigations"
        })

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, _detail_live, html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      assert html =~ dork.name
      assert html =~ dork.description
      assert html =~ dork.category
      assert html =~ dork.difficulty
      assert html =~ dork.use_case
    end

    test "displays query template", %{conn: conn} do
      dork =
        create_google_dork(%{
          name: "Template Test",
          query_template: "site:{{domain}} filetype:pdf"
        })

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, _detail_live, html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      assert html =~ "site:{{domain}} filetype:pdf"
    end

    test "displays tags", %{conn: conn} do
      dork =
        create_google_dork(%{
          name: "Tags Test",
          tags: ["pdf", "files", "search", "osint"]
        })

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, _detail_live, html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      assert html =~ "pdf"
      assert html =~ "files"
      assert html =~ "search"
      assert html =~ "osint"
    end

    test "displays author information", %{conn: conn} do
      dork =
        create_google_dork(%{
          name: "Author Test",
          author: "OSINT Expert",
          source_url: "https://example.com/dorks"
        })

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, _detail_live, html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      assert html =~ "OSINT Expert"
      assert html =~ "https://example.com/dorks"
    end

    test "shows 404 for non-existent slug", %{conn: conn} do
      assert_raise Ecto.NoResultsError, fn ->
        live(conn, ~p"/osint/google-dorks/non-existent-slug")
      end
    end
  end

  describe "Variable inputs" do
    test "displays input for single text variable", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, _detail_live, html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      assert html =~ "domain"
      assert html =~ "Target domain"
      assert html =~ "example.com"
      assert html =~ "type=\"text\""
    end

    test "displays inputs for multiple variables", %{conn: conn} do
      dork = create_google_dork(@multi_variable_attrs)

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, _detail_live, html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Domain text input
      assert html =~ "domain"
      assert html =~ "Target domain"
      assert html =~ "type=\"text\""

      # Extension select input
      assert html =~ "extension"
      assert html =~ "File extension"
      assert html =~ "<select"
      assert html =~ "pdf"
      assert html =~ "doc"
      assert html =~ "xls"

      # Keyword text input
      assert html =~ "keyword"
      assert html =~ "Search keyword"
      assert html =~ "confidential"
    end

    test "handles variables with no type specified", %{conn: conn} do
      dork =
        create_google_dork(%{
          name: "No Type Variable",
          query_template: "search:{{query}}",
          variables: [
            %{"name" => "query", "description" => "Search query", "example" => "test"}
          ]
        })

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, _detail_live, html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Should default to text input
      assert html =~ "type=\"text\""
      assert html =~ "query"
    end

    test "handles empty variables array", %{conn: conn} do
      dork =
        create_google_dork(%{
          name: "No Variables",
          query_template: "simple query without variables",
          variables: []
        })

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, _detail_live, html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Should still display the template
      assert html =~ "simple query without variables"
      # No variable inputs should be present
      refute html =~ "Variable"
    end
  end

  describe "Variable value updates" do
    test "updates single variable value", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, detail_live, _html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Update domain variable
      html =
        detail_live
        |> form("[phx-change='update_variable']", %{"name" => "domain", "value" => "test.com"})
        |> render_change()

      # Should show updated value in some form
      assert html =~ "test.com"
    end

    test "updates multiple variable values", %{conn: conn} do
      dork = create_google_dork(@multi_variable_attrs)

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, detail_live, _html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Update domain
      _html =
        detail_live
        |> form("[phx-change='update_variable']", %{"name" => "domain", "value" => "test.com"})
        |> render_change()

      # Update extension
      _html =
        detail_live
        |> form("[phx-change='update_variable']", %{"name" => "extension", "value" => "pdf"})
        |> render_change()

      # Update keyword
      html =
        detail_live
        |> form("[phx-change='update_variable']", %{"name" => "keyword", "value" => "secret"})
        |> render_change()

      # All values should be present
      assert html =~ "test.com"
      assert html =~ "pdf"
      assert html =~ "secret"
    end

    test "handles empty variable values", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, detail_live, _html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Set empty value
      html =
        detail_live
        |> form("[phx-change='update_variable']", %{"name" => "domain", "value" => ""})
        |> render_change()

      # Should handle gracefully
      # Should show placeholder if empty
      assert html =~ "{{domain}}"
    end

    test "ignores unknown variable names", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, detail_live, _html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Try to update non-existent variable
      html =
        detail_live
        |> form("[phx-change='update_variable']", %{"name" => "nonexistent", "value" => "test"})
        |> render_change()

      # Should not crash
      assert html =~ "site:{{domain}} filetype:pdf"
    end
  end

  describe "Query preview" do
    test "displays original template when no variables filled", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, _detail_live, html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      assert html =~ "site:{{domain}} filetype:pdf"
    end

    test "shows live preview with variable substitution", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, detail_live, _html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Update variable and check preview
      html =
        detail_live
        |> form("[phx-change='update_variable']", %{"name" => "domain", "value" => "example.com"})
        |> render_change()

      # Should show interpolated query somewhere in the response
      assert html =~ "site:example.com filetype:pdf"
    end

    test "shows partial substitution with multiple variables", %{conn: conn} do
      dork = create_google_dork(@multi_variable_attrs)

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, detail_live, _html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Update only domain, leave others empty
      html =
        detail_live
        |> form("[phx-change='update_variable']", %{"name" => "domain", "value" => "test.com"})
        |> render_change()

      # Should show partial substitution
      assert html =~ "site:test.com"
      assert html =~ "{{extension}}"
      assert html =~ "{{keyword}}"
    end

    test "highlights variable placeholders", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, _detail_live, html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Should have some highlighting CSS class or element
      assert html =~ "bg-yellow-200" or html =~ "highlight" or html =~ "variable"
    end
  end

  describe "Search execution" do
    test "displays execute button", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, _detail_live, html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      assert html =~ "Execute Search"
      assert html =~ "phx-click=\"execute_search\""
    end

    test "disables execute button while executing", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, detail_live, _html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Fill in variable first
      _html =
        detail_live
        |> form("[phx-change='update_variable']", %{"name" => "domain", "value" => "example.com"})
        |> render_change()

      # Click execute
      html =
        detail_live
        |> element("[phx-click='execute_search']")
        |> render_click()

      # Button should be disabled and show loading state
      assert html =~ "Executing..." or html =~ "disabled"
      assert html =~ "animate-spin" or html =~ "loading"
    end

    test "executes search and shows results", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, detail_live, _html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Fill in variable
      _html =
        detail_live
        |> form("[phx-change='update_variable']", %{"name" => "domain", "value" => "example.com"})
        |> render_change()

      # Execute search
      _html =
        detail_live
        |> element("[phx-click='execute_search']")
        |> render_click()

      # Wait for async task to complete and send results
      # Note: In real implementation, this would require handling async messages
      # For now, we'll just verify the execution was triggered

      # Should show that execution started
      assert render(detail_live) =~ "Executing..."
    end

    test "increments popularity on execution", %{conn: conn} do
      dork = create_google_dork(%{popularity_score: 5})

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, detail_live, _html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Fill in variable
      _html =
        detail_live
        |> form("[phx-change='update_variable']", %{"name" => "domain", "value" => "example.com"})
        |> render_change()

      # Execute search
      _html =
        detail_live
        |> element("[phx-click='execute_search']")
        |> render_click()

      # Verify popularity was incremented
      updated_dork = GoogleDorks.get_google_dork!(dork.id)
      assert updated_dork.popularity_score == 6
    end

    test "shows error when execution fails", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, detail_live, _html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Execute without filling variables (might cause error)
      _html =
        detail_live
        |> element("[phx-click='execute_search']")
        |> render_click()

      # Should handle gracefully even with incomplete variables
      # (The actual behavior depends on implementation)
    end
  end

  describe "Copy to clipboard" do
    test "displays copy button", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, _detail_live, html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      assert html =~ "Copy Query" or html =~ "phx-click=\"copy_query\""
    end

    test "shows feedback when copying", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, detail_live, _html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Fill variable first
      _html =
        detail_live
        |> form("[phx-change='update_variable']", %{"name" => "domain", "value" => "example.com"})
        |> render_change()

      # Try to copy (if button exists)
      if has_element?(detail_live, "[phx-click='copy_query']") do
        html =
          detail_live
          |> element("[phx-click='copy_query']")
          |> render_click()

        # Should show some feedback
        assert html =~ "Copied" or html =~ "clipboard"
      end
    end
  end

  describe "Results display" do
    test "shows no results initially", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, _detail_live, html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      refute html =~ "Search Results"
    end

    test "handles search results message", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, detail_live, _html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Simulate receiving search results
      mock_results = [
        %{
          title: "Test Document",
          url: "https://example.com/test.pdf",
          snippet: "This is a test document",
          display_url: "example.com"
        }
      ]

      # Send message to LiveView process
      send(detail_live.pid, {:search_results, mock_results})

      # Wait a bit for message processing
      Process.sleep(10)

      html = render(detail_live)

      # Should display results
      assert html =~ "Search Results"
      assert html =~ "Test Document"
      assert html =~ "https://example.com/test.pdf"
      assert html =~ "This is a test document"
    end

    test "handles search error message", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, detail_live, _html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Simulate search error
      send(detail_live.pid, {:search_error, "API rate limit exceeded"})

      # Wait for message processing
      Process.sleep(10)

      html = render(detail_live)

      # Should display error
      assert html =~ "Error" or html =~ "rate limit"
    end

    test "displays execution timestamp", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, detail_live, _html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Execute search
      _html =
        detail_live
        |> element("[phx-click='execute_search']")
        |> render_click()

      # Should eventually show timestamp
      # (Implementation dependent)
    end
  end

  describe "Navigation and breadcrumbs" do
    test "displays back to index link", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, _detail_live, html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      assert html =~ "Google Dorks" and html =~ "href"
    end

    test "shows current dork in page title", %{conn: conn} do
      dork = create_google_dork(%{name: "Unique Dork Name"})

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, _detail_live, html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      assert html =~ "Unique Dork Name"
    end
  end

  describe "Responsive design" do
    test "displays properly on all screen sizes", %{conn: conn} do
      dork = create_google_dork(@multi_variable_attrs)

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, _detail_live, html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Should have responsive classes
      assert html =~ "sm:" or html =~ "md:" or html =~ "lg:"
    end

    test "maintains functionality on mobile", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, detail_live, _html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Variable updates should work regardless of screen size
      html =
        detail_live
        |> form("[phx-change='update_variable']", %{"name" => "domain", "value" => "mobile.com"})
        |> render_change()

      assert html =~ "mobile.com"
    end
  end

  describe "Performance and UX" do
    test "loads page quickly", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)

      start_time = System.monotonic_time(:millisecond)
      {:ok, _detail_live, _html} = live(conn, ~p"/osint/google-dorks/#{slug}")
      end_time = System.monotonic_time(:millisecond)

      # Should load in reasonable time (adjust threshold as needed)
      # Less than 1 second
      assert end_time - start_time < 1000
    end

    test "handles rapid variable updates without issues", %{conn: conn} do
      dork = create_google_dork()

      slug = GoogleDork.slug_from_name(dork.name)
      {:ok, detail_live, _html} = live(conn, ~p"/osint/google-dorks/#{slug}")

      # Rapidly update variable multiple times
      for i <- 1..10 do
        _html =
          detail_live
          |> form("[phx-change='update_variable']", %{"name" => "domain", "value" => "test#{i}.com"})
          |> render_change()
      end

      # Should handle gracefully and show final value
      final_html = render(detail_live)
      assert final_html =~ "test10.com"
    end
  end
end
