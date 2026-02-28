defmodule PrismaticWeb.FeatureCase do
  @moduledoc """
  This module defines the test case to be used by Wallaby E2E tests.

  These tests simulate real user interactions with the browser and require
  Chrome/Chromium driver to be installed.

  ## Setup

  Install ChromeDriver:
  ```bash
  brew install chromedriver  # macOS
  # or download from https://chromedriver.chromium.org/
  ```

  ## Usage

  ```elixir
  defmodule MyAppWeb.MyFeatureTest do
    use MyAppWeb.FeatureCase, async: false

    import Wallaby.Query
    import Wallaby.Browser

    feature "user can do something", %{session: session} do
      session
      |> visit("/page")
      |> assert_has(css("h1", text: "Title"))
    end
  end
  ```

  ## Running Tests

  ```bash
  # Run all E2E tests
  mix test --only e2e

  # Run specific test file
  mix test test/prismatic_web/e2e/dashboard_e2e_test.exs

  # Run with screenshots on failure
  WALLABY_SCREENSHOT_ON_FAILURE=true mix test --only e2e
  ```
  """

  use ExUnit.CaseTemplate

  alias Ecto.Adapters.SQL.Sandbox

  using do
    quote do
      use Wallaby.Feature

      import PrismaticWeb.FeatureCase
      import Wallaby.Browser
      import Wallaby.Query

      # Allow time for JavaScript to load and execute
      @default_timeout 10_000
      @chart_timeout 35_000
    end
  end

  setup tags do
    # Setup database sandbox
    Prismatic.DataCase.setup_sandbox(tags)
    pid = Sandbox.start_owner!(PrismaticWeb.Repo, shared: not Map.get(tags, :async))
    on_exit(fn -> Sandbox.stop_owner(pid) end)

    # Create authenticated user session if needed
    metadata =
      if Map.get(tags, :authenticated) do
        user = create_test_user()
        session = create_test_session(user)
        %{user: user, session_token: session.token}
      else
        %{}
      end

    {:ok, session} = Wallaby.start_session()
    metadata = Map.put(metadata, :session, session)

    on_exit(fn ->
      Wallaby.end_session(session)
    end)

    {:ok, metadata}
  end

  @doc """
  Creates a test user for authentication purposes.
  """
  def create_test_user do
    unique_id = System.unique_integer([:positive])
    email = "test_user_#{unique_id}@example.com"

    {:ok, user} =
      PrismaticWeb.Accounts.register_user(%{
        email: email,
        password: "SecureTestPassword123!"
      })

    user
  end

  @doc """
  Creates a session for the given user.
  """
  def create_test_session(user) do
    {:ok, session} = PrismaticWeb.Accounts.Sessions.create_session(user)
    session
  end

  @doc """
  Authenticates the browser session by setting the session cookie.
  """
  def authenticate_session(session, token) do
    # Visit a page first to establish domain
    session
    |> Wallaby.Browser.visit("/")
    |> Wallaby.Browser.execute_script("document.cookie = 'user_token=#{token}; path=/;'")
  end

  @doc """
  Waits for an element to appear on the page.
  """
  @spec wait_for_element(Wallaby.Session.t(), Wallaby.Query.t(), integer()) ::
          Wallaby.Session.t()
  def wait_for_element(session, %Wallaby.Query{} = query, _timeout \\ 10_000) do
    import Wallaby.Browser
    # Wallaby's assert_has/2 already includes default wait behavior
    assert_has(session, query)
  end

  @doc """
  Takes a screenshot for debugging purposes.
  """
  def take_debug_screenshot(session, name) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
    filename = "#{name}_#{timestamp}.png"
    Wallaby.Browser.take_screenshot(session, name: filename)
  end
end
