defmodule PrismaticPlatform.E2E.Investigations.CaseCreationTest do
  @moduledoc """
  E2E tests for Investigation Case Creation workflows.

  Tests cover complete case creation flow from UI form submission
  through validation, persistence, and confirmation.

  ## Test Coverage (15 tests)

  1. Email investigation creation
  2. Business (IČO) investigation creation
  3. Property investigation creation
  4. Form validation (required fields)
  5. Form validation (invalid identifiers)
  6. Duplicate case detection
  7. Case metadata and tagging
  8. Priority selection
  9. Case assignment
  10. Quick creation workflow
  11. Bulk case import
  12. Template-based creation
  13. Related case linking
  14. Advanced options panel
  15. Creation confirmation and redirect
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices.OSINTMocks
  alias PrismaticPlatform.{FixtureLoader, MockServices}

  @moduletag :e2e
  @moduletag :investigations
  @moduletag timeout: 60_000

  setup do
    # Start mock services
    {:ok, mock_server} = MockServices.start_link(log_requests: true)

    # Configure OSINT mocks for lightweight validation
    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 50)

    on_exit(fn ->
      MockServices.stop(mock_server)
    end)

    {:ok, mock_server: mock_server}
  end

  # ==========================================================================
  # Basic Case Creation Tests
  # ==========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :smoke
  test "creates email investigation case", %{session: session} do
    session
    |> visit("/investigations")
    |> assert_has(css("h1", text: "Investigations"))
    |> click(link("New Investigation"))
    |> assert_path("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "target@example.com",
      identifier_type: "email",
      priority: "high",
      description: "Test email investigation"
    })
    |> click_button("Create Investigation")
    |> assert_flash(:success, "Investigation case created successfully")
    |> assert_path("/investigations/:id")
    |> assert_has(css(".case-identifier", text: "target@example.com"))
    |> assert_has(css(".case-type", text: "Email"))
    |> assert_has(css(".case-priority", text: "High"))
    |> assert_has(css(".case-status", text: "Pending"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "creates business (IČO) investigation case", %{session: session} do
    # Configure ARES mock with realistic company data
    OSINTMocks.configure_ares(
      scenario: :success,
      response_data: %{
        ico: "12345678",
        obchodniJmeno: "Test Company s.r.o.",
        sidlo: %{kodStatu: "CZ", nazevObce: "Praha"},
        pravniForma: "Společnost s ručením omezeným"
      }
    )

    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "12345678",
      identifier_type: "ico",
      priority: "normal",
      description: "Czech business investigation"
    })
    |> click_button("Create Investigation")
    |> wait_for_text("Investigation case created", timeout: 5000)
    |> assert_has(css(".case-identifier", text: "12345678"))
    |> assert_has(css(".case-type", text: "IČO"))
    |> assert_has(css(".business-name", text: "Test Company s.r.o."))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "creates property investigation case", %{session: session} do
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "CZ-PR-12345",
      identifier_type: "property_id",
      priority: "low",
      description: "Property ownership investigation"
    })
    |> select_dropdown("#region-select", "Prague")
    |> click_button("Create Investigation")
    |> assert_flash(:success, "Investigation case created successfully")
    |> assert_has(css(".case-identifier", text: "CZ-PR-12345"))
    |> assert_has(css(".case-type", text: "Property"))
    |> assert_has(css(".region", text: "Prague"))
  end

  # ==========================================================================
  # Form Validation Tests
  # ==========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "validates required fields on case creation", %{session: session} do
    session
    |> visit("/investigations/new")
    |> click_button("Create Investigation")
    |> assert_has(css(".field-error", text: "Identifier is required"))
    |> assert_has(css(".field-error", text: "Identifier type is required"))
    |> assert_path("/investigations/new")  # Should stay on form
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "validates email format", %{session: session} do
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "invalid-email",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")
    |> assert_has(css(".field-error", text: "Invalid email format"))
    |> assert_path("/investigations/new")
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "validates IČO format", %{session: session} do
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "123",  # Too short
      identifier_type: "ico"
    })
    |> click_button("Create Investigation")
    |> assert_has(css(".field-error", text: "IČO must be 8 digits"))
    |> assert_path("/investigations/new")
  end

  # ==========================================================================
  # Duplicate Detection Tests
  # ==========================================================================

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "detects duplicate email investigation", %{session: session} do
    # Get existing investigation from fixtures
    existing = FixtureLoader.get_fixture(:investigations, :email_pending)

    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: existing.identifier,
      identifier_type: "email"
    })
    |> click_button("Create Investigation")
    |> assert_has(css(".alert-warning", text: "Similar investigation already exists"))
    |> assert_has(link("View existing investigation"))
    |> click(link("View existing investigation"))
    |> assert_path("/investigations/#{existing.id}")
  end

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "allows duplicate with force flag", %{session: session} do
    existing = FixtureLoader.get_fixture(:investigations, :email_pending)

    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: existing.identifier,
      identifier_type: "email"
    })
    |> click_button("Create Investigation")
    |> assert_has(css(".alert-warning", text: "Similar investigation already exists"))
    |> click(checkbox("Force create duplicate"))
    |> click_button("Create Anyway")
    |> assert_flash(:success, "Investigation case created successfully")
    |> assert_has(css(".duplicate-flag", text: "Duplicate"))
  end

  # ==========================================================================
  # Metadata and Tagging Tests
  # ==========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "adds tags to investigation case", %{session: session} do
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "tagged@example.com",
      identifier_type: "email"
    })
    |> click(css(".add-tag-button"))
    |> fill_in(css("#tag-input"), with: "phishing")
    |> send_keys([:enter])
    |> fill_in(css("#tag-input"), with: "urgent")
    |> send_keys([:enter])
    |> click_button("Create Investigation")
    |> assert_has(css(".tag", text: "phishing"))
    |> assert_has(css(".tag", text: "urgent"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "adds custom metadata to case", %{session: session} do
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "metadata@example.com",
      identifier_type: "email"
    })
    |> click(css(".expand-metadata"))
    |> fill_in(css("#metadata-source"), with: "Customer complaint")
    |> fill_in(css("#metadata-reference"), with: "TICKET-12345")
    |> click_button("Create Investigation")
    |> assert_has(css(".metadata-source", text: "Customer complaint"))
    |> assert_has(css(".metadata-reference", text: "TICKET-12345"))
  end

  # ==========================================================================
  # Priority and Assignment Tests
  # ==========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "sets investigation priority", %{session: session} do
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "priority@example.com",
      identifier_type: "email"
    })
    |> select_dropdown("#priority-select", "Urgent")
    |> click_button("Create Investigation")
    |> assert_has(css(".priority-badge.urgent", text: "Urgent"))
    |> assert_has(css(".priority-icon.red"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  test "assigns investigation to analyst", %{session: session} do
    analyst = FixtureLoader.get_fixture(:users, :analyst)

    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "assigned@example.com",
      identifier_type: "email"
    })
    |> select_dropdown("#assignee-select", analyst.email)
    |> click_button("Create Investigation")
    |> assert_has(css(".assignee", text: analyst.email))
    |> assert_has(css(".assignment-status", text: "Assigned"))
  end

  # ==========================================================================
  # Advanced Workflows Tests
  # ==========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "quick creation workflow with minimal fields", %{session: session} do
    session
    |> visit("/investigations")
    |> fill_in(css("#quick-create-input"), with: "quick@example.com")
    |> click(css("#quick-create-button"))
    |> wait_for_text("Investigation created", timeout: 3000)
    |> assert_path("/investigations/:id")
    |> assert_has(css(".case-identifier", text: "quick@example.com"))
    |> assert_has(css(".quick-create-flag"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  test "bulk case import from CSV", %{session: session} do
    session
    |> visit("/investigations/import")
    |> assert_has(css("h1", text: "Bulk Import"))
    |> attach_file(css("#csv-upload"), "test/fixtures/investigations_bulk.csv")
    |> click_button("Preview Import")
    |> wait_for(css(".preview-table"))
    |> assert_has(css(".preview-row", count: 5))
    |> click_button("Confirm Import")
    |> wait_for_text("5 investigations created", timeout: 10_000)
    |> assert_flash(:success, "Bulk import completed")
  end

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "creates case from template", %{session: session} do
    session
    |> visit("/investigations/new")
    |> click(css(".template-dropdown"))
    |> click(link("Email Phishing Template"))
    |> assert_has(css("#case-form [name='identifier_type'][value='email']"))
    |> assert_has(css("#case-form [name='priority'][value='high']"))
    |> assert_has(css(".tag", text: "phishing"))
    |> fill_in(css("#identifier-input"), with: "phishing@example.com")
    |> click_button("Create Investigation")
    |> assert_flash(:success, "Investigation created from template")
  end

  @tag :fixtures, [:users, :investigations]
  @tag :authenticated, fixture_user: :analyst
  test "links related cases during creation", %{session: session} do
    related_case = FixtureLoader.get_fixture(:investigations, :email_completed)

    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "related@example.com",
      identifier_type: "email"
    })
    |> click(css(".add-related-case"))
    |> fill_in(css("#related-case-search"), with: related_case.identifier)
    |> wait_for(css(".search-result", text: related_case.identifier))
    |> click(css(".search-result"))
    |> click_button("Create Investigation")
    |> assert_has(css(".related-case-link", text: related_case.identifier))
  end
end
