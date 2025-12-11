defmodule PrismaticPlatform.E2ECase do
  @moduledoc """
  Unified E2E test framework for the Prismatic Platform.

  This module provides a comprehensive foundation for end-to-end testing across
  all domains (Investigations, OSINT, LLM, Storage, Web) with:

  - **Wallaby browser automation** - Chrome/Chromium headless testing
  - **Database sandboxing** - Isolated test database with Ecto.Adapters.SQL.Sandbox
  - **Screenshot capture** - Automatic screenshots on test failure
  - **Multi-repo support** - Handles both Prismatic.Repo and PrismaticWeb.Repo
  - **Authentication helpers** - Easy user login/logout for protected routes
  - **Navigation helpers** - Wait for elements, form interactions
  - **Assertion helpers** - Enhanced assertions for common UI patterns
  - **Performance monitoring** - Track page load times and response times

  ## Requirements

  - ChromeDriver or Chromium installed
  - Phoenix server running with `server: true` in test config for E2E tests

  ## Installation

  Install ChromeDriver:
  ```bash
  # macOS
  brew install chromedriver

  # Ubuntu/Debian
  sudo apt-get install chromium-chromedriver

  # Or download from https://chromedriver.chromium.org/
  ```

  ## Usage

  ```elixir
  defmodule PrismaticWeb.E2E.DashboardTest do
    use PrismaticPlatform.E2ECase, async: false

    @tag :e2e
    feature "user views dashboard", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("h1", text: "Dashboard"))
      |> assert_has(css(".metrics-card"))
    end

    @tag :e2e
    @tag :authenticated
    feature "authenticated user can create investigation", %{session: session, user: user} do
      session
      |> visit("/investigations/new")
      |> fill_form("#investigation-form", %{
        identifier: "test@example.com",
        identifier_type: "email",
        priority: "high"
      })
      |> click_button("Create Investigation")
      |> assert_path("/investigations/:id")
      |> assert_has(css(".alert-success", text: "Investigation created"))
    end
  end
  ```

  ## Running E2E Tests

  ```bash
  # Run all E2E tests
  mix test.e2e

  # Run specific test file
  mix test test/e2e/dashboard_e2e_test.exs

  # Run with visible browser (not headless)
  WALLABY_HEADLESS=false mix test.e2e

  # Run with screenshots on failure (default enabled)
  WALLABY_SCREENSHOT_ON_FAILURE=true mix test.e2e

  # Run in CI environment (headless + screenshot on failure)
  CI=true mix test.e2e
  ```

  ## Test Tags

  - `@tag :e2e` - Required tag for E2E tests
  - `@tag :authenticated` - Requires authenticated user session
  - `@tag :slow` - For long-running tests (increases timeout)
  - `@tag :flaky` - Known flaky tests (CI may retry)
  - `@tag :smoke` - Critical smoke tests (run first in CI)
  """

  use ExUnit.CaseTemplate

  alias Ecto.Adapters.SQL.Sandbox

  using do
    quote do
      # Import Wallaby DSL
      use Wallaby.Feature

      # Import test helpers
      import PrismaticPlatform.E2ECase
      import Wallaby.Browser
      import Wallaby.Query

      # Import Phoenix helpers
      import Phoenix.ConnTest
      import PrismaticWeb.Router.Helpers

      # Module tag for all E2E tests
      @moduletag :e2e

      # Default timeouts
      @default_timeout 10_000
      @slow_timeout 30_000
      @chart_timeout 35_000

      # Endpoint for URL helpers
      @endpoint PrismaticWeb.Endpoint
    end
  end

  setup tags do
    # ==========================================================================
    # Database Setup
    # ==========================================================================

    # Setup database sandbox for both repos
    :ok = Sandbox.checkout(Prismatic.Repo)
    :ok = Sandbox.checkout(PrismaticWeb.Repo)

    # Enable shared mode for tests that spawn background processes
    unless tags[:async] do
      Sandbox.mode(Prismatic.Repo, {:shared, self()})
      Sandbox.mode(PrismaticWeb.Repo, {:shared, self()})
    end

    # ==========================================================================
    # Fixture Loading
    # ==========================================================================

    # Load fixtures if requested via tags
    if tags[:fixtures] do
      fixtures_to_load = List.wrap(tags[:fixtures])

      if :all in fixtures_to_load do
        PrismaticPlatform.FixtureLoader.load_all_fixtures()
      else
        Enum.each(fixtures_to_load, fn fixture_name ->
          PrismaticPlatform.FixtureLoader.load_fixture(fixture_name)
        end)
      end
    end

    # ==========================================================================
    # Wallaby Session Setup
    # ==========================================================================

    # Start Wallaby session with configured options
    {:ok, session} = Wallaby.start_session(
      metadata: build_session_metadata(tags)
    )

    # Configure session window size
    session = Wallaby.Browser.resize_window(session, 1280, 1024)

    # ==========================================================================
    # Authentication Setup
    # ==========================================================================

    metadata = %{session: session}

    metadata =
      if tags[:authenticated] do
        # Try to use fixture user if specified
        user =
          case tags[:fixture_user] do
            fixture_key when is_atom(fixture_key) ->
              PrismaticPlatform.FixtureLoader.get_fixture(:users, fixture_key) || create_test_user(tags)

            _ ->
              create_test_user(tags)
          end

        session = authenticate_session(session, user)

        Map.merge(metadata, %{
          user: user,
          authenticated: true
        })
      else
        metadata
      end

    # ==========================================================================
    # Cleanup
    # ==========================================================================

    on_exit(fn ->
      # Capture screenshot on failure
      if tags[:capture_on_failure] != false do
        capture_screenshot_on_failure(session)
      end

      # End Wallaby session
      Wallaby.end_session(session)

      # Clean fixtures if loaded
      if tags[:fixtures] do
        PrismaticPlatform.FixtureLoader.clean_all_fixtures()
      end

      # Database cleanup is automatic with Sandbox
    end)

    {:ok, metadata}
  end

  # ============================================================================
  # Authentication Helpers
  # ============================================================================

  @doc """
  Creates a test user for authentication.

  ## Options

  - `:email` - Custom email (default: generated unique email)
  - `:password` - Custom password (default: "SecureTestPassword123!")
  - `:role` - User role (default: :user)

  ## Examples

      user = create_test_user()
      admin = create_test_user(role: :admin)
      custom = create_test_user(email: "custom@test.com")
  """
  def create_test_user(opts \\ []) do
    unique_id = System.unique_integer([:positive])
    email = Keyword.get(opts, :email, "test_user_#{unique_id}@example.com")
    password = Keyword.get(opts, :password, "SecureTestPassword123!")
    role = Keyword.get(opts, :role, :user)

    # Create user through Accounts context
    {:ok, user} =
      PrismaticWeb.Accounts.register_user(%{
        email: email,
        password: password,
        role: role
      })

    user
  end

  @doc """
  Authenticates the browser session with the given user.

  ## Examples

      session
      |> authenticate_session(user)
      |> visit("/dashboard")
  """
  def authenticate_session(session, user) do
    # Create session token
    {:ok, token} = PrismaticWeb.Accounts.Sessions.create_session(user)

    # Visit root to establish domain
    session = Wallaby.Browser.visit(session, "/")

    # Set session cookie via JavaScript
    session =
      Wallaby.Browser.execute_script(
        session,
        "document.cookie = 'user_token=#{token}; path=/;'"
      )

    session
  end

  @doc """
  Logs out the current user session.

  ## Examples

      session
      |> logout()
      |> visit("/")
      |> assert_has(css(".login-link"))
  """
  def logout(session) do
    session
    |> Wallaby.Browser.execute_script("document.cookie = 'user_token=; expires=Thu, 01 Jan 1970 00:00:00 UTC; path=/;'")
    |> Wallaby.Browser.visit("/")
  end

  # ============================================================================
  # Navigation Helpers
  # ============================================================================

  @doc """
  Waits for an element to appear on the page.

  ## Options

  - `:timeout` - Maximum wait time in milliseconds (default: 10_000)
  - `:visible` - Wait for element to be visible (default: true)

  ## Examples

      session
      |> visit("/dashboard")
      |> wait_for(css(".metrics-card"))
      |> wait_for(css("#chart"), timeout: 30_000)
  """
  def wait_for(session, query, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 10_000)

    # Wallaby's assert_has includes built-in wait
    Wallaby.Browser.assert_has(session, query, count: :any, wait: timeout)
  end

  @doc """
  Waits for text to appear on the page.

  ## Examples

      session
      |> visit("/investigations")
      |> wait_for_text("Investigation created successfully")
  """
  def wait_for_text(session, text, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 10_000)
    wait_for(session, css("*", text: text), timeout: timeout)
  end

  @doc """
  Waits for an element to disappear from the page.

  ## Examples

      session
      |> click(button("Delete"))
      |> wait_for_disappear(css(".loading-spinner"))
  """
  def wait_for_disappear(session, query, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 10_000)
    interval = Keyword.get(opts, :interval, 100)

    wait_until(session, timeout, interval, fn ->
      case Wallaby.Browser.find(session, query, wait: 0) do
        {:ok, _} -> false
        {:error, _} -> true
      end
    end)
  end

  @doc """
  Asserts the current path matches the expected path.

  Supports path variables with `:id` placeholder.

  ## Examples

      session
      |> assert_path("/dashboard")
      |> assert_path("/investigations/:id")  # Matches any ID
  """
  def assert_path(session, expected_path) do
    current_path = Wallaby.Browser.current_path(session)

    if String.contains?(expected_path, ":") do
      # Pattern matching for dynamic segments
      pattern =
        expected_path
        |> String.replace(":id", "[^/]+")
        |> Regex.compile!()

      assert current_path =~ pattern,
             "Expected path to match #{expected_path}, got #{current_path}"
    else
      assert current_path == expected_path,
             "Expected path #{expected_path}, got #{current_path}"
    end

    session
  end

  # ============================================================================
  # Form Interaction Helpers
  # ============================================================================

  @doc """
  Fills in a form with the given field values.

  ## Examples

      session
      |> fill_form("#user-form", %{
        email: "test@example.com",
        password: "secure123",
        role: "admin"
      })
  """
  def fill_form(session, form_selector, field_values) do
    Enum.reduce(field_values, session, fn {field, value}, session_acc ->
      field_name = to_string(field)
      fill_in(session_acc, css("#{form_selector} [name='#{field_name}']"), with: value)
    end)
  end

  @doc """
  Clicks a button by text or CSS selector.

  ## Examples

      session
      |> click_button("Submit")
      |> click_button(css("#submit-btn"))
  """
  def click_button(session, button_text) when is_binary(button_text) do
    Wallaby.Browser.click(session, button(button_text))
  end

  def click_button(session, query) do
    Wallaby.Browser.click(session, query)
  end

  @doc """
  Selects an option from a dropdown.

  ## Examples

      session
      |> select_dropdown("#priority", "High")
  """
  def select_dropdown(session, selector, option_text) do
    session
    |> Wallaby.Browser.click(css(selector))
    |> Wallaby.Browser.click(css("option", text: option_text))
  end

  # ============================================================================
  # Assertion Helpers
  # ============================================================================

  @doc """
  Asserts that an element is present on the page.

  ## Examples

      session
      |> assert_element_present(css(".success-message"))
  """
  def assert_element_present(session, query) do
    Wallaby.Browser.assert_has(session, query)
  end

  @doc """
  Asserts that an element is not present on the page.

  ## Examples

      session
      |> assert_element_not_present(css(".error-message"))
  """
  def assert_element_not_present(session, query) do
    case Wallaby.Browser.find(session, query, wait: 0) do
      {:ok, _} -> flunk("Expected element #{inspect(query)} to not be present")
      {:error, _} -> session
    end
  end

  @doc """
  Asserts that text is visible on the page.

  ## Examples

      session
      |> assert_text_visible("Welcome to Prismatic")
  """
  def assert_text_visible(session, text) do
    Wallaby.Browser.assert_has(session, css("*", text: text))
  end

  @doc """
  Asserts that an alert/flash message is present.

  ## Examples

      session
      |> assert_flash(:success, "Operation completed")
      |> assert_flash(:error, "Invalid credentials")
  """
  def assert_flash(session, type, message) do
    class =
      case type do
        :success -> "alert-success"
        :info -> "alert-info"
        :warning -> "alert-warning"
        :error -> "alert-danger"
      end

    Wallaby.Browser.assert_has(session, css(".#{class}", text: message))
  end

  # ============================================================================
  # Screenshot Helpers
  # ============================================================================

  @doc """
  Takes a screenshot with a custom name.

  Screenshots are saved to `tmp/wallaby_screenshots/`.

  ## Examples

      session
      |> take_screenshot("dashboard-loaded")
      |> click(button("Export"))
      |> take_screenshot("export-modal-open")
  """
  def take_screenshot(session, name) do
    timestamp = DateTime.to_unix(DateTime.utc_now() |> DateTime.truncate(:second))
    filename = "#{name}_#{timestamp}.png"
    Wallaby.Browser.take_screenshot(session, name: filename)
    session
  end

  @doc """
  Takes a screenshot for debugging purposes.

  Includes test name and timestamp in filename.

  ## Examples

      session
      |> debug_screenshot()
  """
  def debug_screenshot(session) do
    test_name = ExUnit.Case.get_test_name() || "unknown_test"
    sanitized_name = String.replace(test_name, ~r/[^a-zA-Z0-9_-]/, "_")
    take_screenshot(session, "debug_#{sanitized_name}")
  end

  # ============================================================================
  # Performance Helpers
  # ============================================================================

  @doc """
  Measures the time taken to execute a function.

  Returns `{duration_ms, session}`.

  ## Examples

      {duration, session} =
        measure_time(session, fn s ->
          visit(s, "/dashboard")
        end)

      assert duration < 3000, "Dashboard load too slow: \#{duration}ms"
  """
  def measure_time(session, fun) do
    start_time = System.monotonic_time(:millisecond)
    session = fun.(session)
    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    {duration, session}
  end

  @doc """
  Asserts that a page loads within a specified time.

  ## Examples

      session
      |> visit("/dashboard")
      |> assert_load_time(3000)
  """
  def assert_load_time(session, max_ms, check_element \\ css("body")) do
    start_time = System.monotonic_time(:millisecond)

    session = wait_for(session, check_element, timeout: max_ms)

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    assert duration < max_ms,
           "Page load too slow: #{duration}ms (expected < #{max_ms}ms)"

    session
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  defp build_session_metadata(tags) do
    %{
      test_name: ExUnit.Case.get_test_name(),
      async: tags[:async] || false,
      authenticated: tags[:authenticated] || false
    }
  end

  defp capture_screenshot_on_failure(session) do
    test_name = ExUnit.Case.get_test_name() || "unknown_test"

    # Check if test failed
    case ExUnit.Case.get_failure() do
      nil ->
        :ok

      _failure ->
        sanitized_name = String.replace(test_name, ~r/[^a-zA-Z0-9_-]/, "_")
        timestamp = DateTime.to_unix(DateTime.utc_now() |> DateTime.truncate(:second))
        filename = "FAILURE_#{sanitized_name}_#{timestamp}.png"

        try do
          Wallaby.Browser.take_screenshot(session, name: filename)
          IO.puts("\n📸 Screenshot captured: tmp/wallaby_screenshots/#{filename}")
        rescue
          e ->
            IO.puts("\n⚠️  Failed to capture screenshot: #{inspect(e)}")
        end
    end
  end

  defp wait_until(session, timeout, interval, condition_fn) do
    wait_until_impl(session, timeout, interval, condition_fn, System.monotonic_time(:millisecond))
  end

  defp wait_until_impl(session, timeout, interval, condition_fn, start_time) do
    elapsed = System.monotonic_time(:millisecond) - start_time

    cond do
      condition_fn.() ->
        session

      elapsed >= timeout ->
        flunk("Condition not met within #{timeout}ms")

      true ->
        # ARCHER SUPREME: Non-blocking async polling pattern
        receive do
        after
          interval ->
            wait_until_impl(session, timeout, interval, condition_fn, start_time)
        end
    end
  end
end
