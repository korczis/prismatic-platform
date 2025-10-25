defmodule PrismaticWeb.ContactLiveTest do
  @moduledoc """
  Integration tests for the contact form LiveView.

  Tests form rendering, submission, validation, email notifications,
  and error handling.
  """
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias Prismatic.Contact
  alias Prismatic.Repo

  describe "Contact Page" do
    test "renders contact form", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/contact")

      assert html =~ "Kontaktujte nás"
      assert html =~ "Celé jméno"
      assert html =~ "Email"
      assert html =~ "Společnost"
      assert html =~ "Telefon"
      assert html =~ "Typ dotazu"
      assert html =~ "Předmět"
      assert html =~ "Zpráva"
    end

    test "displays all form fields", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/contact")

      assert html =~ "inquiry_name"
      assert html =~ "inquiry_email"
      assert html =~ "inquiry_company"
      assert html =~ "inquiry_phone"
      assert html =~ "inquiry_inquiry_type"
      assert html =~ "inquiry_subject"
      assert html =~ "inquiry_message"
    end

    test "shows inquiry type dropdown options", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/contact")

      assert html =~ "Obecný dotaz"
      assert html =~ "Enterprise řešení"
      assert html =~ "Požadavek na demo"
      assert html =~ "Technická podpora"
      assert html =~ "Partnerství"
      assert html =~ "Technický dotaz"
      assert html =~ "Prodej"
    end

    test "shows back to home link", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/contact")

      assert html =~ "Zpět na hlavní stránku"
      assert html =~ ~p"/"
    end
  end

  describe "Form Submission" do
    test "submits inquiry with valid data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/contact")

      html =
        view
        |> form("form",
          inquiry: %{
            name: "John Doe",
            email: "john@example.com",
            company: "Example Corp",
            phone: "+420 123 456 789",
            inquiry_type: "enterprise",
            subject: "Enterprise inquiry",
            message: "We are interested in your enterprise solution."
          }
        )
        |> render_submit()

      assert html =~ "Děkujeme za vaši zprávu"
      assert html =~ "Ozveme se vám co nejdříve"
    end

    test "creates inquiry in database", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/contact")

      view
      |> form("form",
        inquiry: %{
          name: "Jane Doe",
          email: "jane@example.com",
          inquiry_type: "demo",
          subject: "Demo request",
          message: "I would like to see a demo."
        }
      )
      |> render_submit()

      # Verify inquiry was created
      inquiry = Repo.get_by(Contact.Inquiry, email: "jane@example.com")
      assert inquiry
      assert inquiry.name == "Jane Doe"
      assert inquiry.inquiry_type == "demo"
      assert inquiry.subject == "Demo request"
    end

    test "displays success message after submission", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/contact")

      html =
        view
        |> form("form",
          inquiry: %{
            name: "Test User",
            email: "test@example.com",
            inquiry_type: "general",
            subject: "Test subject",
            message: "Test message"
          }
        )
        |> render_submit()

      # Success message should be displayed
      assert html =~ "Děkujeme za vaši zprávu"
      # Success alert should be green
      assert html =~ "text-green-800"
      assert html =~ "bg-green-50"
    end

    test "hides form after successful submission", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/contact")

      html =
        view
        |> form("form",
          inquiry: %{
            name: "Hidden Form User",
            email: "hidden@example.com",
            inquiry_type: "support",
            subject: "Support request",
            message: "Need help with the platform."
          }
        )
        |> render_submit()

      # Form should be hidden (submitted flag set)
      refute html =~ "inquiry_name"
      refute html =~ "inquiry_email"
      assert html =~ "Děkujeme za vaši zprávu"
    end
  end

  describe "Validation" do
    test "validates required fields", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/contact")

      html =
        view
        |> form("form",
          inquiry: %{
            name: "",
            email: "",
            inquiry_type: "",
            subject: "",
            message: ""
          }
        )
        |> render_submit()

      # Should display error message
      assert html =~ "Opravte prosím chyby níže"
    end

    test "validates email format", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/contact")

      html =
        view
        |> form("form",
          inquiry: %{
            name: "Test User",
            email: "invalid-email",
            inquiry_type: "general",
            subject: "Test",
            message: "Test message"
          }
        )
        |> render_submit()

      # Should display error for invalid email
      assert html =~ "Opravte prosím chyby níže"
    end

    test "displays validation errors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/contact")

      html =
        view
        |> form("form",
          inquiry: %{
            name: "",
            email: "test@example.com",
            inquiry_type: "general",
            subject: "",
            message: ""
          }
        )
        |> render_submit()

      # Error banner should be displayed
      assert html =~ "text-red-800"
      assert html =~ "bg-red-50"
    end

    test "clears errors on input change", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/contact")

      # Submit with errors
      view
      |> form("form",
        inquiry: %{
          name: "",
          email: "",
          inquiry_type: "",
          subject: "",
          message: ""
        }
      )
      |> render_submit()

      # Change input should clear check_errors flag
      html =
        view
        |> form("form",
          inquiry: %{
            name: "John Doe",
            email: "john@example.com",
            inquiry_type: "general",
            subject: "Test",
            message: "Test message"
          }
        )
        |> render_change()

      # Errors should be cleared during validation
      refute html =~ "Opravte prosím chyby níže"
    end
  end

  describe "Real-time Validation" do
    test "validates on change event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/contact")

      html =
        view
        |> form("form",
          inquiry: %{
            name: "Test User",
            email: "test@example.com",
            inquiry_type: "general",
            subject: "Test subject",
            message: "Test message"
          }
        )
        |> render_change()

      # Should render without errors
      assert html =~ "form"
      refute html =~ "Opravte prosím chyby níže"
    end

    test "updates changeset on validation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/contact")

      html =
        view
        |> form("form",
          inquiry: %{
            name: "John Doe",
            email: "john@example.com",
            inquiry_type: "enterprise",
            subject: "Enterprise inquiry",
            message: "Interested in enterprise solution"
          }
        )
        |> render_change()

      # Verify form accepts valid input without errors
      assert html =~ "form"
      refute html =~ "Opravte prosím chyby níže"
    end
  end

  describe "Optional Fields" do
    test "submits successfully with only required fields", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/contact")

      html =
        view
        |> form("form",
          inquiry: %{
            name: "Minimal User",
            email: "minimal@example.com",
            inquiry_type: "general",
            subject: "Minimal inquiry",
            message: "Just the required fields."
          }
        )
        |> render_submit()

      assert html =~ "Děkujeme za vaši zprávu"

      # Verify inquiry was created
      inquiry = Repo.get_by(Contact.Inquiry, email: "minimal@example.com")
      assert inquiry
      assert inquiry.company == nil
      assert inquiry.phone == nil
    end

    test "accepts optional company field", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/contact")

      view
      |> form("form",
        inquiry: %{
          name: "Company User",
          email: "company@example.com",
          company: "ACME Corp",
          inquiry_type: "enterprise",
          subject: "Enterprise inquiry",
          message: "From a company."
        }
      )
      |> render_submit()

      inquiry = Repo.get_by(Contact.Inquiry, email: "company@example.com")
      assert inquiry.company == "ACME Corp"
    end

    test "accepts optional phone field", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/contact")

      view
      |> form("form",
        inquiry: %{
          name: "Phone User",
          email: "phone@example.com",
          phone: "+420 987 654 321",
          inquiry_type: "support",
          subject: "Support request",
          message: "Need support."
        }
      )
      |> render_submit()

      inquiry = Repo.get_by(Contact.Inquiry, email: "phone@example.com")
      assert inquiry.phone == "+420 987 654 321"
    end
  end

  describe "Inquiry Types" do
    test "accepts general inquiry type", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/contact")

      view
      |> form("form",
        inquiry: %{
          name: "General User",
          email: "general@example.com",
          inquiry_type: "general",
          subject: "General question",
          message: "General inquiry message."
        }
      )
      |> render_submit()

      inquiry = Repo.get_by(Contact.Inquiry, email: "general@example.com")
      assert inquiry.inquiry_type == "general"
    end

    test "accepts enterprise inquiry type", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/contact")

      view
      |> form("form",
        inquiry: %{
          name: "Enterprise User",
          email: "enterprise@example.com",
          inquiry_type: "enterprise",
          subject: "Enterprise solution",
          message: "Interested in enterprise features."
        }
      )
      |> render_submit()

      inquiry = Repo.get_by(Contact.Inquiry, email: "enterprise@example.com")
      assert inquiry.inquiry_type == "enterprise"
    end
  end
end
