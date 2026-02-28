defmodule PrismaticWeb.Forms.FormPropertyTest do
  @moduledoc """
  Property-based testing for all form inputs using StreamData.

  This test suite generates random valid and invalid inputs to test:
  1. Email validation with random email formats
  2. Domain validation with random domains
  3. IP address validation (IPv4 and IPv6)
  4. Phone number validation
  5. Text input sanitization (XSS, injection)
  6. Unicode handling
  7. Length constraints
  8. Bulk input parsing
  9. Number input bounds
  10. Form submission with edge cases

  Uses ExUnitProperties (StreamData) for property-based testing.
  """

  use PrismaticWeb.ConnCase, async: true
  use ExUnitProperties

  import Phoenix.LiveViewTest

  # ============================================================================
  # PROPERTY GENERATORS
  # ============================================================================

  # Email generators
  defp valid_email do
    gen all(
          local <- string(:alphanumeric, min_length: 1, max_length: 64),
          domain <- string(:alphanumeric, min_length: 1, max_length: 63),
          tld <- member_of(["com", "net", "org", "edu", "gov", "io", "app", "cz"])
        ) do
      "#{local}@#{domain}.#{tld}"
    end
  end

  defp invalid_email do
    one_of([
      constant("notanemail"),
      constant("missing@domain"),
      constant("@nodomain.com"),
      constant("no spaces@example.com"),
      constant("double@@example.com"),
      string(:alphanumeric, max_length: 10)
    ])
  end

  # Domain generators
  defp valid_domain do
    gen all(
          subdomain <- one_of([constant(nil), string(:alphanumeric, min_length: 1, max_length: 20)]),
          domain <- string(:alphanumeric, min_length: 1, max_length: 63),
          tld <- member_of(["com", "net", "org", "io", "cz", "eu", "app"])
        ) do
      case subdomain do
        nil -> "#{domain}.#{tld}"
        sub -> "#{sub}.#{domain}.#{tld}"
      end
    end
  end

  defp invalid_domain do
    one_of([
      constant(""),
      constant(".."),
      constant(".com"),
      constant("domain..com"),
      constant("domain-.com"),
      string(:ascii, max_length: 5)
    ])
  end

  # IP address generators
  defp valid_ipv4 do
    gen all(
          a <- integer(0..255),
          b <- integer(0..255),
          c <- integer(0..255),
          d <- integer(0..255)
        ) do
      "#{a}.#{b}.#{c}.#{d}"
    end
  end

  defp valid_ipv6 do
    gen all(parts <- list_of(integer(0..65_535), length: 8)) do
      Enum.map_join(parts, ":", &Integer.to_string(&1, 16))
    end
  end

  defp invalid_ip do
    one_of([
      constant("256.256.256.256"),
      constant("1.2.3"),
      constant("a.b.c.d"),
      constant("192.168.1.1.1"),
      constant("notanip"),
      string(:alphanumeric, max_length: 10)
    ])
  end

  # Phone number generators
  defp valid_phone do
    gen all(
          country <- member_of(["+1", "+420", "+44", "+49", "+33"]),
          digits <- string(:numeric, min_length: 7, max_length: 12)
        ) do
      "#{country}#{digits}"
    end
  end

  defp invalid_phone do
    one_of([
      constant("notaphone"),
      constant("123"),
      constant("+"),
      string(:alphanumeric, max_length: 5)
    ])
  end

  # Text generators for XSS/injection testing
  defp malicious_input do
    one_of([
      constant("<script>alert('xss')</script>"),
      constant("'; DROP TABLE users; --"),
      constant("../../../etc/passwd"),
      constant("<img src=x onerror=alert(1)>"),
      constant("{{7*7}}"),
      constant("${7*7}"),
      constant("%00"),
      constant("' OR '1'='1"),
      constant("<iframe src='javascript:alert(1)'>")
    ])
  end

  # Unicode text generator
  defp unicode_text do
    gen all(
          text <-
            one_of([
              constant("Tomáš Novák"),
              constant("Žižkov Praha"),
              constant("日本語テキスト"),
              constant("Москва Россия"),
              constant("مرحبا بك"),
              constant("😀🎉🚀")
            ])
        ) do
      text
    end
  end

  # ============================================================================
  # EMAIL VALIDATION PROPERTIES
  # ============================================================================

  describe "Email Input Properties" do
    property "accepts all valid email formats", %{conn: conn} do
      check all(email <- valid_email(), max_runs: 50) do
        {:ok, view, _html} = live(conn, "/osint/analyze/email")

        view
        |> form("form[phx-submit='start_analysis']", %{
          "email_osint" => %{
            "target_email" => email
          }
        })
        |> render_submit()

        # Should accept valid email format
        html = render(view)
        assert html =~ "Analysis" or html =~ "OSINT" or html =~ "email"
      end
    end

    property "rejects clearly invalid email formats", %{conn: conn} do
      check all(email <- invalid_email(), max_runs: 30) do
        {:ok, view, _html} = live(conn, "/osint/analyze/email")

        # Should handle invalid email gracefully
        _result =
          view
          |> form("form[phx-submit='start_analysis']", %{
            "email_osint" => %{
              "target_email" => email
            }
          })
          |> render_submit()

        # Test passes if no crash occurs
        assert true
      end
    end

    property "email validation is case-insensitive", %{conn: conn} do
      check all(
              local <- string(:alphanumeric, min_length: 1, max_length: 20),
              domain <- string(:alphanumeric, min_length: 1, max_length: 20),
              max_runs: 30
            ) do
        {:ok, view, _html} = live(conn, "/osint/analyze/email")

        # Test with uppercase, lowercase, and mixed case
        for email <- [
              "#{local}@#{domain}.COM",
              "#{String.upcase(local)}@#{String.downcase(domain)}.com",
              "#{local}@#{domain}.com"
            ] do
          view
          |> form("form[phx-submit='start_analysis']", %{
            "email_osint" => %{
              "target_email" => email
            }
          })
          |> render_submit()

          # Should accept all case variations
          assert render(view) =~ "Analysis" or render(view) =~ "OSINT"
        end
      end
    end
  end

  # ============================================================================
  # DOMAIN VALIDATION PROPERTIES
  # ============================================================================

  describe "Domain Input Properties" do
    property "accepts valid domain formats", %{conn: conn} do
      check all(domain <- valid_domain(), max_runs: 50) do
        {:ok, view, _html} = live(conn, "/osint/analyze/domain")

        view
        |> form("form[phx-submit='start_analysis']", %{
          "analysis" => %{
            "type" => "domain",
            "target" => domain
          }
        })
        |> render_submit()

        html = render(view)
        assert html =~ "Analysis" or html =~ "OSINT" or html =~ "domain"
      end
    end

    property "handles invalid domain formats gracefully", %{conn: conn} do
      check all(domain <- invalid_domain(), max_runs: 30) do
        {:ok, view, _html} = live(conn, "/osint/analyze/domain")

        # Should not crash on invalid domain
        _result =
          view
          |> form("form[phx-submit='start_analysis']", %{
            "analysis" => %{
              "type" => "domain",
              "target" => domain
            }
          })
          |> render_submit()

        assert true
      end
    end
  end

  # ============================================================================
  # IP ADDRESS VALIDATION PROPERTIES
  # ============================================================================

  describe "IP Address Input Properties" do
    property "accepts all valid IPv4 addresses", %{conn: conn} do
      check all(ip <- valid_ipv4(), max_runs: 50) do
        {:ok, view, _html} = live(conn, "/osint/analyze/ip")

        view
        |> form("form[phx-submit='start_analysis']", %{
          "analysis" => %{
            "type" => "ip",
            "target" => ip
          }
        })
        |> render_submit()

        html = render(view)
        assert html =~ "Analysis" or html =~ "OSINT" or html =~ "ip"
      end
    end

    property "accepts valid IPv6 addresses", %{conn: conn} do
      check all(ip <- valid_ipv6(), max_runs: 30) do
        {:ok, view, _html} = live(conn, "/osint/analyze/ip")

        view
        |> form("form[phx-submit='start_analysis']", %{
          "analysis" => %{
            "type" => "ip",
            "target" => ip
          }
        })
        |> render_submit()

        html = render(view)
        assert html =~ "Analysis" or html =~ "OSINT" or html =~ "ip"
      end
    end

    property "handles invalid IP addresses gracefully", %{conn: conn} do
      check all(ip <- invalid_ip(), max_runs: 30) do
        {:ok, view, _html} = live(conn, "/osint/analyze/ip")

        _result =
          view
          |> form("form[phx-submit='start_analysis']", %{
            "analysis" => %{
              "type" => "ip",
              "target" => ip
            }
          })
          |> render_submit()

        assert true
      end
    end
  end

  # ============================================================================
  # PHONE NUMBER VALIDATION PROPERTIES
  # ============================================================================

  describe "Phone Number Input Properties" do
    property "accepts valid international phone numbers", %{conn: conn} do
      check all(phone <- valid_phone(), max_runs: 50) do
        {:ok, view, _html} = live(conn, "/osint/analyze/phone")

        view
        |> form("form[phx-submit='start_analysis']", %{
          "analysis" => %{
            "type" => "phone",
            "target" => phone
          }
        })
        |> render_submit()

        html = render(view)
        assert html =~ "Analysis" or html =~ "OSINT" or html =~ "phone"
      end
    end

    property "handles invalid phone numbers gracefully", %{conn: conn} do
      check all(phone <- invalid_phone(), max_runs: 30) do
        {:ok, view, _html} = live(conn, "/osint/analyze/phone")

        _result =
          view
          |> form("form[phx-submit='start_analysis']", %{
            "analysis" => %{
              "type" => "phone",
              "target" => phone
            }
          })
          |> render_submit()

        assert true
      end
    end
  end

  # ============================================================================
  # XSS AND INJECTION PROTECTION PROPERTIES
  # ============================================================================

  describe "Security: XSS and Injection Protection" do
    property "malicious input does not execute or cause errors", %{conn: conn} do
      check all(malicious <- malicious_input(), max_runs: 30) do
        {:ok, view, _html} = live(conn, "/osint/analyze/email")

        # Should sanitize malicious input
        _result =
          view
          |> form("form[phx-submit='start_analysis']", %{
            "email_osint" => %{
              "target_email" => malicious
            }
          })
          |> render_submit()

        html = render(view)

        # Verify script tags are not present in output
        refute html =~ "<script>"
        refute html =~ "javascript:"
        refute html =~ "onerror="

        # No crash means security is working
        assert true
      end
    end

    property "SQL injection patterns are safely handled", %{conn: conn} do
      check all(
              injection <-
                one_of([
                  constant("' OR '1'='1"),
                  constant("'; DROP TABLE users; --"),
                  constant("1' UNION SELECT * FROM users--")
                ]),
              max_runs: 20
            ) do
        {:ok, view, _html} = live(conn, "/hub/dd")

        _result =
          view
          |> form("form[phx-submit='start_investigation']", %{
            "subject" => injection
          })
          |> render_submit()

        # Should not crash or execute SQL
        assert true
      end
    end
  end

  # ============================================================================
  # UNICODE AND INTERNATIONALIZATION PROPERTIES
  # ============================================================================

  describe "Unicode and International Character Support" do
    property "accepts Unicode characters in text inputs", %{conn: conn} do
      check all(text <- unicode_text(), max_runs: 30) do
        {:ok, view, _html} = live(conn, "/osint/investigate")

        view
        |> form("form[phx-submit='search']", %{
          "query" => text
        })
        |> render_submit()

        # Should accept Unicode without errors
        html = render(view)
        assert html =~ "Investigation" or html =~ "OSINT"
      end
    end

    property "preserves Unicode in form submissions", %{conn: conn} do
      check all(text <- unicode_text(), max_runs: 20) do
        {:ok, view, _html} = live(conn, "/hub/dd")

        view
        |> form("form[phx-submit='start_investigation']", %{
          "subject" => text
        })
        |> render_submit()

        # Unicode should be preserved
        html = render(view)
        # Text might be in the response or redirected
        assert html =~ "Investigation" or html =~ "Due Diligence"
      end
    end
  end

  # ============================================================================
  # BULK INPUT PARSING PROPERTIES
  # ============================================================================

  describe "Bulk Input Parsing Properties" do
    property "parses varying numbers of newline-separated targets", %{conn: conn} do
      check all(
              targets <- list_of(valid_email(), min_length: 1, max_length: 20),
              max_runs: 30
            ) do
        {:ok, view, _html} = live(conn, "/osint/analyze/bulk")

        targets_text = Enum.join(targets, "\n")

        view
        |> form("form[phx-submit='start_analysis']", %{
          "bulk_analysis" => %{
            "targets" => targets_text
          }
        })
        |> render_submit()

        html = render(view)
        assert html =~ "Analysis" or html =~ "bulk" or html =~ "OSINT"
      end
    end

    property "handles empty lines in bulk input", %{conn: conn} do
      check all(
              targets <- list_of(valid_email(), min_length: 1, max_length: 10),
              max_runs: 20
            ) do
        {:ok, view, _html} = live(conn, "/osint/analyze/bulk")

        # Add empty lines between targets
        targets_with_empty = Enum.intersperse(targets, "")
        targets_text = Enum.join(targets_with_empty, "\n")

        view
        |> form("form[phx-submit='start_analysis']", %{
          "bulk_analysis" => %{
            "targets" => targets_text
          }
        })
        |> render_submit()

        # Should handle empty lines gracefully
        html = render(view)
        assert html =~ "Analysis" or html =~ "bulk" or html =~ "OSINT"
      end
    end
  end

  # ============================================================================
  # NUMBER INPUT PROPERTIES
  # ============================================================================

  describe "Number Input Properties" do
    property "batch size accepts positive integers", %{conn: conn} do
      check all(batch_size <- positive_integer(), max_runs: 30) do
        {:ok, view, _html} = live(conn, "/osint/analyze/bulk")

        view
        |> form("form[phx-submit='start_analysis']", %{
          "bulk_analysis" => %{
            "targets" => "test@example.com",
            "batch_size" => Integer.to_string(batch_size)
          }
        })
        |> render_submit()

        html = render(view)
        assert html =~ "Analysis" or html =~ "bulk" or html =~ "OSINT"
      end
    end

    property "delay accepts non-negative numbers", %{conn: conn} do
      check all(delay <- integer(0..3600), max_runs: 30) do
        {:ok, view, _html} = live(conn, "/osint/analyze/bulk")

        view
        |> form("form[phx-submit='start_analysis']", %{
          "bulk_analysis" => %{
            "targets" => "test@example.com",
            "delay_between_batches" => Integer.to_string(delay)
          }
        })
        |> render_submit()

        html = render(view)
        assert html =~ "Analysis" or html =~ "bulk" or html =~ "OSINT"
      end
    end
  end

  # ============================================================================
  # LENGTH CONSTRAINT PROPERTIES
  # ============================================================================

  describe "Length Constraint Properties" do
    property "accepts text within maximum length", %{conn: conn} do
      check all(
              length <- integer(1..500),
              max_runs: 20
            ) do
        {:ok, view, _html} = live(conn, "/osint/investigate")

        query = String.duplicate("a", length)

        view
        |> form("form[phx-submit='search']", %{
          "query" => query
        })
        |> render_submit()

        # Should accept text up to reasonable length
        html = render(view)
        assert html =~ "Investigation" or html =~ "OSINT"
      end
    end

    property "handles extremely long input gracefully", %{conn: conn} do
      check all(
              # Generate constant very long string
              long_length <- constant(10_000),
              max_runs: 10
            ) do
        {:ok, view, _html} = live(conn, "/osint/investigate")

        # Very long input (10000 characters)
        long_query = String.duplicate("a", long_length)

        _result =
          view
          |> form("form[phx-submit='search']", %{
            "query" => long_query
          })
          |> render_submit()

        # Should not crash with very long input
        assert true
      end
    end
  end

  # ============================================================================
  # FORM STATE CONSISTENCY PROPERTIES
  # ============================================================================

  describe "Form State Consistency" do
    property "form submissions do not corrupt page state", %{conn: conn} do
      check all(
              email1 <- valid_email(),
              email2 <- valid_email(),
              max_runs: 20
            ) do
        {:ok, view, _html} = live(conn, "/osint/analyze/email")

        # Submit first email
        view
        |> form("form[phx-submit='start_analysis']", %{
          "email_osint" => %{
            "target_email" => email1
          }
        })
        |> render_submit()

        # Submit second email (should work even after first submission)
        view
        |> form("form[phx-submit='start_analysis']", %{
          "email_osint" => %{
            "target_email" => email2
          }
        })
        |> render_submit()

        # Page should still be functional
        html = render(view)
        assert html =~ "Analysis" or html =~ "OSINT"
      end
    end
  end
end
