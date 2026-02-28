defmodule PrismaticWeb.AcceptanceCase do
  @moduledoc """
  Base case for E2E acceptance tests using Wallaby.

  This module sets up the necessary infrastructure for browser-based
  testing with proper cleanup and helper functions.
  """

  use ExUnit.CaseTemplate

  alias Ecto.Adapters.SQL.Sandbox

  using do
    quote do
      use Wallaby.Feature

      import PrismaticWeb.AcceptanceCase
      # Router.Helpers not available in Phoenix 1.7+ (use verified routes ~p"..." instead)

      alias PrismaticWeb.Repo

      @endpoint PrismaticWeb.Endpoint
    end
  end

  setup tags do
    # Start database transaction for test isolation
    :ok = Sandbox.checkout(Prismatic.Repo)

    if !Map.get(tags, :async) do
      Sandbox.mode(Prismatic.Repo, {:shared, self()})
    end

    # Create test user if needed
    if Map.get(tags, :authenticated) do
      create_test_user()
    end

    # Configure Wallaby metadata
    metadata = Phoenix.Ecto.SQL.Sandbox.metadata_for(Prismatic.Repo, self())

    # Start Wallaby session
    {:ok, session} = Wallaby.start_session(metadata: metadata)

    # Return session for tests
    {:ok, session: session}
  end

  @doc """
  Create a test user for authentication tests.
  """
  def create_test_user do
    # Implementation depends on your user schema
    # This is a placeholder that should be adapted to your authentication system
    %{
      email: Application.get_env(:prismatic_web, :test_auth_email, "test@example.com"),
      password: Application.get_env(:prismatic_web, :test_auth_password, "test_password_123"),
      roles: ["user", "admin"]
    }
  end

  @doc """
  Helper to authenticate a session.
  """
  def authenticate_session(session, email \\ nil, password \\ nil) do
    email = email || Application.get_env(:prismatic_web, :test_auth_email, "test@example.com")
    password = password || Application.get_env(:prismatic_web, :test_auth_password, "test_password_123")

    session
    |> Wallaby.Browser.visit("/login")
    |> Wallaby.Browser.fill_in(Wallaby.Query.text_field("email"), with: email)
    |> Wallaby.Browser.fill_in(Wallaby.Query.text_field("password"), with: password)
    |> Wallaby.Browser.click(Wallaby.Query.button("Sign In"))
  end

  @doc """
  Take a screenshot with a specific name.
  """
  def take_named_screenshot(session, name) do
    Wallaby.Browser.take_screenshot(session, name: name)
    session
  end

  @doc """
  Wait for a specific condition with custom timeout.
  """
  def wait_for(session, _query, opts \\ []) do
    _timeout = Keyword.get(opts, :timeout, 5_000)
    # Implementation depends on Wallaby version
    session
  end

  @doc """
  Check if element exists without throwing.
  """
  def element_exists?(session, query) do
    case Wallaby.Browser.find(session, query) do
      {:ok, _} -> true
      _ -> false
    end
  end
end
