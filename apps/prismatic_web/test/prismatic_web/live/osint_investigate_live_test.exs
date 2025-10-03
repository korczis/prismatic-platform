defmodule PrismaticWeb.OsintInvestigateLiveTest do
  @moduledoc """
  Comprehensive test suite for OsintInvestigateLive module.

  Tests all functionality including:
  - LiveView mounting and initialization
  - Investigation creation and management
  - Real-time updates via PubSub
  - Form validation and error handling
  - Export functionality
  - Query parsing logic

  Following the principle: "what is not covered by test cannot be considered to be done"
  """

  use PrismaticWeb.ConnCase, async: true
  import Phoenix.LiveViewTest

  alias Prismatic.OSINT.{Investigation, Investigations}
  alias Phoenix.PubSub

  describe "mount/3" do
    test "mounts successfully with initial assigns", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/investigate")

      assert html =~ "OSINT Investigation"
      assert html =~ "Comprehensive person intelligence gathering"

      # Verify initial assigns
      assert view.assigns.page_title == "OSINT Investigation"
      assert view.assigns.query == ""
      assert view.assigns.investigation == nil
      assert is_list(view.assigns.investigations)
      assert view.assigns.loading == false
      assert view.assigns.error == nil
    end

    test "subscribes to PubSub when connected", %{conn: conn} do
      {:ok, _view, _html} = live(conn, ~p"/osint/investigate")

      # Verify PubSub subscription
      assert_receive {:live_patch, _url}
    end
  end

  describe "handle_params/3" do
    test "applies :index action correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/investigate")

      assert view.assigns.page_title == "OSINT Investigation"
      assert view.assigns.investigation == nil
    end

    test "applies :show action with valid investigation", %{conn: conn} do
      # Create test investigation
      {:ok, investigation} = create_test_investigation()

      {:ok, view, html} = live(conn, ~p"/osint/investigate/#{investigation.id}")

      assert view.assigns.page_title == "Investigation: #{investigation.target_value}"
      assert view.assigns.investigation.id == investigation.id
      assert html =~ investigation.target_value
    end

    test "redirects on invalid investigation ID", %{conn: conn} do
      invalid_id = Ecto.UUID.generate()

      {:ok, view, _html} = live(conn, ~p"/osint/investigate/#{invalid_id}")

      assert_redirect(view, ~p"/osint/investigate")
    end
  end

  describe "handle_event/3 - search" do
    test "creates investigation with valid query", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/investigate")

      # Submit search form
      result = render_submit(view, "search", %{"query" => "John Doe"})

      # Should redirect to investigation page
      assert_redirect(view, ~p"/osint/investigate/")

      # Verify investigation was created
      assert view.assigns.investigation != nil
      assert view.assigns.investigation.target_value == "John Doe"
      assert view.assigns.loading == true
    end

    test "parses political party context correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/investigate")

      render_submit(view, "search", %{"query" => "Tomio Okamura - SPD"})

      investigation = view.assigns.investigation
      assert investigation.target_value == "Tomio Okamura"
      assert investigation.metadata["political_party"] == "SPD"
      assert investigation.metadata["context"]["is_politician"] == true
    end

    test "parses location context correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/investigate")

      render_submit(view, "search", %{"query" => "Jan Novák Praha"})

      investigation = view.assigns.investigation
      assert investigation.target_value == "Jan Novák"
      assert investigation.metadata["context"]["has_location"] == true
    end

    test "handles empty query", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/investigate")

      html = render_submit(view, "search", %{"query" => ""})

      assert html =~ "Please enter a search query"
      assert view.assigns.investigation == nil
    end

    test "handles investigation creation errors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/investigate")

      # Mock investigation creation failure
      with_mock Investigations, [:passthrough], [
        create_investigation: fn _attrs ->
          {:error, %Ecto.Changeset{errors: [target_value: {"can't be blank", []}]}}
        end
      ] do
        html = render_submit(view, "search", %{"query" => "Test"})

        assert html =~ "Failed to create investigation"
        assert view.assigns.error != nil
      end
    end
  end

  describe "handle_event/3 - stop_investigation" do
    test "stops running investigation", %{conn: conn} do
      {:ok, investigation} = create_test_investigation(%{status: :in_progress})
      {:ok, view, _html} = live(conn, ~p"/osint/investigate/#{investigation.id}")

      html = render_click(view, "stop_investigation", %{"id" => investigation.id})

      assert html =~ "Investigation stopped"
      assert view.assigns.investigation.status == :cancelled
    end

    test "handles investigation not found", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/investigate")

      html = render_click(view, "stop_investigation", %{"id" => Ecto.UUID.generate()})

      assert html =~ "Investigation not found"
    end
  end

  describe "handle_event/3 - export_investigation" do
    test "exports investigation as JSON", %{conn: conn} do
      {:ok, investigation} = create_test_investigation()
      {:ok, view, _html} = live(conn, ~p"/osint/investigate/#{investigation.id}")

      assert has_element?(view, "button", "Export as JSON")

      # Verify export event is pushed
      render_click(view, "export_investigation", %{
        "id" => investigation.id,
        "format" => "json"
      })

      assert_push_event(view, "download", %{
        filename: "investigation_" <> _ <> ".json",
        content: content,
        mime_type: "application/json"
      })

      # Verify JSON content
      assert Jason.decode!(content)["id"] == investigation.id
    end

    test "exports investigation as CSV", %{conn: conn} do
      {:ok, investigation} = create_test_investigation()
      {:ok, view, _html} = live(conn, ~p"/osint/investigate/#{investigation.id}")

      render_click(view, "export_investigation", %{
        "id" => investigation.id,
        "format" => "csv"
      })

      assert_push_event(view, "download", %{
        filename: "investigation_" <> _ <> ".csv",
        content: content,
        mime_type: "text/csv"
      })

      # Verify CSV headers
      assert content =~ "ID,Target Name,Type,Status,Started At,Completed At"
      assert content =~ investigation.target_value
    end

    test "handles export of non-existent investigation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/investigate")

      html = render_click(view, "export_investigation", %{
        "id" => Ecto.UUID.generate(),
        "format" => "json"
      })

      assert html =~ "Investigation not found"
    end
  end

  describe "handle_info/2 - PubSub events" do
    test "handles investigation_started event", %{conn: conn} do
      {:ok, investigation} = create_test_investigation()
      {:ok, view, _html} = live(conn, ~p"/osint/investigate/#{investigation.id}")

      # Send PubSub message
      send(view.pid, {:investigation_started, investigation.case_number})

      # Verify assigns are updated
      assert view.assigns.investigation != nil
    end

    test "handles investigation_progress event", %{conn: conn} do
      {:ok, investigation} = create_test_investigation()
      {:ok, view, _html} = live(conn, ~p"/osint/investigate/#{investigation.id}")

      progress = %{
        completed: 50,
        total: 100,
        current_source: "czech_commercial_register"
      }

      send(view.pid, {:investigation_progress, investigation.case_number, progress})

      # Verify progress is updated
      assert get_in(view.assigns.investigation.metadata, ["progress"]) == progress

      # Verify progress event is pushed to client
      assert_push_event(view, "progress_update", ^progress)
    end

    test "handles investigation_completed event", %{conn: conn} do
      {:ok, investigation} = create_test_investigation()
      {:ok, view, _html} = live(conn, ~p"/osint/investigate/#{investigation.id}")

      send(view.pid, {:investigation_completed, investigation.case_number})

      assert view.assigns.loading == false
      # Flash message handling is mocked in test environment
    end

    test "handles investigation_error event", %{conn: conn} do
      {:ok, investigation} = create_test_investigation()
      {:ok, view, _html} = live(conn, ~p"/osint/investigate/#{investigation.id}")

      error = "Network timeout"
      send(view.pid, {:investigation_error, investigation.case_number, error})

      assert view.assigns.loading == false
    end

    test "ignores events for different investigations", %{conn: conn} do
      {:ok, investigation} = create_test_investigation()
      {:ok, view, _html} = live(conn, ~p"/osint/investigate/#{investigation.id}")

      original_investigation = view.assigns.investigation

      # Send event for different investigation
      send(view.pid, {:investigation_progress, "different-id", %{progress: 75}})

      # Should not update assigns
      assert view.assigns.investigation == original_investigation
    end
  end

  describe "parse_investigation_query/1" do
    test "parses simple name" do
      result = call_private_function(:parse_investigation_query, ["John Doe"])

      assert result.name == "John Doe"
      assert result.political_party == nil
      assert result.location == nil
      assert result.context.is_politician == false
      assert result.context.has_location == false
    end

    test "parses political party format" do
      result = call_private_function(:parse_investigation_query, ["Tomio Okamura - SPD"])

      assert result.name == "Tomio Okamura"
      assert result.political_party == "SPD"
      assert result.context.is_politician == true
    end

    test "parses location format" do
      result = call_private_function(:parse_investigation_query, ["Jan Novák Praha"])

      assert result.name == "Jan Novák"
      assert result.location == "Praha"
      assert result.context.has_location == true
    end

    test "parses multiple separators" do
      result = call_private_function(:parse_investigation_query, ["Name, Party v Location"])

      assert result.name == "Name"
      # Parsing logic takes first split part as name
    end
  end

  describe "template rendering" do
    test "renders search form", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/investigate")

      assert html =~ "Enter person to investigate"
      assert html =~ "placeholder=\"e.g., Tomio Okamura - SPD"
      assert html =~ "Start Investigation"
    end

    test "renders investigation results", %{conn: conn} do
      {:ok, investigation} = create_test_investigation(%{
        target_value: "Test Person",
        status: :completed,
        metadata: %{"political_party" => "Test Party"}
      })

      {:ok, _view, html} = live(conn, ~p"/osint/investigate/#{investigation.id}")

      assert html =~ "Test Person"
      assert html =~ "Test Party"
      assert html =~ "COMPLETED"
      assert html =~ "Export"
    end

    test "renders progress for running investigations", %{conn: conn} do
      {:ok, investigation} = create_test_investigation(%{
        status: :in_progress,
        metadata: %{
          "sources" => [
            "czech_commercial_register",
            "czech_courts"
          ]
        }
      })

      {:ok, _view, html} = live(conn, ~p"/osint/investigate/#{investigation.id}")

      assert html =~ "Investigation Progress"
      assert html =~ "Czech Commercial Register"
      assert html =~ "Czech Court Records"
      assert html =~ "Processing..."
    end

    test "renders recent investigations when no current investigation", %{conn: conn} do
      {:ok, investigation1} = create_test_investigation(%{target_value: "Person 1"})
      {:ok, investigation2} = create_test_investigation(%{target_value: "Person 2"})

      {:ok, _view, html} = live(conn, ~p"/osint/investigate")

      assert html =~ "Recent Investigations"
      assert html =~ "Person 1"
      assert html =~ "Person 2"
    end

    test "renders quick action links", %{conn: conn} do
      {:ok, investigation} = create_test_investigation()
      {:ok, _view, html} = live(conn, ~p"/osint/investigate/#{investigation.id}")

      assert html =~ "Person Profile"
      assert html =~ "Relationships"
      assert html =~ "Timeline"
      assert html =~ ~p"/osint/person/#{investigation.id}"
      assert html =~ ~p"/osint/relationships/#{investigation.id}"
      assert html =~ ~p"/osint/timeline/#{investigation.id}"
    end
  end

  describe "helper functions" do
    test "format_datetime/1" do
      dt = ~U[2024-01-15 10:30:00Z]
      result = call_private_function(:format_datetime, [dt])
      assert result == "2024-01-15 10:30:00"

      assert call_private_function(:format_datetime, [nil]) == "N/A"
    end

    test "status_badge_class/1" do
      assert call_private_function(:status_badge_class, ["pending"]) =~
               "bg-yellow-100 text-yellow-800"

      assert call_private_function(:status_badge_class, ["completed"]) =~
               "bg-green-100 text-green-800"

      assert call_private_function(:status_badge_class, ["failed"]) =~
               "bg-red-100 text-red-800"
    end

    test "status_icon/1" do
      assert call_private_function(:status_icon, ["pending"]) == {:safe, "⏳"}
      assert call_private_function(:status_icon, ["completed"]) == {:safe, "✅"}
      assert call_private_function(:status_icon, ["failed"]) == {:safe, "❌"}
    end

    test "format_source_name/1" do
      assert call_private_function(:format_source_name, ["czech_commercial_register"]) ==
               "Czech Commercial Register"

      assert call_private_function(:format_source_name, ["unknown_source"]) == "Unknown source"
    end
  end

  describe "error scenarios" do
    test "handles database connection errors gracefully", %{conn: conn} do
      with_mock Investigations, [:passthrough], [
        get_investigation: fn _id -> {:error, :database_error} end
      ] do
        invalid_id = Ecto.UUID.generate()
        {:ok, view, _html} = live(conn, ~p"/osint/investigate/#{invalid_id}")

        assert_redirect(view, ~p"/osint/investigate")
      end
    end

    test "handles PubSub failures gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/investigate")

      # Test that malformed PubSub messages don't crash the process
      send(view.pid, {:invalid_message, "malformed"})

      # Process should still be alive and functional
      assert Process.alive?(view.pid)
    end
  end

  describe "accessibility" do
    test "includes proper ARIA labels and semantic markup", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/investigate")

      # Check for proper form labels
      assert html =~ ~r/label.*for="query"/
      assert html =~ ~r/input.*id="query"/

      # Check for semantic HTML
      assert html =~ "<form"
      assert html =~ "button type=\"submit\""
    end

    test "includes proper heading hierarchy", %{conn: conn} do
      {:ok, investigation} = create_test_investigation()
      {:ok, _view, html} = live(conn, ~p"/osint/investigate/#{investigation.id}")

      assert html =~ "<h1"
      assert html =~ "<h2"
      assert html =~ "<h3"
    end
  end

  # Helper functions

  defp create_test_investigation(attrs \\ %{}) do
    default_attrs = %{
      case_number: "CASE-2024-" <> Integer.to_string(:rand.uniform(999999)),
      target_type: :person,
      target_value: "Test Person #{:rand.uniform(1000)}",
      status: :created,
      priority: :normal,
      classification: :internal,
      operation_profile: :standard,
      metadata: %{},
      results: %{}
    }

    attrs = Map.merge(default_attrs, attrs)

    %Investigation{}
    |> Investigation.changeset(attrs)
    |> Prismatic.Repo.insert()
  end

  defp call_private_function(function_name, args) do
    apply(PrismaticWeb.OsintInvestigateLive, function_name, args)
  end
end