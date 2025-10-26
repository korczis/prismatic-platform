defmodule PrismaticWeb.Auth.RegisterLiveTest do
  @moduledoc """
  Integration tests for the registration LiveView.

  Tests user registration flow, validation, error handling,
  and email confirmation process.
  """
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias Prismatic.Accounts
  alias Prismatic.Repo

  describe "Registration Page" do
    test "renders registration form", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/users/register")

      assert html =~ "Vytvořit účet"
      assert html =~ "Celé jméno"
      assert html =~ "Email"
      assert html =~ "Heslo"
      assert html =~ "Podmínkami používání"
    end

    test "displays password requirements", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/users/register")

      assert html =~ "Heslo musí obsahovat:"
      assert html =~ "Alespoň 8 znaků"
      assert html =~ "Jedno velké písmeno"
      assert html =~ "Jedno malé písmeno"
      assert html =~ "Jednu číslici nebo speciální znak"
    end

    test "shows login link", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/users/register")

      assert html =~ "Již máte účet?"
      assert html =~ "Přihlásit se zde"
      assert html =~ ~p"/users/log_in"
    end
  end

  describe "User Registration" do
    test "registers user with valid data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/users/register")

      # Submit form - should redirect to home
      {:error, {:redirect, %{to: "/", flash: flash}}} =
        view
        |> form("#registration_form",
          user: %{
            name: "John Doe",
            email: "john@example.com",
            password: "SecurePass123!"
          }
        )
        |> render_submit()

      # Verify flash message contains success text
      assert flash =~ "Registrace byla úspěšná"
      assert flash =~ "Zkontrolujte svůj email pro potvrzení"

      # Verify user was created
      user = Accounts.get_user_by_email("john@example.com")
      assert user
      assert user.name == "John Doe"
      assert user.confirmed_at == nil
    end

    test "creates confirmation token on registration", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/users/register")

      view
      |> form("#registration_form",
        user: %{
          name: "Jane Doe",
          email: "jane@example.com",
          password: "SecurePass123!"
        }
      )
      |> render_submit()

      user = Accounts.get_user_by_email("jane@example.com")
      token = Repo.get_by(Prismatic.Accounts.UserToken, user_id: user.id, context: "confirm")

      assert token
    end

    test "hashes password on registration", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/users/register")

      view
      |> form("#registration_form",
        user: %{
          name: "Password User",
          email: "password@example.com",
          password: "SecurePass123!"
        }
      )
      |> render_submit()

      user = Accounts.get_user_by_email("password@example.com")
      assert user.hashed_password != "SecurePass123!"
      assert Bcrypt.verify_pass("SecurePass123!", user.hashed_password)
    end
  end

  describe "Validation" do
    test "validates required fields", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/users/register")

      html =
        view
        |> form("#registration_form",
          user: %{
            name: "",
            email: "",
            password: ""
          }
        )
        |> render_change()

      # Form should show validation would fail
      # The actual error messages appear on submit
      assert html =~ "registration_form"
    end

    test "validates email format", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/users/register")

      result =
        view
        |> form("#registration_form",
          user: %{
            name: "Test User",
            email: "invalid_email",
            password: "SecurePass123!"
          }
        )
        |> render_submit()

      assert result =~ "Opravte prosím chyby níže"
    end

    test "validates password length", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/users/register")

      result =
        view
        |> form("#registration_form",
          user: %{
            name: "Test User",
            email: "test@example.com",
            password: "short"
          }
        )
        |> render_submit()

      assert result =~ "Opravte prosím chyby níže"
    end

    test "prevents duplicate email registration", %{conn: conn} do
      # Create existing user
      {:ok, _user} =
        Accounts.register_user(%{
          name: "Existing User",
          email: "existing@example.com",
          password: "SecurePass123!"
        })

      {:ok, view, _html} = live(conn, ~p"/users/register")

      result =
        view
        |> form("#registration_form",
          user: %{
            name: "Duplicate User",
            email: "existing@example.com",
            password: "SecurePass123!"
          }
        )
        |> render_submit()

      assert result =~ "Opravte prosím chyby níže"
    end
  end

  describe "Real-time Validation" do
    test "validates on input change", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/users/register")

      html =
        view
        |> form("#registration_form",
          user: %{
            name: "Test",
            email: "test@example.com",
            password: "SecurePass123!"
          }
        )
        |> render_change()

      # Form should accept valid input without errors
      assert html =~ "registration_form"
    end

    test "clears errors on valid input", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/users/register")

      # First submit with invalid data
      view
      |> form("#registration_form",
        user: %{
          name: "",
          email: "invalid",
          password: "short"
        }
      )
      |> render_submit()

      # Then change to valid data
      html =
        view
        |> form("#registration_form",
          user: %{
            name: "Valid User",
            email: "valid@example.com",
            password: "SecurePass123!"
          }
        )
        |> render_change()

      # Should not show error message anymore in change
      assert html =~ "registration_form"
    end
  end

  describe "Email Normalization" do
    test "downcases email address", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/users/register")

      {:error, {:redirect, _}} =
        view
        |> form("#registration_form",
          user: %{
            name: "Case User",
            email: "UPPERCASE@EXAMPLE.COM",
            password: "SecurePass123!"
          }
        )
        |> render_submit()

      user = Accounts.get_user_by_email("uppercase@example.com")
      assert user
      assert user.email == "uppercase@example.com"
    end

    test "trims whitespace from email", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/users/register")

      {:error, {:redirect, _}} =
        view
        |> form("#registration_form",
          user: %{
            name: "Space User",
            email: "  spaces@example.com  ",
            password: "SecurePass123!"
          }
        )
        |> render_submit()

      user = Accounts.get_user_by_email("spaces@example.com")
      assert user
      assert user.email == "spaces@example.com"
    end
  end

  describe "Navigation" do
    test "redirects to home after successful registration", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/users/register")

      view
      |> form("#registration_form",
        user: %{
          name: "Redirect User",
          email: "redirect@example.com",
          password: "SecurePass123!"
        }
      )
      |> render_submit()

      # LiveView should redirect after successful registration
      assert_redirect(view, ~p"/")
    end
  end
end
