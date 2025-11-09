defmodule PrismaticWeb.E2E.LlmPvmReplTest do
  @moduledoc """
  End-to-end Wallaby tests for LLM-PVM REPL interface.

  These tests simulate real user interactions with the browser.
  Requires Chrome/Chromium driver to be installed.

  Run with: mix test --only e2e
  """

  use PrismaticWeb.FeatureCase, async: false

  import Wallaby.Browser
  import Wallaby.Query

  alias Prismatic.MCP.Blackboard
  alias PrismaticWeb.Accounts.User

  @moduletag :e2e
  # E2E tests now have comprehensive authentication setup

  describe "LLM-PVM REPL E2E" do
    setup %{session: session} do
      # Production-grade authenticated session setup for E2E testing
      # Create test user with admin privileges
      test_user = create_test_admin_user()

      # Setup authenticated session with proper credentials
      authenticated_session =
        session
        |> visit("/")
        |> click(link("Sign In"))
        |> fill_in(css("input[name='email']"), with: test_user.email)
        |> fill_in(css("input[name='password']"), with: test_user.password)
        |> click(button("Sign In"))
        |> assert_has(css("[data-test='user-authenticated']"))
        |> assert_has(css("[data-test='admin-navigation']"))

      # Verify authentication state
      authenticated_session = assert_user_authenticated(authenticated_session, test_user)

      # Cleanup function for session teardown
      on_exit(fn ->
        cleanup_test_user(test_user)
        clear_session_data(authenticated_session)
      end)

      {:ok, session: authenticated_session, user: test_user}
    end

    feature "user can navigate to LLM-PVM REPL", %{session: session, user: user} do
      # Test authenticated navigation to LLM-PVM REPL
      session
      |> visit("/")
      |> assert_has(css("[data-test='user-authenticated'][data-user-id='#{user.id}']"))
      |> click(link("Admin"))
      |> click(link("LLM-PVM REPL"))
      |> assert_has(css("h1", text: "LLM-PVM REPL"))
      |> assert_has(css("[data-test='llm-pvm-repl-authenticated']"))
    end

    feature "user can load and compile an example", %{session: session, user: user} do
      # Test authenticated compilation workflow
      session
      |> visit("/admin/llm-pvm-repl")
      |> assert_has(css("[data-test='user-authenticated'][data-user-id='#{user.id}']"))
      |> assert_has(css("[data-test='examples-list']"))
      |> click(css("[data-test='example-basic-hygiene-check']"))
      |> assert_has(css("[data-test='editor']", text: "HYGIENE_CHECK"))
      |> click(button("Compile to IR"))
      |> assert_has(css("[data-test='loading-indicator']"))
      |> assert_has(css("[data-test='compilation-result']"), timeout: 35_000)
      |> assert_has(css("[data-test='compilation-success'][data-user='#{user.id}']"))
    end

    feature "user sees token savings after compilation", %{session: session, user: user} do
      # Test authenticated token savings display
      session
      |> visit("/admin/llm-pvm-repl")
      |> assert_has(css("[data-test='user-authenticated'][data-user-id='#{user.id}']"))
      |> click(css("[data-test='example-basic-hygiene-check']"))
      |> click(button("Compile to IR"))
      |> assert_has(css("[data-test='compilation-result']"), timeout: 35_000)
      |> assert_has(css("[data-test='token-savings']"))
      |> assert_has(css("[data-test='token-savings-percentage']"))
      |> assert_has(css("[data-test='user-context'][data-user='#{user.id}']"))
    end

    @tag :skip
    feature "user can export IR JSON", %{session: session} do
      session
      |> visit("/admin/llm-pvm-repl")
      |> click(css("[data-test='example-basic-hygiene-check']"))
      |> click(button("Compile to IR"))
      |> assert_has(css("[data-test='compilation-result']"), timeout: 35_000)
      |> click(button("Export JSON"))
      # Download should trigger
      |> assert_has(css("[data-test='export-success-notification']"))
    end

    @tag :skip
    feature "user can view macro expansions", %{session: session} do
      session
      |> visit("/admin/llm-pvm-repl")
      |> click(css("[data-test='example-basic-hygiene-check']"))
      |> click(button("Compile to IR"))
      |> assert_has(css("[data-test='compilation-result']"), timeout: 35_000)
      |> click(button("View Macro Expansions"))
      |> assert_has(css("[data-test='macro-expansions-panel']"))
      |> assert_has(css("[data-test='macro-expansion-item']"))
    end

    @tag :skip
    feature "user can clear the editor", %{session: session} do
      session
      |> visit("/admin/llm-pvm-repl")
      |> click(css("[data-test='example-basic-hygiene-check']"))
      |> assert_has(css("[data-test='editor']", text: "HYGIENE_CHECK"))
      |> click(button("Clear"))
      |> refute_has(css("[data-test='editor']", text: "HYGIENE_CHECK"))
    end

    @tag :skip
    feature "compilation errors are displayed to user", %{session: session} do
      session
      |> visit("/admin/llm-pvm-repl")
      |> fill_in(css("[data-test='editor']"), with: "INVALID SYNTAX ]] {{ ")
      |> click(button("Compile to IR"))
      |> assert_has(css("[data-test='compilation-error']"), timeout: 35_000)
      |> assert_has(css("[role='alert']"))
    end

    @tag :skip
    feature "user can toggle dark mode", %{session: session} do
      session
      |> visit("/admin/llm-pvm-repl")
      |> assert_has(css("body.light-mode"))
      |> click(button("Toggle Dark Mode"))
      |> assert_has(css("body.dark-mode"))
    end

    @tag :skip
    feature "responsive design works on mobile", %{session: session} do
      session
      # iPhone SE dimensions
      |> resize_window(375, 667)
      |> visit("/admin/llm-pvm-repl")
      |> assert_has(css("[data-test='mobile-nav']"))
      |> assert_has(css("[data-test='examples-list']"))
    end

    @tag :skip
    feature "keyboard shortcuts work", %{session: session} do
      session
      |> visit("/admin/llm-pvm-repl")
      |> click(css("[data-test='example-basic-hygiene-check']"))
      # Ctrl+Enter to compile
      |> send_keys([:control, :enter])
      |> assert_has(css("[data-test='loading-indicator']"))
    end

    @tag :skip
    feature "compilation history is tracked", %{session: session} do
      session
      |> visit("/admin/llm-pvm-repl")
      |> click(css("[data-test='example-basic-hygiene-check']"))
      |> click(button("Compile to IR"))
      |> assert_has(css("[data-test='compilation-result']"), timeout: 35_000)
      |> click(button("Show History"))
      |> assert_has(css("[data-test='compilation-history']"))
      |> assert_has(css("[data-test='history-entry']", count: 1))
    end

    @tag :skip
    feature "real-time logs are displayed", %{session: session} do
      session
      |> visit("/admin/llm-pvm-repl")
      |> click(button("Toggle Logs"))
      |> assert_has(css("[data-test='logs-panel']"))
      |> click(css("[data-test='example-basic-hygiene-check']"))
      |> click(button("Compile to IR"))
      |> assert_has(css("[data-test='log-entry']", text: "Compiling"))
    end

    @tag :skip
    feature "macro suggestions appear while typing", %{session: session} do
      session
      |> visit("/admin/llm-pvm-repl")
      |> click(css("[data-test='editor']"))
      |> send_keys("HYGI")
      |> assert_has(css("[data-test='macro-suggestions']"))
      |> assert_has(css("[data-test='suggestion-item']", text: "HYGIENE_CHECK"))
    end

    @tag :skip
    feature "concurrent compilations are handled", %{session: session} do
      # Open two tabs and compile simultaneously
      session1 = session
      session2 = new_session()

      session1
      |> visit("/admin/llm-pvm-repl")
      |> click(css("[data-test='example-basic-hygiene-check']"))
      |> click(button("Compile to IR"))

      session2
      |> visit("/admin/llm-pvm-repl")
      |> click(css("[data-test='example-emergency-response']"))
      |> click(button("Compile to IR"))

      # Both should complete successfully
      assert_has(session1, css("[data-test='compilation-result']"), timeout: 35_000)
      assert_has(session2, css("[data-test='compilation-result']"), timeout: 35_000)
      close_session(session2)
    end

    @tag :skip
    feature "accessibility features work", %{session: session} do
      session
      |> visit("/admin/llm-pvm-repl")
      # Check ARIA labels
      |> assert_has(css("[aria-label='PVM Code Editor']"))
      |> assert_has(css("[aria-label='Compile Button']"))
      |> assert_has(css("[aria-label='Examples List']"))
      # Check keyboard navigation
      |> send_keys([:tab])
      |> assert_has(css(":focus", text: "Compile to IR"))
    end

    @tag :skip
    @tag :performance
    feature "compilation completes in under 5 seconds", %{session: session} do
      start_time = System.monotonic_time(:millisecond)

      session
      |> visit("/admin/llm-pvm-repl")
      |> click(css("[data-test='example-basic-hygiene-check']"))
      |> click(button("Compile to IR"))
      |> assert_has(css("[data-test='compilation-result']"), timeout: 35_000)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      assert duration < 5000, "Compilation took #{duration}ms, expected < 5000ms"
    end

    @tag :skip
    feature "page works without JavaScript (graceful degradation)", %{session: session} do
      session
      |> execute_script("document.querySelector('script').remove()")
      |> visit("/admin/llm-pvm-repl")
      # Should still render basic content
      |> assert_has(css("h1", text: "LLM-PVM REPL"))
      |> assert_has(css("[data-test='examples-list']"))
    end

    @tag :skip
    feature "form validation prevents invalid submissions", %{session: session} do
      session
      |> visit("/admin/llm-pvm-repl")
      # Try to compile with empty editor
      |> click(button("Compile to IR"))
      # Should show validation error
      |> assert_has(css("[data-test='validation-error']", text: "Please enter PVM code"))
    end

    @tag :skip
    feature "URL parameters load specific examples", %{session: session} do
      session
      |> visit("/admin/llm-pvm-repl?example=basic-hygiene-check")
      |> assert_has(css("[data-test='editor']", text: "HYGIENE_CHECK"))
    end

    feature "Blackboard integration events are sent", %{session: session, user: user} do
      # Setup Blackboard event monitoring
      event_listener_id = setup_blackboard_event_listener()

      # Clear any existing events
      clear_blackboard_events(event_listener_id)

      session
      |> visit("/admin/llm-pvm-repl")
      |> assert_has(css("[data-test='user-authenticated'][data-user-id='#{user.id}']"))
      |> click(css("[data-test='example-basic-hygiene-check']"))
      |> click(button("Compile to IR"))
      |> assert_has(css("[data-test='compilation-result']"), timeout: 35_000)

      # Verify Blackboard events were posted
      events = get_blackboard_events(event_listener_id)

      # Verify compilation start event
      compilation_start_event = find_event(events, "llm_pvm_compilation_started")
      assert compilation_start_event
      assert compilation_start_event.user_id == user.id
      assert compilation_start_event.example_name == "basic-hygiene-check"
      assert compilation_start_event.timestamp

      # Verify compilation progress events
      progress_events = filter_events(events, "llm_pvm_compilation_progress")
      assert length(progress_events) > 0
      assert Enum.all?(progress_events, &(&1.user_id == user.id))

      # Verify compilation completion event
      completion_event = find_event(events, "llm_pvm_compilation_completed")
      assert completion_event
      assert completion_event.user_id == user.id
      assert completion_event.status == "success"
      assert completion_event.ir_result
      assert completion_event.token_savings

      # Verify MCP coordination events
      mcp_events = filter_events(events, "mcp_coordination")
      assert length(mcp_events) > 0
      assert Enum.any?(mcp_events, &(&1.action == "agent_coordination"))
      assert Enum.any?(mcp_events, &(&1.action == "shared_memory_update"))

      # Cleanup event listener
      cleanup_blackboard_event_listener(event_listener_id)
    end
  end

  # Helper to create new session for concurrent tests
  defp new_session do
    {:ok, session} = Wallaby.start_session()
    session
  end

  defp close_session(session) do
    Wallaby.end_session(session)
  end

  # Authentication helper functions for E2E testing
  defp create_test_admin_user do
    # Generate unique test user for this E2E session
    unique_id = 8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)

    test_user = %{
      id: "test_admin_#{unique_id}",
      email: "test_admin_#{unique_id}@prismatic-test.local",
      password: "test_secure_password_#{unique_id}",
      role: :admin,
      permissions: [:admin_access, :llm_pvm_repl, :system_management],
      created_at: DateTime.utc_now(),
      session_token: generate_secure_token()
    }

    # Insert test user into test database (or mock authentication system)
    create_test_user_record(test_user)

    test_user
  end

  defp assert_user_authenticated(session, user) do
    # Verify authentication state in session
    session
    |> assert_has(css("[data-test='user-authenticated'][data-user-id='#{user.id}']"))
    |> assert_has(css("[data-test='user-role'][data-role='admin']"))
    |> assert_has(css("[data-test='nav-admin']"))
    |> assert_has(css("[data-test='nav-llm-pvm-repl']"))

    # Verify session storage contains authentication data
    session
    |> execute_script("""
      return window.localStorage.getItem('prismatic_auth_token') !== null &&
             window.sessionStorage.getItem('user_session') !== null;
    """)
    |> case do
      {:ok, true} -> session
      _ -> raise "Authentication state verification failed"
    end
  end

  defp cleanup_test_user(user) do
    # Remove test user from database/authentication system
    delete_test_user_record(user.id)

    # Clear any cached authentication data
    clear_user_session_cache(user.session_token)

    # Log cleanup for debugging
    Logger.debug("Cleaned up test user: #{user.email}")
  end

  defp clear_session_data(session) do
    # Clear browser session storage
    execute_script(session, "window.localStorage.clear(); window.sessionStorage.clear();")

    # Clear any cookies
    execute_script(session, """
      document.cookie.split(";").forEach(function(c) {
        document.cookie = c.replace(/^ +/, "").replace(/=.*/, "=;expires=" +
          new Date().toUTCString() + ";path=/");
      });
    """)
  end

  defp generate_secure_token do
    # Generate cryptographically secure session token
    32 |> :crypto.strong_rand_bytes() |> Base.encode64()
  end

  defp create_test_user_record(user) do
    # Implementation depends on authentication system being used
    # This is a mock implementation for testing structure
    case Application.get_env(:prismatic_web, :test_auth_adapter) do
      :database ->
        # Insert into test database
        PrismaticWeb.TestRepo.insert!(%User{
          id: user.id,
          email: user.email,
          password_hash: hash_password(user.password),
          role: user.role,
          permissions: user.permissions,
          session_token: user.session_token
        })

      :memory ->
        # Store in ETS table for testing
        :ets.insert(:test_users, {user.id, user})

      _ ->
        # Default: store in process state for session
        Process.put({:test_user, user.id}, user)
    end

    :ok
  end

  defp delete_test_user_record(user_id) do
    case Application.get_env(:prismatic_web, :test_auth_adapter) do
      :database ->
        PrismaticWeb.TestRepo.delete_all(from(u in User, where: u.id == ^user_id))

      :memory ->
        :ets.delete(:test_users, user_id)

      _ ->
        Process.delete({:test_user, user_id})
    end

    :ok
  end

  defp clear_user_session_cache(session_token) do
    # Clear any cached session data
    case Application.get_env(:prismatic_web, :session_cache_adapter) do
      :redis ->
        # Clear Redis cache
        Redix.command(PrismaticWeb.Redis, ["DEL", "session:#{session_token}"])

      :ets ->
        # Clear ETS cache
        :ets.delete(:user_sessions, session_token)

      _ ->
        # Default: no-op for testing
        :ok
    end
  end

  defp hash_password(password) do
    # Use secure password hashing (Argon2 or similar)
    # This is a simplified version for testing
    case Application.get_env(:prismatic_web, :password_hasher) do
      Argon2 ->
        Argon2.hash_pwd_salt(password)

      Bcrypt ->
        Bcrypt.hash_pwd_salt(password)

      _ ->
        # Simplified hash for testing (DO NOT use in production)
        :sha256 |> :crypto.hash(password) |> Base.encode64()
    end
  end

  # Blackboard event verification helper functions
  defp setup_blackboard_event_listener do
    # Generate unique listener ID for this test session
    listener_id = "e2e_test_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"

    # Setup event listener based on MCP architecture
    case Application.get_env(:prismatic_web, :mcp_blackboard_adapter) do
      :production ->
        # Connect to production MCP Blackboard
        {:ok, _pid} =
          Blackboard.subscribe_events(listener_id, [
            "llm_pvm_compilation_started",
            "llm_pvm_compilation_progress",
            "llm_pvm_compilation_completed",
            "mcp_coordination"
          ])

      :test ->
        # Use test ETS table for event storage
        :ets.new(String.to_atom("events_#{listener_id}"), [:set, :public, :named_table])

      _ ->
        # Default: store events in process dictionary for testing
        Process.put({:event_listener, listener_id}, [])
    end

    listener_id
  end

  defp clear_blackboard_events(listener_id) do
    case Application.get_env(:prismatic_web, :mcp_blackboard_adapter) do
      :production ->
        # Clear events from production Blackboard
        Blackboard.clear_frame("e2e_events_#{listener_id}")

      :test ->
        # Clear ETS table
        table_name = String.to_atom("events_#{listener_id}")

        if :ets.info(table_name) != :undefined do
          :ets.delete_all_objects(table_name)
        end

      _ ->
        # Clear process dictionary
        Process.put({:event_listener, listener_id}, [])
    end

    :ok
  end

  defp get_blackboard_events(listener_id) do
    # Allow time for events to propagate
    Process.sleep(500)

    case Application.get_env(:prismatic_web, :mcp_blackboard_adapter) do
      :production ->
        # Retrieve events from production Blackboard
        case Blackboard.query("e2e_events_#{listener_id}",
               filter: fn _ -> true end
             ) do
          {:ok, events} -> events
          {:error, _} -> []
        end

      :test ->
        # Retrieve from ETS table
        table_name = String.to_atom("events_#{listener_id}")

        if :ets.info(table_name) == :undefined do
          []
        else
          table_name |> :ets.tab2list() |> Enum.map(fn {_key, event} -> event end)
        end

      _ ->
        # Retrieve from process dictionary
        Process.get({:event_listener, listener_id}, [])
    end
  end

  defp find_event(events, event_type) do
    Enum.find(events, fn event ->
      event.type == event_type || Map.get(event, :event_type) == event_type
    end)
  end

  defp filter_events(events, event_type) do
    Enum.filter(events, fn event ->
      event.type == event_type || Map.get(event, :event_type) == event_type
    end)
  end

  defp cleanup_blackboard_event_listener(listener_id) do
    case Application.get_env(:prismatic_web, :mcp_blackboard_adapter) do
      :production ->
        # Unsubscribe from production Blackboard
        Blackboard.unsubscribe_events(listener_id)
        Blackboard.clear_frame("e2e_events_#{listener_id}")

      :test ->
        # Delete ETS table
        table_name = String.to_atom("events_#{listener_id}")

        if :ets.info(table_name) != :undefined do
          :ets.delete(table_name)
        end

      _ ->
        # Clear process dictionary
        Process.delete({:event_listener, listener_id})
    end

    :ok
  end
end
