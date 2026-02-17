defmodule PrismaticWeb.DD.CapitalIntakeLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.DD.Capital.CapitalIntake

  describe "Capital DD Intake Wizard" do
    test "mounts with scope gate step", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/dd/capital/intake")

      assert html =~ "Scope Gate - Initial Qualification"
      assert html =~ "Transaction Type"
      assert html =~ "Authority Confirmation"
      assert html =~ "Scope Acceptance"
      assert html =~ "Specific Risk Concerns"
      assert html =~ "Proceed to Intake"
    end

    test "scope gate qualification with valid data proceeds to intake", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dd/capital/intake")

      # Submit valid qualification
      view
      |> form("#qualification",
        qualification: %{
          transaction_type: "acquisition",
          authority: "confirmed",
          scope_acceptance: "accepted",
          concerns: "Need to assess governance and stakeholder risks"
        }
      )
      |> render_submit()

      html = render(view)
      assert html =~ "Structured Transaction Intake"
      assert html =~ "Deal Type"
      assert html =~ "Deal Size Range"
    end

    test "scope gate qualification with invalid data shows error", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dd/capital/intake")

      # Submit with "other" type (not in accepted list) and missing authority/scope
      view
      |> form("#qualification",
        qualification: %{
          transaction_type: "other"
        }
      )
      |> render_submit()

      html = render(view)
      assert html =~ "This transaction may not be suitable"
      assert html =~ "Scope Gate - Initial Qualification"
    end

    test "structured intake form validates required fields", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dd/capital/intake")

      # Qualify first
      qualify_scope(view)

      # Try to submit empty intake form
      view
      |> form("#intake", intake: %{})
      |> render_submit()

      html = render(view)
      assert html =~ "Please correct the errors below"
      assert html =~ "Structured Transaction Intake"
    end

    test "structured intake form validates email format", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dd/capital/intake")

      qualify_scope(view)

      # Submit with invalid email
      intake_params = valid_intake_params()
      intake_params = Map.put(intake_params, :contact_email, "invalid-email")

      view
      |> form("#intake", intake: intake_params)
      |> render_submit()

      html = render(view)
      assert html =~ "Invalid email format"
    end

    test "structured intake form validates risk hypothesis length", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dd/capital/intake")

      qualify_scope(view)

      # Submit with short risk hypothesis
      intake_params = valid_intake_params()
      intake_params = Map.put(intake_params, :risk_hypothesis, "Too short")

      view
      |> form("#intake", intake: intake_params)
      |> render_submit()

      html = render(view)
      assert html =~ "Risk hypothesis must be at least 80 characters"
    end

    test "structured intake form validates consent checkbox", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dd/capital/intake")

      qualify_scope(view)

      # Submit without consent
      intake_params = valid_intake_params()
      intake_params = Map.put(intake_params, :consent_checkbox, false)

      view
      |> form("#intake", intake: intake_params)
      |> render_submit()

      html = render(view)
      assert html =~ "Consent is required"
    end

    test "valid intake proceeds to confirmation step", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dd/capital/intake")

      qualify_scope(view)

      # Submit valid intake
      view
      |> form("#intake", intake: valid_intake_params())
      |> render_submit()

      html = render(view)
      # HEEx HTML-encodes & to &amp; in rendered output
      assert html =~ "Confirm &amp; Create Case"
      assert html =~ "Transaction Summary"
      assert html =~ "Test Company s.r.o."
      # Form values are lowercase strings; CSS capitalize handles visual display
      assert html =~ "acquisition"
      assert html =~ "Czech Republic"
    end

    test "confirmation step shows intake summary correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dd/capital/intake")

      qualify_scope(view)

      # Submit intake
      intake_params = valid_intake_params()

      view
      |> form("#intake", intake: intake_params)
      |> render_submit()

      html = render(view)

      # Check all important fields are displayed
      assert html =~ intake_params.target_entity
      # deal_size_range display
      assert html =~ "€10M - €50M"
      assert html =~ intake_params.jurisdiction
      # urgency_level display
      assert html =~ "Medium - Within 4-8 weeks"
      assert html =~ intake_params.contact_email
      assert html =~ intake_params.risk_hypothesis

      # Check key people are shown as list
      assert html =~ "Jan Novák"
      assert html =~ "Marie Svobodová"
    end

    test "confirmation step allows going back to edit", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dd/capital/intake")

      qualify_scope(view)

      view
      |> form("#intake", intake: valid_intake_params())
      |> render_submit()

      # Go back to intake
      view
      |> element("button", "Back to Edit")
      |> render_click()

      html = render(view)
      assert html =~ "Structured Transaction Intake"
      assert html =~ "Deal Type"
    end

    test "wizard step navigation shows correct progress", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dd/capital/intake")

      # Step 1 initially
      html = render(view)
      assert html =~ "Step 1 of 3"

      qualify_scope(view)

      # Step 2 after qualification
      html = render(view)
      assert html =~ "Step 2 of 3"

      view
      |> form("#intake", intake: valid_intake_params())
      |> render_submit()

      # Step 3 after intake
      html = render(view)
      assert html =~ "Step 3 of 3"
    end

    test "restart wizard button resets to step 1", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dd/capital/intake")

      qualify_scope(view)

      # Restart from step 2
      view
      |> element("button", "Back to Qualification")
      |> render_click()

      html = render(view)
      assert html =~ "Scope Gate - Initial Qualification"
      assert html =~ "Step 1 of 3"
    end

    test "form change events trigger validation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dd/capital/intake")

      qualify_scope(view)

      # Change form to trigger validation
      view
      |> form("#intake", intake: %{contact_email: "invalid"})
      |> render_change()

      html = render(view)
      # Should show validation error
      assert html =~ "Invalid email format"
    end

    test "key people field validation handles empty input", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dd/capital/intake")

      qualify_scope(view)

      intake_params = valid_intake_params()
      intake_params = Map.put(intake_params, :key_people, "")

      view
      |> form("#intake", intake: intake_params)
      |> render_submit()

      html = render(view)
      assert html =~ "At least one key person is required"
    end

    test "deal type enum validation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dd/capital/intake")

      qualify_scope(view)

      # Test that form accepts valid deal types
      valid_deal_types = [:acquisition, :investment, :partnership, :other]

      for deal_type <- valid_deal_types do
        intake_params = valid_intake_params()
        intake_params = Map.put(intake_params, :deal_type, deal_type)

        changeset = CapitalIntake.changeset(intake_params)
        assert changeset.valid?, "Deal type #{deal_type} should be valid"
      end
    end
  end

  # Helper functions

  defp qualify_scope(view) do
    view
    |> form("#qualification",
      qualification: %{
        transaction_type: "acquisition",
        authority: "confirmed",
        scope_acceptance: "accepted",
        concerns: "Need to assess governance and stakeholder risks"
      }
    )
    |> render_submit()
  end

  defp valid_intake_params do
    %{
      deal_type: :acquisition,
      deal_size_range: :range_10_50m,
      jurisdiction: "Czech Republic",
      target_entity: "Test Company s.r.o.",
      key_people: "Jan Novák\nMarie Svobodová",
      risk_hypothesis:
        "This acquisition poses potential integration risks due to different corporate cultures and overlapping product lines. Key concerns include customer retention post-acquisition and potential conflicts between management teams.",
      urgency_level: :medium,
      contact_email: "test@example.com",
      consent_checkbox: true
    }
  end
end
