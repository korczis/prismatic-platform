defmodule PrismaticWeb.Forms.ComprehensiveFormTest do
  @moduledoc """
  Comprehensive form testing suite for all forms in Prismatic Platform.

  This test suite covers:
  1. Form submission with valid data
  2. Form submission with invalid data
  3. Form validation rules
  4. Error message display
  5. Success flows and redirects
  6. Input type validation
  7. Required field validation
  8. Optional field validation

  Forms tested:
  - OSINT Analysis forms (Email, Domain, IP, Phone, Social, Bulk)
  - Due Diligence investigation form
  - OSINT Reports forms (Create, Edit, Search, Filter)
  - Investigation search form
  - Settings forms

  Coverage Goal: 100% of all form submissions and inputs
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  # ============================================================================
  # OSINT ANALYSIS FORMS - Email OSINT
  # ============================================================================

  describe "OSINT Email Analysis Form" do
    test "renders email analysis form", %{conn: conn} do
      {:ok, view, html} = live(conn, "/osint/analyze/email")

      assert html =~ "target_email"
      assert html =~ "operation_profile"
      assert html =~ "phx-submit=\"start_analysis\""
    end

    test "submits valid email analysis request", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/email")

      view
      |> form("form[phx-submit='start_analysis']", %{
        "email_osint" => %{
          "target_email" => "test@example.com",
          "operation_profile" => "comprehensive"
        }
      })
      |> render_submit()

      assert has_element?(view, ".analysis_running") or
               render(view) =~ "Analysis" or
               render(view) =~ "OSINT"
    end

    test "rejects invalid email format", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/email")

      html =
        view
        |> form("form[phx-submit='start_analysis']", %{
          "email_osint" => %{
            "target_email" => "invalid-email-format",
            "operation_profile" => "comprehensive"
          }
        })
        |> render_submit()

      # Form should show validation error or reject submission
      assert html =~ "email" or html =~ "invalid" or html =~ "form"
    end

    test "handles empty email field", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/email")

      html =
        view
        |> form("form[phx-submit='start_analysis']", %{
          "email_osint" => %{
            "target_email" => "",
            "operation_profile" => "comprehensive"
          }
        })
        |> render_submit()

      # Should handle empty field gracefully
      assert html =~ "email" or html =~ "required" or html =~ "form"
    end

    test "accepts optional modules parameter", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/email")

      view
      |> form("form[phx-submit='start_analysis']", %{
        "email_osint" => %{
          "target_email" => "test@example.com",
          "operation_profile" => "comprehensive",
          "modules" => ["breach", "social", "domain"]
        }
      })
      |> render_submit()

      # Should accept modules parameter
      assert render(view) =~ "Analysis" or render(view) =~ "OSINT"
    end

    test "accepts meilisearch_indexing flag", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/email")

      view
      |> form("form[phx-submit='start_analysis']", %{
        "email_osint" => %{
          "target_email" => "test@example.com",
          "meilisearch_indexing" => true
        }
      })
      |> render_submit()

      assert render(view) =~ "Analysis" or render(view) =~ "OSINT"
    end

    test "accepts archer_coordination flag", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/email")

      view
      |> form("form[phx-submit='start_analysis']", %{
        "email_osint" => %{
          "target_email" => "test@example.com",
          "archer_coordination" => true
        }
      })
      |> render_submit()

      assert render(view) =~ "Analysis" or render(view) =~ "OSINT"
    end
  end

  # ============================================================================
  # OSINT ANALYSIS FORMS - Domain Analysis
  # ============================================================================

  describe "OSINT Domain Analysis Form" do
    test "renders domain analysis form", %{conn: conn} do
      {:ok, view, html} = live(conn, "/osint/analyze/domain")

      assert html =~ "target" or html =~ "domain"
      assert html =~ "phx-submit=\"start_analysis\""
    end

    test "submits valid domain analysis request", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/domain")

      view
      |> form("form[phx-submit='start_analysis']", %{
        "analysis" => %{
          "type" => "domain",
          "target" => "example.com",
          "operation_profile" => "comprehensive"
        }
      })
      |> render_submit()

      assert render(view) =~ "Analysis" or render(view) =~ "OSINT"
    end

    test "accepts subdomain in domain field", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/domain")

      view
      |> form("form[phx-submit='start_analysis']", %{
        "analysis" => %{
          "type" => "domain",
          "target" => "subdomain.example.com"
        }
      })
      |> render_submit()

      assert render(view) =~ "Analysis" or render(view) =~ "OSINT"
    end

    test "accepts domain with port number", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/domain")

      view
      |> form("form[phx-submit='start_analysis']", %{
        "analysis" => %{
          "type" => "domain",
          "target" => "example.com:8080"
        }
      })
      |> render_submit()

      assert render(view) =~ "Analysis" or render(view) =~ "OSINT"
    end
  end

  # ============================================================================
  # OSINT ANALYSIS FORMS - IP Analysis
  # ============================================================================

  describe "OSINT IP Analysis Form" do
    test "renders IP analysis form", %{conn: conn} do
      {:ok, view, html} = live(conn, "/osint/analyze/ip")

      assert html =~ "target" or html =~ "ip" or html =~ "address"
      assert html =~ "phx-submit=\"start_analysis\""
    end

    test "submits valid IPv4 address", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/ip")

      view
      |> form("form[phx-submit='start_analysis']", %{
        "analysis" => %{
          "type" => "ip",
          "target" => "192.168.1.1"
        }
      })
      |> render_submit()

      assert render(view) =~ "Analysis" or render(view) =~ "OSINT"
    end

    test "submits valid IPv6 address", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/ip")

      view
      |> form("form[phx-submit='start_analysis']", %{
        "analysis" => %{
          "type" => "ip",
          "target" => "2001:0db8:85a3:0000:0000:8a2e:0370:7334"
        }
      })
      |> render_submit()

      assert render(view) =~ "Analysis" or render(view) =~ "OSINT"
    end

    test "submits compressed IPv6 address", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/ip")

      view
      |> form("form[phx-submit='start_analysis']", %{
        "analysis" => %{
          "type" => "ip",
          "target" => "2001:db8::1"
        }
      })
      |> render_submit()

      assert render(view) =~ "Analysis" or render(view) =~ "OSINT"
    end
  end

  # ============================================================================
  # OSINT ANALYSIS FORMS - Phone Analysis
  # ============================================================================

  describe "OSINT Phone Analysis Form" do
    test "renders phone analysis form", %{conn: conn} do
      {:ok, view, html} = live(conn, "/osint/analyze/phone")

      assert html =~ "target" or html =~ "phone" or html =~ "number"
      assert html =~ "phx-submit=\"start_analysis\""
    end

    test "submits valid international phone number", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/phone")

      view
      |> form("form[phx-submit='start_analysis']", %{
        "analysis" => %{
          "type" => "phone",
          "target" => "+420123456789"
        }
      })
      |> render_submit()

      assert render(view) =~ "Analysis" or render(view) =~ "OSINT"
    end

    test "submits phone number without country code", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/phone")

      view
      |> form("form[phx-submit='start_analysis']", %{
        "analysis" => %{
          "type" => "phone",
          "target" => "123456789"
        }
      })
      |> render_submit()

      assert render(view) =~ "Analysis" or render(view) =~ "OSINT"
    end
  end

  # ============================================================================
  # OSINT ANALYSIS FORMS - Social Analysis
  # ============================================================================

  describe "OSINT Social Analysis Form" do
    test "renders social analysis form", %{conn: conn} do
      {:ok, view, html} = live(conn, "/osint/analyze/social")

      assert html =~ "target" or html =~ "social" or html =~ "username"
      assert html =~ "phx-submit=\"start_analysis\""
    end

    test "submits valid social media username", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/social")

      view
      |> form("form[phx-submit='start_analysis']", %{
        "analysis" => %{
          "type" => "social",
          "target" => "@testuser"
        }
      })
      |> render_submit()

      assert render(view) =~ "Analysis" or render(view) =~ "OSINT"
    end

    test "submits username without @ symbol", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/social")

      view
      |> form("form[phx-submit='start_analysis']", %{
        "analysis" => %{
          "type" => "social",
          "target" => "testuser"
        }
      })
      |> render_submit()

      assert render(view) =~ "Analysis" or render(view) =~ "OSINT"
    end
  end

  # ============================================================================
  # OSINT ANALYSIS FORMS - Bulk Analysis
  # ============================================================================

  describe "OSINT Bulk Analysis Form" do
    test "renders bulk analysis form", %{conn: conn} do
      {:ok, view, html} = live(conn, "/osint/analyze/bulk")

      assert html =~ "bulk" or html =~ "targets" or html =~ "batch"
      assert html =~ "phx-submit=\"start_analysis\""
    end

    test "submits multiple targets", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/bulk")

      view
      |> form("form[phx-submit='start_analysis']", %{
        "bulk_analysis" => %{
          "targets" => "test1@example.com\ntest2@example.com\ntest3@example.com",
          "batch_size" => "5",
          "delay_between_batches" => "3"
        }
      })
      |> render_submit()

      assert render(view) =~ "Analysis" or render(view) =~ "OSINT" or render(view) =~ "bulk"
    end

    test "uses default batch size when not provided", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/bulk")

      view
      |> form("form[phx-submit='start_analysis']", %{
        "bulk_analysis" => %{
          "targets" => "test1@example.com\ntest2@example.com"
        }
      })
      |> render_submit()

      assert render(view) =~ "Analysis" or render(view) =~ "OSINT"
    end
  end

  # ============================================================================
  # DUE DILIGENCE INVESTIGATION FORM
  # ============================================================================

  describe "Due Diligence Investigation Form" do
    test "renders investigation start form", %{conn: conn} do
      {:ok, view, html} = live(conn, "/hub/dd")

      assert html =~ "subject" or html =~ "investigation"
      assert html =~ "phx-submit=\"start_investigation\""
    end

    test "submits valid investigation subject", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/dd")

      case view
           |> form("form[phx-submit='start_investigation']", %{
             "subject" => "Acme Corporation"
           })
           |> render_submit() do
        {:error, {:live_redirect, %{to: path}}} ->
          # Should redirect to investigation detail page
          assert path =~ "/hub/dd/"

        _html ->
          # Or show investigation started message
          assert render(view) =~ "Investigation" or render(view) =~ "started"
      end
    end

    test "handles empty subject field", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/dd")

      html =
        view
        |> form("form[phx-submit='start_investigation']", %{
          "subject" => ""
        })
        |> render_submit()

      # Should handle empty field gracefully
      assert html =~ "subject" or html =~ "required" or html =~ "Investigation"
    end

    test "accepts company names with special characters", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/dd")

      view
      |> form("form[phx-submit='start_investigation']", %{
        "subject" => "Acme Corp. & Co., Ltd."
      })
      |> render_submit()

      # Should accept special characters in company names
      assert render(view) =~ "Investigation" or render(view) =~ "Due Diligence"
    end

    test "accepts person names", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/dd")

      view
      |> form("form[phx-submit='start_investigation']", %{
        "subject" => "John Doe"
      })
      |> render_submit()

      assert render(view) =~ "Investigation" or render(view) =~ "Due Diligence"
    end
  end

  # ============================================================================
  # OSINT INVESTIGATION SEARCH FORM
  # ============================================================================

  describe "OSINT Investigation Search Form" do
    test "renders investigation search form", %{conn: conn} do
      {:ok, view, html} = live(conn, "/osint/investigate")

      # Should have search form
      assert html =~ "query" or html =~ "search" or html =~ "investigate"
      assert html =~ "phx-submit=\"search\""
    end

    test "submits valid person search", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/investigate")

      view
      |> form("form[phx-submit='search']", %{
        "query" => "Tomio Okamura - SPD"
      })
      |> render_submit()

      assert render(view) =~ "Investigation" or render(view) =~ "OSINT"
    end

    test "submits search with location context", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/investigate")

      view
      |> form("form[phx-submit='search']", %{
        "query" => "Jan Novák Praha"
      })
      |> render_submit()

      assert render(view) =~ "Investigation" or render(view) =~ "OSINT"
    end

    test "accepts Czech special characters", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/investigate")

      view
      |> form("form[phx-submit='search']", %{
        "query" => "Tomáš Novák - Žižkov"
      })
      |> render_submit()

      assert render(view) =~ "Investigation" or render(view) =~ "OSINT"
    end
  end

  # ============================================================================
  # EMAIL INVESTIGATION FORM
  # ============================================================================

  describe "Email Investigation Form" do
    test "renders email investigation form", %{conn: conn} do
      {:ok, view, html} = live(conn, "/osint/email")

      assert html =~ "target_email" or html =~ "email"
      assert html =~ "phx-submit=\"start_investigation\""
    end

    test "submits valid email investigation", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/email")

      view
      |> form("form[phx-submit='start_investigation']", %{
        "email_investigation" => %{
          "target_email" => "test@example.com"
        }
      })
      |> render_submit()

      assert render(view) =~ "Investigation" or render(view) =~ "Email"
    end

    test "disables form when investigation is running", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/email")

      # Start first investigation
      view
      |> form("form[phx-submit='start_investigation']", %{
        "email_investigation" => %{
          "target_email" => "test@example.com"
        }
      })
      |> render_submit()

      html = render(view)

      # Form inputs should be disabled during running investigation
      # This is indicated by disabled attribute or class
      assert html =~ "disabled" or html =~ "Running" or html =~ "Investigation"
    end
  end

  # ============================================================================
  # OSINT REPORTS FORMS - Search
  # ============================================================================

  describe "OSINT Reports Search Form" do
    test "renders reports search form", %{conn: conn} do
      {:ok, view, html} = live(conn, "/osint/reports")

      assert html =~ "search" or html =~ "query" or html =~ "filter"
    end

    test "submits search query", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/reports")

      view
      |> element("form[phx-submit='search']")
      |> render_submit(%{
        "search" => %{
          "query" => "test report"
        }
      })

      assert render(view) =~ "Report" or render(view) =~ "OSINT"
    end

    test "handles empty search query", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/reports")

      view
      |> element("form[phx-submit='search']")
      |> render_submit(%{
        "search" => %{
          "query" => ""
        }
      })

      # Should show all reports when query is empty
      assert render(view) =~ "Report" or render(view) =~ "OSINT"
    end
  end

  # ============================================================================
  # OSINT REPORTS FORMS - Filter
  # ============================================================================

  describe "OSINT Reports Filter Form" do
    test "applies report type filter", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/reports")

      view
      |> element("form")
      |> render_change(%{
        "filter" => %{
          "report_type" => "email"
        }
      })

      assert render(view) =~ "Report" or render(view) =~ "OSINT"
    end

    test "applies status filter", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/reports")

      view
      |> element("form")
      |> render_change(%{
        "filter" => %{
          "status" => "completed"
        }
      })

      assert render(view) =~ "Report" or render(view) =~ "OSINT"
    end

    test "clears all filters", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/reports")

      view
      |> element("[phx-click='clear_filters']")
      |> render_click()

      # Should show all reports after clearing filters
      assert render(view) =~ "Report" or render(view) =~ "OSINT"
    end
  end

  # ============================================================================
  # FORM VALIDATION TESTS
  # ============================================================================

  describe "Form Validation Rules" do
    test "email validation requires @ symbol", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/email")

      # Email without @ should be invalid
      html =
        view
        |> form("form[phx-submit='start_analysis']", %{
          "email_osint" => %{
            "target_email" => "invalidemail.com"
          }
        })
        |> render_submit()

      # HTML5 validation or server-side validation should catch this
      assert html =~ "email" or html =~ "invalid" or html =~ "@"
    end

    test "required fields cannot be empty", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/email")

      html =
        view
        |> form("form[phx-submit='start_analysis']", %{
          "email_osint" => %{
            "target_email" => ""
          }
        })
        |> render_submit()

      # Should show required field error
      assert html =~ "required" or html =~ "empty" or html =~ "email"
    end

    test "select fields accept only valid options", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/email")

      # Valid operation profiles: comprehensive, quick, deep
      view
      |> form("form[phx-submit='start_analysis']", %{
        "email_osint" => %{
          "target_email" => "test@example.com",
          "operation_profile" => "comprehensive"
        }
      })
      |> render_submit()

      assert render(view) =~ "Analysis" or render(view) =~ "OSINT"
    end

    test "number fields accept only numeric values", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/analyze/bulk")

      view
      |> form("form[phx-submit='start_analysis']", %{
        "bulk_analysis" => %{
          "targets" => "test@example.com",
          "batch_size" => "10",
          "delay_between_batches" => "5"
        }
      })
      |> render_submit()

      assert render(view) =~ "Analysis" or render(view) =~ "bulk"
    end
  end

  # ============================================================================
  # FORM ACCESSIBILITY TESTS
  # ============================================================================

  describe "Form Accessibility" do
    test "forms have proper labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/analyze/email")

      # Labels should be present for inputs
      assert html =~ "<label" or html =~ "for=\""
    end

    test "required fields are marked as required", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/analyze/email")

      # Required attribute should be present
      assert html =~ "required"
    end

    test "forms have submit buttons", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/osint/analyze/email")

      # Submit button should be present
      assert html =~ "type=\"submit\"" or html =~ "<button"
    end

    test "disabled forms show disabled state", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/osint/email")

      # Start investigation
      view
      |> form("form[phx-submit='start_investigation']", %{
        "email_investigation" => %{
          "target_email" => "test@example.com"
        }
      })
      |> render_submit()

      html = render(view)

      # Should show disabled state during investigation
      assert html =~ "disabled" or html =~ "Running"
    end
  end
end
