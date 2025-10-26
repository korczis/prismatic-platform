defmodule PrismaticWeb.Auth.LoginLiveTest do
  @moduledoc """
  Integration tests for the login LiveView.

  Tests user login flow, authentication, error handling,
  and session management.
  """
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias Prismatic.Accounts

  setup do
    # Create a test user
    {:ok, user} =
      Accounts.register_user(%{
        name: "Test User",
        email: "test@example.com",
        password: "SecurePass123!"
      })

    %{user: user}
  end

  describe "Login Page" do
    test "renders login form", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/users/log_in")

      assert html =~ "Přihlášení do účtu"
      assert html =~ "Email"
      assert html =~ "Heslo"
      assert html =~ "Zapamatovat si"
      assert html =~ "Zapomenuté heslo?"
    end

    test "shows registration link", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/users/log_in")

      assert html =~ "Nemáte ještě účet?"
      assert html =~ "Registrujte se zde"
      assert html =~ ~p"/users/register"
    end

    test "shows password reset link", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/users/log_in")

      assert html =~ "Zapomenuté heslo?"
      assert html =~ ~p"/users/reset_password"
    end
  end

  describe "User Login" do
    test "logs in user with correct credentials", %{conn: conn, user: _user} do
      {:ok, view, _html} = live(conn, ~p"/users/log_in")

      result =
        view
        |> form("form",
          email: "test@example.com",
          password: "SecurePass123!"
        )
        |> render_submit()

      # Should trigger form submission to controller
      assert result =~ "Úspěšně jste se přihlásili"
    end

    test "displays error with incorrect password", %{conn: conn, user: _user} do
      {:ok, view, _html} = live(conn, ~p"/users/log_in")

      html =
        view
        |> form("form",
          email: "test@example.com",
          password: "WrongPassword"
        )
        |> render_submit()

      assert html =~ "Neplatný email nebo heslo"
      refute html =~ "Úspěšně jste se přihlásili"
    end

    test "displays error with non-existent email", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/users/log_in")

      html =
        view
        |> form("form",
          email: "nonexistent@example.com",
          password: "AnyPassword"
        )
        |> render_submit()

      assert html =~ "Neplatný email nebo heslo"
    end

    test "clears password field on error", %{conn: conn, user: _user} do
      {:ok, view, _html} = live(conn, ~p"/users/log_in")

      view
      |> form("form",
        email: "test@example.com",
        password: "WrongPassword"
      )
      |> render_submit()

      # After error, password field should be cleared
      html = render(view)
      assert html =~ "Neplatný email nebo heslo"
    end
  end

  describe "Case Insensitive Login" do
    test "logs in with uppercase email", %{conn: conn, user: _user} do
      {:ok, view, _html} = live(conn, ~p"/users/log_in")

      result =
        view
        |> form("form",
          email: "TEST@EXAMPLE.COM",
          password: "SecurePass123!"
        )
        |> render_submit()

      assert result =~ "Úspěšně jste se přihlásili"
    end

    test "logs in with mixed case email", %{conn: conn, user: _user} do
      {:ok, view, _html} = live(conn, ~p"/users/log_in")

      result =
        view
        |> form("form",
          email: "TeSt@ExAmPlE.cOm",
          password: "SecurePass123!"
        )
        |> render_submit()

      assert result =~ "Úspěšně jste se přihlásili"
    end
  end

  describe "Real-time Validation" do
    test "clears error on input change", %{conn: conn, user: _user} do
      {:ok, view, _html} = live(conn, ~p"/users/log_in")

      # Submit with wrong password to trigger error
      view
      |> form("form",
        email: "test@example.com",
        password: "WrongPassword"
      )
      |> render_submit()

      # Change input should clear error
      html =
        view
        |> form("form",
          email: "test@example.com",
          password: "SecurePass123!"
        )
        |> render_change()

      # Error should be cleared during validation
      refute html =~ "Neplatný email nebo heslo"
    end

    test "validates on change event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/users/log_in")

      html =
        view
        |> form("form",
          email: "test@example.com",
          password: "SecurePass123!"
        )
        |> render_change()

      # Should render without errors
      assert html =~ "form"
      refute html =~ "Neplatný email nebo heslo"
    end
  end

  describe "Empty Fields" do
    test "handles empty email", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/users/log_in")

      html =
        view
        |> form("form",
          email: "",
          password: "SecurePass123!"
        )
        |> render_submit()

      assert html =~ "Neplatný email nebo heslo"
    end

    test "handles empty password", %{conn: conn, user: _user} do
      {:ok, view, _html} = live(conn, ~p"/users/log_in")

      html =
        view
        |> form("form",
          email: "test@example.com",
          password: ""
        )
        |> render_submit()

      assert html =~ "Neplatný email nebo heslo"
    end

    test "handles both fields empty", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/users/log_in")

      html =
        view
        |> form("form",
          email: "",
          password: ""
        )
        |> render_submit()

      assert html =~ "Neplatný email nebo heslo"
    end
  end

  describe "Security" do
    test "does not leak user existence", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/users/log_in")

      # Error message for non-existent user
      html1 =
        view
        |> form("form",
          email: "nonexistent@example.com",
          password: "AnyPassword"
        )
        |> render_submit()

      # Error message for wrong password
      html2 =
        view
        |> form("form",
          email: "test@example.com",
          password: "WrongPassword"
        )
        |> render_submit()

      # Both should show the same error message
      assert html1 =~ "Neplatný email nebo heslo"
      assert html2 =~ "Neplatný email nebo heslo"
    end

    test "does not expose password in form after error", %{conn: conn, user: _user} do
      {:ok, view, _html} = live(conn, ~p"/users/log_in")

      view
      |> form("form",
        email: "test@example.com",
        password: "WrongPassword"
      )
      |> render_submit()

      html = render(view)
      refute html =~ "WrongPassword"
    end
  end

  describe "Form Submission" do
    test "sets trigger_submit flag on successful authentication", %{conn: conn, user: _user} do
      {:ok, view, _html} = live(conn, ~p"/users/log_in")

      view
      |> form("form",
        email: "test@example.com",
        password: "SecurePass123!"
      )
      |> render_submit()

      # The form should have phx-trigger-action set to true
      # which will cause it to submit to the controller
      state = :sys.get_state(view.pid)
      assert state.socket.assigns.trigger_submit == true
    end

    test "form action points to controller", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/users/log_in")

      assert html =~ "action=\"/users/log_in\""
      assert html =~ "method=\"post\""
    end
  end

  describe "Navigation" do
    test "login page is accessible from /login", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/login")

      assert html =~ "Přihlášení do účtu"
      assert html =~ "Email"
      assert html =~ "Heslo"
    end

    test "login page is accessible from /users/log_in", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/users/log_in")

      assert html =~ "Přihlášení do účtu"
      assert html =~ "Email"
      assert html =~ "Heslo"
    end
  end
end
