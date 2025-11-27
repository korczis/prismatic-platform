defmodule PrismaticPlatform.E2E.Security.AccessControlTest do
  @moduledoc """
  Security E2E Tests: Access Control Validation

  Tests role-based access control (RBAC), permission enforcement,
  and authorization across all platform domains.

  ## Test Coverage (4 tests)

  1. Unauthorized access attempts are blocked
  2. Role-based feature visibility
  3. Cross-tenant data isolation
  4. Privilege escalation prevention

  ## Security Patterns Tested

  - Role hierarchy enforcement
  - Resource-level permissions
  - Action-level authorization
  - Session security
  - Audit logging for security events
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.{FixtureLoader, MockServices}

  @moduletag :e2e
  @moduletag :security
  @moduletag :access_control
  @moduletag timeout: 180_000

  setup do
    {:ok, mock_server} = MockServices.start_link(log_requests: true)

    on_exit(fn ->
      MockServices.stop(mock_server)
    end)

    {:ok, mock_server: mock_server}
  end

  # ===========================================================================
  # Access Control Tests
  # ===========================================================================

  test "unauthorized access attempts are properly blocked across all domains", %{session: session} do
    # Test without authentication
    protected_routes = [
      "/investigations",
      "/investigations/new",
      "/admin",
      "/admin/orchestrator",
      "/admin/storage",
      "/admin/users",
      "/admin/security",
      "/admin/audit",
      "/api/v1/investigations",
      "/api/v1/osint/sources"
    ]

    # Attempt to access each protected route
    Enum.each(protected_routes, fn route ->
      session
      |> visit(route)
      |> assert_redirect_to_login(route)
    end)

    # Verify security audit logged all attempts
    # (Need to authenticate as admin to check)
    admin = FixtureLoader.get_fixture(:users, :admin)
    session = authenticate_session(session, admin)

    session
    |> visit("/admin/security/audit")
    |> assert_has(css(".security-event.unauthorized-access", count: length(protected_routes)))
    |> assert_has(css(".blocked-request"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :viewer
  test "role-based feature visibility", %{session: session, user: user} do
    # Viewer role should have limited access
    assert user.role == :viewer

    # Viewers can see investigations list
    session
    |> visit("/investigations")
    |> assert_has(css(".investigation-list"))

    # But cannot create new investigations
    session
    |> assert_element_not_present(css("a[href='/investigations/new']"))
    |> assert_element_not_present(button("Create Investigation"))

    # Direct navigation should be blocked
    session
    |> visit("/investigations/new")
    |> assert_has(css(".permission-denied"))
    |> assert_has(css(".required-role", text: "analyst"))

    # Viewers cannot access admin section
    session
    |> visit("/admin")
    |> assert_has(css(".permission-denied"))
    |> assert_has(css(".required-role", text: "admin"))

    # Viewers cannot modify existing investigations
    # First, create one as analyst
    analyst = FixtureLoader.get_fixture(:users, :analyst)
    session = authenticate_session(session, analyst)

    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "rbac-test@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)

    # Switch back to viewer
    session = logout(session)
    session = authenticate_session(session, user)

    # Viewer can view the investigation
    session
    |> visit(investigation_path)
    |> assert_has(css(".investigation-details"))

    # But cannot edit
    session
    |> assert_element_not_present(button("Edit"))
    |> assert_element_not_present(button("Delete"))
    |> assert_element_not_present(button("Start Epistemic Run"))

    # API endpoints also respect roles
    session
    |> visit("#{investigation_path}/edit")
    |> assert_has(css(".permission-denied"))
  end

  @tag :fixtures, [:users, :tenants]
  @tag :authenticated, fixture_user: :tenant_user_1
  test "cross-tenant data isolation", %{session: session, user: user} do
    # User belongs to tenant_1
    assert user.tenant_id == "tenant_1"

    # Create investigation in tenant_1
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "tenant1-data@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")

    tenant1_investigation = Wallaby.Browser.current_path(session)
    tenant1_id = String.split(tenant1_investigation, "/") |> List.last()

    # Verify investigation visible to same tenant
    session
    |> visit("/investigations")
    |> assert_has(css(".investigation", text: "tenant1-data"))

    # Switch to tenant_2 user
    tenant2_user = FixtureLoader.get_fixture(:users, :tenant_user_2)
    session = logout(session)
    session = authenticate_session(session, tenant2_user)

    assert tenant2_user.tenant_id == "tenant_2"

    # Create investigation in tenant_2
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "tenant2-data@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")

    # Tenant 2 should NOT see tenant 1's investigation
    session
    |> visit("/investigations")
    |> assert_has(css(".investigation", text: "tenant2-data"))
    |> assert_element_not_present(css(".investigation", text: "tenant1-data"))

    # Direct access to tenant 1's investigation should be blocked
    session
    |> visit(tenant1_investigation)
    |> assert_has(css(".access-denied"))
    |> assert_has(css(".tenant-isolation-violation"))

    # Verify security audit logged the violation attempt
    admin = FixtureLoader.get_fixture(:users, :admin)
    session = logout(session)
    session = authenticate_session(session, admin)

    session
    |> visit("/admin/security/audit")
    |> assert_has(css(".security-event.tenant-violation"))
    |> assert_has(css(".event-details", text: tenant2_user.email))
    |> assert_has(css(".target-resource", text: tenant1_id))

    # Search should also respect tenant boundaries
    session = logout(session)
    session = authenticate_session(session, tenant2_user)

    session
    |> visit("/search?q=tenant1-data")
    |> assert_element_not_present(css(".search-result", text: "tenant1-data"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "privilege escalation prevention", %{session: session, user: user} do
    assert user.role == :analyst

    # Attempt to access admin-only features
    admin_routes = [
      "/admin/users",
      "/admin/users/new",
      "/admin/security",
      "/admin/audit",
      "/admin/tenants",
      "/admin/system/config"
    ]

    Enum.each(admin_routes, fn route ->
      session
      |> visit(route)
      |> assert_has(css(".permission-denied"))
    end)

    # Attempt to modify own role via hidden form manipulation
    session
    |> visit("/profile")
    |> execute_script("""
      var form = document.createElement('form');
      form.method = 'POST';
      form.action = '/api/v1/users/#{user.id}';
      var input = document.createElement('input');
      input.name = 'role';
      input.value = 'admin';
      form.appendChild(input);
      document.body.appendChild(form);
      form.submit();
    """)

    # Verify role was not changed
    session
    |> visit("/profile")
    |> assert_has(css(".current-role", text: "analyst"))
    |> assert_element_not_present(css(".current-role", text: "admin"))

    # Attempt to access admin API directly
    session
    |> visit("/api/v1/admin/users")
    |> assert_has(css(".error-response"))
    |> assert_has(css(".status-code", text: "403"))

    # Attempt to create admin user via API
    session
    |> visit("/api/v1/users/create?role=admin")
    |> assert_has(css(".error-response"))
    |> assert_has(css(".privilege-escalation-blocked"))

    # Verify all escalation attempts were logged
    admin = FixtureLoader.get_fixture(:users, :admin)
    session = logout(session)
    session = authenticate_session(session, admin)

    session
    |> visit("/admin/security/audit")
    |> assert_has(css(".security-event.escalation-attempt"))
    |> assert_has(css(".event-source", text: user.email))
    |> assert_has(css(".severity.critical"))

    # Verify user account wasn't compromised
    session
    |> visit("/admin/users/#{user.id}")
    |> assert_has(css(".user-role", text: "analyst"))
    |> assert_has(css(".role-history", count: 1))  # No role changes
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp assert_redirect_to_login(session, original_route) do
    current = Wallaby.Browser.current_path(session)

    if current =~ ~r/\/login|\/auth/ do
      # Verify redirect happened
      session
      |> assert_has(css(".login-form"))
      |> assert_has(css("input[name='redirect_to']", value: original_route))
    else
      # Should show permission denied
      session
      |> assert_has(css(".permission-denied"))
    end

    session
  end

  defp execute_script(session, script) do
    try do
      Wallaby.Browser.execute_script(session, script)
    rescue
      _ -> session
    end
  end
end
