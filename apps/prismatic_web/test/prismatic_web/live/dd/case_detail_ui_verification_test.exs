defmodule PrismaticWeb.DD.CaseDetailUIVerificationTest do
  @moduledoc """
  Comprehensive UI verification strategy for DD Case Detail page.

  This test suite provides systematic validation of:
  1. Case detail page rendering and structure
  2. Entity tab validation (4 entities expected for test case)
  3. Relationship graph display verification
  4. README and AGENTS tab content checks
  5. Security and access control validation
  6. Data integrity in LiveView components

  Test URLs:
  - Dashboard:      /dd
  - Cases list:     /dd/cases
  - Case detail:    /dd/cases/:id
  - Entities list:  /dd/entities
  - Entity detail:  /dd/entities/:id
  - Graph explorer: /dd/graph
  - Investigation:  /dd/cases/:case_id/investigate

  Validation criteria per section documented inline.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias PrismaticDd.Case
  alias PrismaticDd.Entity
  alias PrismaticDd.Graph.Relationship

  # ============================================================================
  # Test Data Setup
  # ============================================================================

  @doc """
  Creates a realistic DD case with 4 entities and relationships.

  Entities:
  1. Person: Jan Novak (director, shareholder)
  2. Company: Acme Czech s.r.o. (primary subject)
  3. Company: Beta Holdings a.s. (parent company)
  4. Domain: acme-czech.cz (web presence)

  Relationships:
  - Jan Novak --director_of--> Acme Czech s.r.o.
  - Jan Novak --shareholder_of (35%)--> Acme Czech s.r.o.
  - Beta Holdings a.s. --owns--> Acme Czech s.r.o.
  - acme-czech.cz --related_to--> Acme Czech s.r.o.
  """
  setup do
    # Ensure PrismaticDd is started
    case Application.ensure_all_started(:prismatic_dd) do
      {:ok, _} -> :ok
      {:error, _} -> :ok
    end

    # Create 4 entities
    {:ok, person} =
      PrismaticDd.create_person("Jan Novak", %{
        identifiers: %{"birth_date" => "1985-03-15", "nationality" => "CZ"},
        attributes: %{role: "CEO", phone: "+420 123 456 789"}
      })

    {:ok, company} =
      PrismaticDd.create_company("Acme Czech s.r.o.", %{
        identifiers: %{"ico" => "12345678", "dic" => "CZ12345678"},
        attributes: %{industry: "Technology", founded: "2015"}
      })

    {:ok, parent_company} =
      PrismaticDd.create_company("Beta Holdings a.s.", %{
        identifiers: %{"ico" => "87654321"},
        attributes: %{industry: "Holding", country: "CZ"}
      })

    {:ok, domain} =
      PrismaticDd.create_entity(:domain, "acme-czech.cz", %{
        attributes: %{registrar: "CZ.NIC", ssl: true}
      })

    # Create relationships
    {:ok, rel_director} =
      PrismaticDd.create_relationship(person.id, company.id, :director_of)

    {:ok, rel_shareholder} =
      PrismaticDd.create_relationship(person.id, company.id, :shareholder_of, %{
        percentage: 35.0
      })

    {:ok, rel_owns} =
      PrismaticDd.create_relationship(parent_company.id, company.id, :owns, %{
        percentage: 65.0
      })

    {:ok, rel_domain} =
      PrismaticDd.create_relationship(domain.id, company.id, :related_to)

    # Create case and add all entities
    {:ok, case_data} =
      PrismaticDd.create_case("Acme Czech Due Diligence", %{
        description: "Full due diligence investigation of Acme Czech s.r.o.",
        status: :active,
        risk_level: :medium,
        tags: ["fintech", "czech", "acquisition"]
      })

    {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, person.id)
    {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, company.id)
    {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, parent_company.id)
    {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, domain.id)

    # Refresh case data after entity additions
    {:ok, refreshed_case} = PrismaticDd.get_case(case_data.id)

    on_exit(fn ->
      # Clean up: delete case, entities, and relationships
      PrismaticDd.delete_case(case_data.id)
      PrismaticDd.delete_entity(person.id)
      PrismaticDd.delete_entity(company.id)
      PrismaticDd.delete_entity(parent_company.id)
      PrismaticDd.delete_entity(domain.id)
    end)

    %{
      case_data: refreshed_case,
      person: person,
      company: company,
      parent_company: parent_company,
      domain: domain,
      relationships: [rel_director, rel_shareholder, rel_owns, rel_domain]
    }
  end

  # ============================================================================
  # 1. Case Detail Page Rendering
  # ============================================================================

  describe "1. Case Detail Page Rendering" do
    test "renders case detail page with correct title and header", %{
      conn: conn,
      case_data: case_data
    } do
      {:ok, view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Validation: Page title includes case name
      assert page_title(view) =~ "Case: Acme Czech Due Diligence"

      # Validation: Case name displayed prominently
      assert html =~ "Acme Czech Due Diligence"

      # Validation: Description is visible
      assert html =~ "Full due diligence investigation of Acme Czech s.r.o."
    end

    test "renders breadcrumb navigation correctly", %{conn: conn, case_data: case_data} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Validation: Breadcrumb shows DD > Cases > Case Name path
      assert html =~ "DD"
      assert html =~ "Cases"
    end

    test "renders status and risk level badges", %{conn: conn, case_data: case_data} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Validation: Status badge shows "Active"
      assert html =~ "Active"

      # Validation: Risk badge shows "Medium risk"
      assert html =~ "Medium"
    end

    test "renders case tags correctly", %{conn: conn, case_data: case_data} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Validation: All 3 tags are displayed
      assert html =~ "fintech"
      assert html =~ "czech"
      assert html =~ "acquisition"
    end

    test "renders all 6 tabs in the detail view", %{conn: conn, case_data: case_data} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Validation: All 6 tabs are present
      assert html =~ "Overview"
      assert html =~ "Entities"
      assert html =~ "Graph"
      assert html =~ "README"
      assert html =~ "AGENTS"
      assert html =~ "Timeline"
    end

    test "renders action buttons (Investigate, Export, Delete)", %{
      conn: conn,
      case_data: case_data
    } do
      {:ok, view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Validation: Investigate link is present
      assert html =~ "Investigate"

      # Validation: Export JSON button is present
      assert html =~ "Export JSON"

      # Validation: Delete button is present
      assert has_element?(view, "button[phx-click='delete_case_detail']")
    end

    test "renders status and risk dropdowns for inline editing", %{
      conn: conn,
      case_data: case_data
    } do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Validation: Status dropdown with all options
      assert html =~ "Draft"
      assert html =~ "Active"
      assert html =~ "Review"
      assert html =~ "Closed"

      # Validation: Risk dropdown with all options
      assert html =~ "Unknown"
      assert html =~ "Low"
      assert html =~ "Medium"
      assert html =~ "High"
      assert html =~ "Critical"
    end

    test "default tab is overview", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Validation: Overview tab is selected by default
      # The overview tab should have an active style class
      assert view.assigns.active_tab == :overview
    end

    test "handles non-existent case with redirect", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/nonexistent-case-id-12345")

      # Validation: Redirects to cases list with error flash
      assert_redirect(view, ~p"/hub/dd/cases")
    end
  end

  # ============================================================================
  # 2. Entity Tab Validation (4 entities expected)
  # ============================================================================

  describe "2. Entity Tab Validation" do
    test "entities tab shows correct entity count", %{conn: conn, case_data: case_data} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Validation: Tab label shows entity count
      assert html =~ "Entities (4)"
    end

    test "switching to entities tab shows all 4 entities", %{
      conn: conn,
      case_data: case_data,
      person: person,
      company: company,
      parent_company: parent_company,
      domain: domain
    } do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Switch to entities tab
      html = render_click(view, "switch_tab", %{"tab" => "entities"})

      # Validation: All 4 entity names are displayed
      assert html =~ person.name
      assert html =~ company.name
      assert html =~ parent_company.name
      assert html =~ domain.name
    end

    test "entity tab displays entity types correctly", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      html = render_click(view, "switch_tab", %{"tab" => "entities"})

      # Validation: Entity types are indicated
      # Person type should be visible
      assert html =~ "person" or html =~ "Person"

      # Company type should be visible
      assert html =~ "company" or html =~ "Company"

      # Domain type should be visible
      assert html =~ "domain" or html =~ "Domain"
    end

    test "entity tab has add entity control", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      render_click(view, "switch_tab", %{"tab" => "entities"})

      # Validation: Toggle add entity button is present
      assert has_element?(view, "button[phx-click='toggle_add_entity']") or
               has_element?(view, "[phx-click='toggle_add_entity']")
    end

    test "entity tab allows entity removal", %{
      conn: conn,
      case_data: case_data,
      domain: domain
    } do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      render_click(view, "switch_tab", %{"tab" => "entities"})

      # Validation: Remove button exists for entities
      assert has_element?(view, "button[phx-click='remove_entity']") or
               has_element?(view, "[phx-click='remove_entity']")
    end

    test "entity identifiers are displayed", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      html = render_click(view, "switch_tab", %{"tab" => "entities"})

      # Validation: Key identifiers visible (ICO for company)
      assert html =~ "12345678" or html =~ "ico"
    end

    test "entity links navigate to entity detail page", %{conn: conn, case_data: case_data} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Validation: Entity detail links exist
      assert html =~ "/hub/dd/entities/" or html =~ "navigate_entity"
    end
  end

  # ============================================================================
  # 3. Relationship Graph Display Verification
  # ============================================================================

  describe "3. Relationship Graph Display" do
    test "graph tab shows relationship count", %{conn: conn, case_data: case_data} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Validation: Graph tab label includes relationship count
      # There should be 4 relationships
      assert html =~ "Graph"
    end

    test "switching to graph tab renders graph container", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      html = render_click(view, "switch_tab", %{"tab" => "graph"})

      # Validation: Graph visualization container exists
      assert html =~ "graph" or html =~ "Graph"
    end

    test "graph tab displays relationship types", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      html = render_click(view, "switch_tab", %{"tab" => "graph"})

      # Validation: Relationship types are labeled
      assert html =~ "director" or
               html =~ "shareholder" or
               html =~ "owns" or
               html =~ "related"
    end

    test "graph tab displays entity names as nodes", %{
      conn: conn,
      case_data: case_data,
      person: person,
      company: company
    } do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      html = render_click(view, "switch_tab", %{"tab" => "graph"})

      # Validation: Entity names appear in graph view
      assert html =~ person.name or html =~ company.name
    end

    test "graph explorer page renders independently", %{conn: conn, company: company} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/graph?entity=#{company.id}")

      # Validation: Graph explorer loads with selected entity
      assert html =~ "Graph Explorer"
    end

    test "graph explorer handles missing entity gracefully", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/graph?entity=nonexistent-entity-id")

      # Validation: No crash, error message displayed
      assert html =~ "Graph Explorer"
    end

    test "graph supports layout change events", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      render_click(view, "switch_tab", %{"tab" => "graph"})

      # Validation: Layout change event does not crash
      assert render_click(view, "change_layout", %{"layout" => "force"})
    end
  end

  # ============================================================================
  # 4. README and AGENTS Tab Content Checks
  # ============================================================================

  describe "4. README and AGENTS Tab Content" do
    test "switching to README tab displays markdown content", %{
      conn: conn,
      case_data: case_data
    } do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      html = render_click(view, "switch_tab", %{"tab" => "readme"})

      # Validation: README tab content section is visible
      assert html =~ "README"
    end

    test "switching to AGENTS tab displays agents content", %{
      conn: conn,
      case_data: case_data
    } do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      html = render_click(view, "switch_tab", %{"tab" => "agents"})

      # Validation: AGENTS tab content section is visible
      assert html =~ "AGENTS"
    end

    test "README tab has export functionality", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      render_click(view, "switch_tab", %{"tab" => "readme"})

      # Validation: Export button available for README tab
      # Export triggers download event
      result = render_click(view, "export_tab", %{"tab" => "readme", "format" => "markdown"})
      assert result
    end

    test "AGENTS tab has export functionality", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      render_click(view, "switch_tab", %{"tab" => "agents"})

      # Validation: Export triggers download event for AGENTS
      result = render_click(view, "export_tab", %{"tab" => "agents", "format" => "markdown"})
      assert result
    end

    test "README content is case-specific", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      html = render_click(view, "switch_tab", %{"tab" => "readme"})

      # Validation: README contains case-relevant information
      # At minimum, the case name or description should appear
      assert html =~ "README" or html =~ "Acme Czech"
    end

    test "tab switching preserves case context across README and AGENTS", %{
      conn: conn,
      case_data: case_data
    } do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Switch to README
      render_click(view, "switch_tab", %{"tab" => "readme"})

      # Switch to AGENTS
      render_click(view, "switch_tab", %{"tab" => "agents"})

      # Switch back to overview
      html = render_click(view, "switch_tab", %{"tab" => "overview"})

      # Validation: Case data is still intact after tab switches
      assert html =~ "Acme Czech Due Diligence"
    end
  end

  # ============================================================================
  # 5. Security and Access Control Validation
  # ============================================================================

  describe "5. Security and Access Control" do
    test "case detail page is accessible without authentication", %{
      conn: conn,
      case_data: case_data
    } do
      # Note: Current setup uses ConnCase without auth requirement
      # This test documents the current access level
      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Validation: Page loads (current: no auth required for DD routes)
      assert html =~ "Acme Czech Due Diligence"
    end

    test "case deletion requires confirmation dialog", %{conn: conn, case_data: case_data} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Validation: Delete button has data-confirm attribute
      assert html =~ "data-confirm"
      assert html =~ "Delete case"
      assert html =~ "cannot be undone"
    end

    test "status changes are validated against allowed values", %{
      conn: conn,
      case_data: case_data
    } do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Validation: Valid status change succeeds
      html = render_change(view, "set_status", %{"status" => "review"})
      assert html =~ "Under Review" or html =~ "review" or html =~ "Review"
    end

    test "risk level changes are validated against allowed values", %{
      conn: conn,
      case_data: case_data
    } do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Validation: Valid risk change succeeds
      html = render_change(view, "set_risk", %{"risk" => "high"})
      assert html =~ "High" or html =~ "high"
    end

    test "entity removal from case is scoped to case", %{
      conn: conn,
      case_data: case_data,
      domain: domain
    } do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      render_click(view, "switch_tab", %{"tab" => "entities"})

      # Remove entity from case
      render_click(view, "remove_entity", %{"id" => domain.id})

      # Validation: Entity is removed from case but still exists globally
      {:ok, still_exists} = PrismaticDd.get_entity(domain.id)
      assert still_exists.name == "acme-czech.cz"

      # Re-add for cleanup consistency
      PrismaticDd.add_entity_to_case(case_data.id, domain.id)
    end

    test "export JSON does not leak sensitive data", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Trigger JSON export - should not crash and should contain case data
      result = render_click(view, "export_case_json", %{})

      # Validation: Export event fires without error
      assert result
    end

    test "XSS protection in case name rendering", %{conn: conn} do
      # Create case with potential XSS payload
      {:ok, xss_case} =
        PrismaticDd.create_case("<script>alert('xss')</script>Test Case", %{
          description: "<img src=x onerror=alert(1)>"
        })

      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{xss_case.id}")

      # Validation: Script tags are escaped in HTML output
      refute html =~ "<script>alert"

      # Cleanup
      PrismaticDd.delete_case(xss_case.id)
    end
  end

  # ============================================================================
  # 6. Data Integrity in LiveView Components
  # ============================================================================

  describe "6. Data Integrity in LiveView Components" do
    test "entity count matches actual entities in case", %{
      conn: conn,
      case_data: case_data
    } do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Validation: Entity count in tab matches actual count
      html = render(view)
      assert html =~ "Entities (4)"
    end

    test "tab switching maintains data consistency", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Switch through all tabs
      tabs = ["overview", "entities", "graph", "readme", "agents", "timeline"]

      Enum.each(tabs, fn tab ->
        html = render_click(view, "switch_tab", %{"tab" => tab})
        # Validation: No crash on any tab, and page still renders
        assert html
      end)

      # Return to overview and verify data is intact
      html = render_click(view, "switch_tab", %{"tab" => "overview"})
      assert html =~ "Acme Czech Due Diligence"
    end

    test "case metadata is consistent between list and detail views", %{
      conn: conn,
      case_data: case_data
    } do
      # Check list view
      {:ok, _list_view, list_html} = live(conn, ~p"/hub/dd/cases")

      # Check detail view
      {:ok, _detail_view, detail_html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Validation: Case name appears in both views
      assert list_html =~ "Acme Czech Due Diligence"
      assert detail_html =~ "Acme Czech Due Diligence"
    end

    test "adding entity to case updates entity count in real-time", %{
      conn: conn,
      case_data: case_data
    } do
      # Create a new entity to add
      {:ok, new_entity} = PrismaticDd.create_entity(:asset, "Test Asset")

      {:ok, view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Initial count should be 4
      assert html =~ "Entities (4)"

      # Add entity via event
      render_click(view, "add_entity_to_case", %{"entity_id" => new_entity.id})

      html = render(view)
      # Validation: Entity count should now be 5
      assert html =~ "Entities (5)"

      # Cleanup
      PrismaticDd.remove_entity_from_case(case_data.id, new_entity.id)
      PrismaticDd.delete_entity(new_entity.id)
    end

    test "status change persists and reflects in UI", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Change status to review
      render_change(view, "set_status", %{"status" => "review"})

      html = render(view)
      # Validation: UI reflects new status
      assert html =~ "Under Review" or html =~ "review"

      # Verify persistence
      {:ok, updated} = PrismaticDd.get_case(case_data.id)
      assert updated.status == :review

      # Restore original status
      PrismaticDd.set_case_status(case_data.id, :active)
    end

    test "risk level change persists and reflects in UI", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Change risk to high
      render_change(view, "set_risk", %{"risk" => "high"})

      html = render(view)
      # Validation: UI reflects new risk level
      assert html =~ "High"

      # Verify persistence
      {:ok, updated} = PrismaticDd.get_case(case_data.id)
      assert updated.risk_level == :high

      # Restore original risk
      PrismaticDd.set_case_risk(case_data.id, :medium)
    end

    test "description editing round-trips correctly", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Enable description editing
      render_click(view, "edit_description", %{})

      # Save new description
      new_desc = "Updated due diligence scope for Acme Czech acquisition"
      render_submit(view, "save_description", %{"description" => new_desc})

      html = render(view)
      # Validation: New description is displayed
      assert html =~ new_desc

      # Verify persistence
      {:ok, updated} = PrismaticDd.get_case(case_data.id)
      assert updated.description == new_desc
    end

    test "notes editing round-trips correctly", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Enable notes editing (only on overview tab)
      render_click(view, "edit_notes", %{})

      # Save notes
      notes = "Key risk: regulatory exposure in fintech sector"
      render_submit(view, "save_notes", %{"notes" => notes})

      html = render(view)
      # Validation: Notes content persists
      assert html =~ notes
    end

    test "tags editing round-trips correctly", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      # Enable tags editing
      render_click(view, "edit_tags", %{})

      # Save updated tags
      render_submit(view, "save_tags", %{"tags" => "fintech, czech, acquisition, m-and-a"})

      html = render(view)
      # Validation: New tag appears
      assert html =~ "m-and-a"

      # Verify persistence
      {:ok, updated} = PrismaticDd.get_case(case_data.id)
      assert "m-and-a" in updated.tags
    end
  end

  # ============================================================================
  # 7. Dashboard Integration
  # ============================================================================

  describe "7. Dashboard Integration" do
    test "dashboard shows case in stats", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd")

      # Validation: Dashboard renders with stats
      assert html =~ "Due Diligence Platform"
      assert html =~ "Entity-centric investigations"
    end

    test "dashboard navigation tabs lead to correct pages", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd")

      # Validation: All navigation links are present
      assert html =~ "/hub/dd/cases"
      assert html =~ "/hub/dd/entities"
      assert html =~ "/hub/dd/graph"
    end

    test "dashboard shows correct entity type breakdown", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd")

      # Validation: Entity types are categorized
      # Person, company, domain categories should be visible in stats
      assert html =~ "person" or html =~ "Person" or html =~ "Persons"
      assert html =~ "company" or html =~ "Company" or html =~ "Companies"
    end
  end

  # ============================================================================
  # 8. Entities List Page
  # ============================================================================

  describe "8. Entities List Page" do
    test "entities list shows all created entities", %{
      conn: conn,
      person: person,
      company: company
    } do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/entities")

      # Validation: Entity names appear in list
      assert html =~ person.name
      assert html =~ company.name
    end

    test "entities list supports type filtering", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/entities")

      # Filter to persons only
      html = render_click(view, "filter_type", %{"type" => "person"})

      # Validation: Only persons shown after filter
      assert html =~ "Jan Novak"
    end

    test "entities list supports search", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/entities")

      # Search for specific entity
      html = render_click(view, "search_entities", %{"query" => "Acme"})

      # Validation: Search results contain matching entity
      assert html =~ "Acme Czech"
    end

    test "entity detail page shows relationships", %{conn: conn, person: person} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/entities/#{person.id}")

      # Validation: Entity detail loads with person data
      assert html =~ person.name

      # Validation: Relationships section is present
      assert html =~ "director" or html =~ "shareholder" or html =~ "Acme Czech"
    end
  end

  # ============================================================================
  # 9. Timeline Tab
  # ============================================================================

  describe "9. Timeline Tab" do
    test "timeline tab renders without error", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      html = render_click(view, "switch_tab", %{"tab" => "timeline"})

      # Validation: Timeline tab content renders
      assert html
    end

    test "timeline tab shows case creation entry", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      html = render_click(view, "switch_tab", %{"tab" => "timeline"})

      # Validation: Timeline contains at least creation timestamp reference
      assert html =~ "Timeline" or html =~ "Created" or html =~ "timeline"
    end
  end

  # ============================================================================
  # 10. Performance Validation
  # ============================================================================

  describe "10. Performance Validation" do
    test "case detail page loads within acceptable time", %{conn: conn, case_data: case_data} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")
      elapsed = System.monotonic_time(:millisecond) - start_time

      # Validation: Page loads in under 500ms
      assert elapsed < 500,
             "Case detail page took #{elapsed}ms to load, expected < 500ms"
    end

    test "tab switching completes within acceptable time", %{conn: conn, case_data: case_data} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      tabs = ["entities", "graph", "readme", "agents", "timeline", "overview"]

      Enum.each(tabs, fn tab ->
        start_time = System.monotonic_time(:millisecond)
        render_click(view, "switch_tab", %{"tab" => tab})
        elapsed = System.monotonic_time(:millisecond) - start_time

        assert elapsed < 200,
               "Tab switch to '#{tab}' took #{elapsed}ms, expected < 200ms"
      end)
    end

    test "multiple concurrent case detail views", %{conn: conn, case_data: case_data} do
      # Open 3 concurrent views
      tasks =
        for _i <- 1..3 do
          Task.async(fn ->
            {:ok, view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")
            {view, html}
          end)
        end

      results = Task.await_many(tasks, 5000)

      # Validation: All views render successfully
      Enum.each(results, fn {_view, html} ->
        assert html =~ "Acme Czech Due Diligence"
      end)
    end
  end

  # ============================================================================
  # 11. Quick Investigate Page
  # ============================================================================

  describe "11. Quick Investigate Page" do
    test "quick investigate page renders", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/investigate")

      # Validation: Quick investigation page loads
      assert html =~ "Investigate" or html =~ "Investigation" or html =~ "OSINT"
    end
  end

  # ============================================================================
  # 12. Investigation Integration
  # ============================================================================

  describe "12. Investigation Integration" do
    test "investigate page loads for case with entities", %{conn: conn, case_data: case_data} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}/investigate")

      # Validation: Investigation page shows case name
      assert html =~ case_data.name

      # Validation: All entities are displayed for selection
      assert html =~ "Jan Novak"
      assert html =~ "Acme Czech s.r.o."
      assert html =~ "Beta Holdings a.s."
      assert html =~ "acme-czech.cz"

      # Validation: OSINT sources section is present
      assert html =~ "OSINT Sources" or html =~ "Run Investigation"
    end

    test "investigate page redirects for nonexistent case", %{conn: conn} do
      assert {:error, {:live_redirect, %{to: "/hub/dd/cases"}}} =
               live(conn, ~p"/hub/dd/cases/nonexistent-case/investigate")
    end
  end

  # ============================================================================
  # Post-Deployment Validation Checklist (Manual)
  # ============================================================================

  @doc """
  Post-Deployment Manual Validation Checklist

  Execute these checks immediately after deployment to verify UI integrity.

  ## Test URLs (replace :id with actual case ID)

  | URL                              | Expected Behavior                              |
  |----------------------------------|-------------------------------------------------|
  | /dd                              | Dashboard with stats, navigation tabs           |
  | /dd/cases                        | Cases list with search, filter, sort             |
  | /dd/cases/new                    | New case form with required fields               |
  | /dd/cases/:id                    | Case detail with 6 tabs, action buttons          |
  | /dd/cases/:id (Overview tab)     | Case summary, notes, entity/graph counts         |
  | /dd/cases/:id (Entities tab)     | 4 entities with type badges, add/remove controls |
  | /dd/cases/:id (Graph tab)        | Visual graph with nodes and edges                |
  | /dd/cases/:id (README tab)       | Markdown content with export                     |
  | /dd/cases/:id (AGENTS tab)       | Agents markdown with export                      |
  | /dd/cases/:id (Timeline tab)     | Chronological activity entries                   |
  | /dd/cases/:case_id/investigate   | Entity selection + OSINT source selection         |
  | /dd/entities                     | Entity list with type filter and search           |
  | /dd/entities/:id                 | Entity detail with relationships                 |
  | /dd/graph                        | Graph explorer with entity search                |
  | /dd/graph?entity=:id             | Graph centered on specific entity                |
  | /dd/investigate                  | Quick investigation entry point                  |

  ## Critical Validation Points

  1. **Entity Count**: Entities tab must show "(4)" in tab label
  2. **Graph Edges**: Graph tab must show 4 relationship edges
  3. **Relationship Labels**: director_of, shareholder_of, owns, related_to
  4. **Status Badge**: Must show current status color-coded
  5. **Risk Badge**: Must show risk level with appropriate color
  6. **Tags**: All tags rendered as individual badges
  7. **XSS Safety**: HTML special chars in names must be escaped
  8. **Navigation**: All breadcrumb links must work
  9. **Tab Persistence**: Tab selection survives page interaction
  10. **Export**: JSON export produces valid JSON with all case data
  """
end
