defmodule PrismaticPlatform.E2E.Security.DataPrivacyTest do
  @moduledoc """
  Security E2E Tests: Data Privacy and Compliance Validation

  Tests data privacy controls, PII handling, GDPR compliance features,
  and secure data lifecycle management.

  ## Test Coverage (4 tests)

  1. PII masking in logs and displays
  2. Data retention and automatic deletion
  3. Export and right to erasure (GDPR)
  4. Sensitive data encryption verification

  ## Privacy Patterns Tested

  - PII detection and masking
  - Audit log sanitization
  - Data export completeness
  - Secure deletion verification
  - Encryption at rest validation
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.{FixtureLoader, MockServices}

  @moduletag :e2e
  @moduletag :security
  @moduletag :privacy
  @moduletag :gdpr
  @moduletag timeout: 240_000

  setup do
    {:ok, mock_server} = MockServices.start_link(log_requests: true)

    on_exit(fn ->
      MockServices.stop(mock_server)
    end)

    {:ok, mock_server: mock_server}
  end

  # ===========================================================================
  # Data Privacy Tests
  # ===========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "PII masking in logs and displays", %{session: session} do
    # Create investigation with PII data
    pii_email = "john.smith.pii.test@example.com"
    pii_phone = "+1-555-123-4567"
    pii_ssn = "123-45-6789"

    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: pii_email,
      identifier_type: "email",
      notes: "Subject phone: #{pii_phone}, SSN: #{pii_ssn}"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)

    # Verify PII is displayed to authorized user
    session
    |> assert_has(css(".investigation-identifier", text: pii_email))

    # Check audit logs - PII should be masked
    session
    |> click(link("Audit Log"))
    |> assert_element_not_present(css(".log-entry", text: pii_email))
    |> assert_element_not_present(css(".log-entry", text: pii_phone))
    |> assert_element_not_present(css(".log-entry", text: pii_ssn))
    |> assert_has(css(".log-entry", text: "***@***"))  # Masked email pattern
    |> assert_has(css(".log-entry", text: "***-***-"))  # Masked phone pattern

    # Check application logs (admin view)
    admin = FixtureLoader.get_fixture(:users, :admin)
    session = logout(session)
    session = authenticate_session(session, admin)

    session
    |> visit("/admin/logs?search=#{String.slice(pii_email, 0, 5)}")
    |> assert_element_not_present(css(".log-line", text: pii_email))
    |> assert_element_not_present(css(".log-line", text: pii_ssn))

    # Verify masking in API responses
    session
    |> visit("/api/v1/audit?investigation_id=#{String.split(investigation_path, "/") |> List.last()}")
    |> assert_element_not_present(css(".response-body", text: pii_email))
    |> assert_has(css(".pii-masked"))

    # Verify masking in exports
    session
    |> visit(investigation_path)
    |> click_button("Export Audit Log")
    |> wait_for(css(".export-ready"), timeout: 10_000)

    # Download link should point to sanitized file
    session
    |> assert_has(css(".download-link[data-sanitized='true']"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  test "data retention and automatic deletion", %{session: session} do
    # Check retention policy settings
    session
    |> visit("/admin/privacy/retention")
    |> assert_has(css(".retention-policy"))
    |> assert_has(css(".policy-investigations", text: "90 days"))
    |> assert_has(css(".policy-logs", text: "30 days"))
    |> assert_has(css(".policy-osint-cache", text: "7 days"))

    # Create data that should be subject to retention
    analyst = FixtureLoader.get_fixture(:users, :analyst)
    session = logout(session)
    session = authenticate_session(session, analyst)

    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "retention-test@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)
    investigation_id = String.split(investigation_path, "/") |> List.last()

    # Simulate aging the data (admin action)
    session = logout(session)
    session = authenticate_session(session, FixtureLoader.get_fixture(:users, :admin))

    session
    |> visit("/admin/testing/age-data")
    |> fill_in(css("#investigation_id"), with: investigation_id)
    |> fill_in(css("#days"), with: "91")  # Past retention
    |> click_button("Age Data")
    |> wait_for(css(".aging-complete"), timeout: 10_000)

    # Run retention job
    session
    |> visit("/admin/privacy/retention/run")
    |> click_button("Run Retention Job")
    |> wait_for(css(".retention-job-complete"), timeout: 60_000)

    # Verify data was deleted
    session
    |> visit(investigation_path)
    |> assert_has(css(".not-found"))
    |> assert_has(css(".retention-deletion-notice"))

    # Verify deletion was logged
    session
    |> visit("/admin/privacy/retention/audit")
    |> assert_has(css(".deletion-event", text: investigation_id))
    |> assert_has(css(".deletion-reason", text: "retention-policy"))

    # Verify data cannot be recovered
    session
    |> visit("/admin/storage?key=#{investigation_id}")
    |> assert_element_not_present(css(".storage-record"))
    |> assert_has(css(".no-records-found"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "export and right to erasure (GDPR)", %{session: session, user: user} do
    # Create multiple data points for the user
    Enum.each(1..3, fn i ->
      session
      |> visit("/investigations/new")
      |> fill_form("#case-form", %{
        identifier: "gdpr-test-#{i}@example.com",
        identifier_type: "email"
      })
      |> click_button("Create Investigation")
    end)

    # GDPR: Right to data portability (export)
    session
    |> visit("/profile/privacy")
    |> assert_has(css(".gdpr-rights"))
    |> click_button("Export My Data")
    |> wait_for(css(".export-preparing"), timeout: 5000)
    |> wait_for(css(".export-ready"), timeout: 60_000)

    # Verify export contains all user data
    session
    |> assert_has(css(".export-contents"))
    |> assert_has(css(".included-data.profile"))
    |> assert_has(css(".included-data.investigations", text: "3"))
    |> assert_has(css(".included-data.activity-log"))
    |> assert_has(css(".included-data.preferences"))

    # Download and verify format
    session
    |> assert_has(css(".download-link[data-format='json']"))
    |> assert_has(css(".download-link[data-format='csv']"))

    # GDPR: Right to erasure
    session
    |> click(link("Request Deletion"))
    |> assert_has(css(".deletion-warning"))
    |> assert_has(css(".data-to-delete-list"))

    # Confirm deletion
    session
    |> fill_in(css("#confirm-email"), with: user.email)
    |> fill_in(css("#confirm-phrase"), with: "DELETE MY DATA")
    |> click_button("Permanently Delete All My Data")
    |> wait_for(css(".deletion-scheduled"), timeout: 10_000)

    # Verify grace period notice
    session
    |> assert_has(css(".grace-period-notice", text: "30 days"))
    |> assert_has(css(".cancel-deletion-option"))

    # Simulate grace period expiration (admin)
    admin = FixtureLoader.get_fixture(:users, :admin)
    session = logout(session)
    session = authenticate_session(session, admin)

    session
    |> visit("/admin/privacy/pending-deletions")
    |> assert_has(css(".pending-deletion", text: user.email))
    |> click_button("Process Now")  # Skip grace period for testing
    |> wait_for(css(".deletion-complete"), timeout: 60_000)

    # Verify complete erasure
    session
    |> visit("/admin/users/#{user.id}")
    |> assert_has(css(".user-not-found"))

    session
    |> visit("/admin/storage?owner=#{user.id}")
    |> assert_element_not_present(css(".storage-record"))

    session
    |> visit("/search?q=gdpr-test")
    |> assert_element_not_present(css(".search-result"))

    # Verify erasure audit trail (anonymized)
    session
    |> visit("/admin/privacy/erasure-audit")
    |> assert_has(css(".erasure-event"))
    |> assert_has(css(".anonymized-id"))  # User ID anonymized
    |> assert_element_not_present(css(".erasure-event", text: user.email))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  test "sensitive data encryption verification", %{session: session} do
    # Navigate to encryption status dashboard
    session
    |> visit("/admin/security/encryption")
    |> assert_has(css(".encryption-dashboard"))

    # Verify encryption at rest status
    session
    |> assert_has(css(".encryption-at-rest.enabled"))
    |> assert_has(css(".database-encryption.active"))
    |> assert_has(css(".file-storage-encryption.active"))

    # Verify encryption algorithms
    session
    |> assert_has(css(".algorithm-database", text: "AES-256"))
    |> assert_has(css(".algorithm-files", text: "AES-256-GCM"))
    |> assert_has(css(".key-rotation", text: "90 days"))

    # Create investigation with sensitive data
    analyst = FixtureLoader.get_fixture(:users, :analyst)
    session = logout(session)
    session = authenticate_session(session, analyst)

    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "encryption-test@example.com",
      identifier_type: "email",
      notes: "Sensitive: Bank account 1234-5678-9012"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)
    investigation_id = String.split(investigation_path, "/") |> List.last()

    # Verify encrypted storage (admin view)
    session = logout(session)
    session = authenticate_session(session, FixtureLoader.get_fixture(:users, :admin))

    session
    |> visit("/admin/storage/raw/#{investigation_id}")
    |> assert_has(css(".raw-data"))
    |> assert_element_not_present(css(".raw-data", text: "encryption-test@example.com"))
    |> assert_element_not_present(css(".raw-data", text: "1234-5678-9012"))
    |> assert_has(css(".encryption-indicator.encrypted"))

    # Verify decryption requires proper authorization
    session
    |> click_button("View Decrypted")
    |> assert_has(css(".authorization-required"))
    |> fill_in(css("#admin-password"), with: "admin_password")
    |> click_button("Authorize")
    |> wait_for(css(".decrypted-view"), timeout: 5000)

    # Now decrypted data visible
    session
    |> assert_has(css(".decrypted-data", text: "encryption-test@example.com"))

    # Verify decryption was audited
    session
    |> visit("/admin/security/audit")
    |> assert_has(css(".audit-event.decryption"))
    |> assert_has(css(".decryption-reason.admin-view"))
    |> assert_has(css(".decrypted-by.admin"))

    # Test key rotation simulation
    session
    |> visit("/admin/security/encryption/keys")
    |> click_button("Simulate Key Rotation")
    |> wait_for(css(".rotation-preview"), timeout: 10_000)
    |> assert_has(css(".affected-records", count: :any))
    |> assert_has(css(".estimated-time"))
    |> assert_has(css(".zero-downtime-confirmed"))

    # Verify encryption health check
    session
    |> visit("/admin/security/encryption/health")
    |> assert_has(css(".health-check.passed"))
    |> assert_has(css(".no-unencrypted-sensitive-data"))
    |> assert_has(css(".key-strength.adequate"))
    |> assert_has(css(".last-rotation"))
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp logout(session) do
    session
    |> Wallaby.Browser.execute_script(
      "document.cookie = 'user_token=; expires=Thu, 01 Jan 1970 00:00:00 UTC; path=/;'"
    )
    |> Wallaby.Browser.visit("/")
  end
end
