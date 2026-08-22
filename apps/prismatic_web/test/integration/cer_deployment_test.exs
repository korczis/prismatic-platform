defmodule Integration.CerDeploymentTest do
  @moduledoc """
  Integration tests for CER module deployment verification.

  These tests ensure that:
  1. CER vetting functionality works end-to-end
  2. Database persistence works correctly
  3. LiveView modal display functionality works
  4. Error handling is robust
  5. Performance meets requirements

  These tests are designed to be run after deployment to verify
  that the system is working correctly in the production environment.
  """

  use ExUnit.Case, async: false
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticCer.Schema.VettingResult

  # Valid Czech ICO for testing
  @test_ico "28536495"
  # 30 seconds for network operations
  @test_timeout 30_000

  describe "CER Database Integration" do
    test "database tables exist and are accessible" do
      # Check that CER tables exist
      {:ok, result} =
        Prismatic.Repo.query("""
          SELECT table_name
          FROM information_schema.tables
          WHERE table_schema = 'public'
          AND table_name LIKE 'cer_%'
          ORDER BY table_name
        """)

      table_names = Enum.map(result.rows, fn [name] -> name end)

      assert "cer_vetting_results" in table_names, "cer_vetting_results table not found"
      assert "cer_screening_results" in table_names, "cer_screening_results table not found"
    end

    test "vetting result schema can save and retrieve data" do
      attrs = %{
        id: "VET-TEST-#{System.unique_integer([:positive])}",
        ico: @test_ico,
        company_name: "Test Company s.r.o.",
        risk_score: 0.25,
        risk_level: :low,
        compliant: true,
        vetted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # Test saving
      assert {:ok, saved_result} = VettingResult.save(attrs)
      assert saved_result.id == attrs.id
      assert saved_result.ico == attrs.ico

      # Test retrieval
      retrieved = VettingResult.get(attrs.id)
      assert retrieved != nil
      assert retrieved.ico == @test_ico
      assert retrieved.risk_level == :low

      # Clean up
      Prismatic.Repo.delete(retrieved)
    end
  end

  describe "CER Vetting Functionality" do
    @tag timeout: @test_timeout
    test "supplier vetting works end-to-end" do
      # Test basic vetting
      assert {:ok, result} = PrismaticCer.vet_supplier(@test_ico, depth: :basic)

      # Verify result structure
      assert is_binary(result.id)
      assert result.ico == @test_ico
      assert result.risk_level in [:minimal, :low, :medium, :high, :critical]
      assert is_boolean(result.compliant)
      assert is_list(result.sources_checked)
      refute Enum.empty?(result.sources_checked)

      # Verify timestamp
      assert %DateTime{} = result.vetted_at
      assert DateTime.diff(DateTime.utc_now(), result.vetted_at, :second) < 60
    end

    @tag timeout: @test_timeout
    test "vetting result can be retrieved by ID" do
      # First create a vetting
      {:ok, result} = PrismaticCer.vet_supplier(@test_ico, depth: :basic)

      # Test retrieval by ID
      case PrismaticCer.Vetting.get_vetting_by_id(result.id) do
        {:ok, retrieved} ->
          assert retrieved.id == result.id
          assert retrieved.ico == @test_ico

        {:error, :not_found} ->
          # This might happen if caching is not working, which is the issue we're testing for
          flunk("Vetting result not found by ID - this indicates the database persistence issue")
      end
    end

    test "vetting with invalid ICO returns error" do
      # "00000000" is eight digits, so validate_ico/1 ACCEPTS it
      # (vetting.ex:319 only checks the digit count) and the call proceeds to
      # a live ARES lookup — making the old assertion depend on the network
      # rather than on validation. Use input that genuinely fails the format
      # check, which is what this test claims to cover.
      assert {:error, :invalid_ico} = PrismaticCer.vet_supplier("123")
      assert {:error, :invalid_ico} = PrismaticCer.vet_supplier("not-an-ico")
    end
  end

  describe "LiveView Integration" do
    test "CER dashboard loads correctly" do
      {:ok, view, html} = live(build_conn(), "/cer")

      # Check basic page structure.
      #
      # The heading is localized and the dashboard mounts with locale "cs"
      # (cer_dashboard_live.ex:52), so it renders the Czech
      # dashboard_title "CER Panel" — not the English "CER Compliance
      # Dashboard" this test used to assert. Assert on the locale-independent
      # marker instead, so the test does not break on a locale default change.
      assert html =~ "CER"
      assert html =~ "vetting"

      # Check navigation tabs.
      #
      # Two elements legitimately switch to the vetting tab: the nav tab
      # (tab_button/1, class "border-b-2") and a quick-action card
      # (class "rounded-lg"). has_element?/2 tolerates both, but element/2
      # below requires exactly one — so that call must scope to the nav tab.
      assert has_element?(view, "button[phx-click='switch_tab'][phx-value-tab='vetting']")
    end

    test "vetting modal functionality" do
      # First create a test vetting result
      attrs = %{
        id: "VET-MODAL-TEST-#{System.unique_integer([:positive])}",
        ico: @test_ico,
        company_name: "Modal Test Company",
        risk_score: 0.30,
        risk_level: :medium,
        compliant: true,
        vetted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, _saved} = VettingResult.save(attrs)

      # Test the LiveView modal
      {:ok, view, _html} = live(build_conn(), "/cer")

      # Switch to vetting tab
      view
      |> element("button.border-b-2[phx-click='switch_tab'][phx-value-tab='vetting']")
      |> render_click()

      # Trigger the modal show event
      result = view |> render_click("show_vetting_detail", %{"vetting_id" => attrs.id})

      # Check that modal is shown (this is what was failing before the fix)
      assert result =~ "Modal" || has_element?(view, "[data-test='vetting-modal']")

      # Clean up
      case VettingResult.get(attrs.id) do
        nil -> :ok
        record -> Prismatic.Repo.delete(record)
      end
    end
  end

  describe "Performance Requirements" do
    test "vetting completes within acceptable time" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _result} = PrismaticCer.vet_supplier(@test_ico, depth: :basic)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete within 30 seconds for basic vetting
      assert duration < 30_000, "Vetting took #{duration}ms, expected <30s"
    end

    test "database operations are performant" do
      # Test multiple rapid database operations
      test_data =
        for i <- 1..10 do
          %{
            id: "VET-PERF-#{i}-#{System.unique_integer([:positive])}",
            # Must be exactly 8 digits: vetting_result.ex validates
            # ~r/^\d{8}$/ ("must be 8 digits"). The previous
            # `pad_leading(_, 8) <> "00"` produced 10 characters, so every
            # save/1 returned an invalid changeset and the `{:ok, _} =` match
            # below raised MatchError.
            ico: String.pad_leading("#{i}", 8, "0"),
            risk_score: i * 0.1,
            risk_level: :low,
            compliant: true,
            vetted_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        end

      start_time = System.monotonic_time(:millisecond)

      # Save all records
      saved_ids =
        Enum.map(test_data, fn attrs ->
          {:ok, result} = VettingResult.save(attrs)
          result.id
        end)

      # Retrieve all records
      retrieved =
        Enum.map(saved_ids, fn id ->
          VettingResult.get(id)
        end)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # 20 operations (10 saves + 10 retrievals) should complete quickly
      avg_op_time = duration / 20
      assert avg_op_time < 100, "Average DB operation took #{avg_op_time}ms, expected <100ms"

      # Clean up
      Enum.each(retrieved, fn record ->
        if record, do: Prismatic.Repo.delete(record)
      end)
    end
  end

  describe "Error Handling" do
    test "handles network errors gracefully" do
      # We can't easily simulate network errors in tests,
      # but we can test error handling with invalid data

      # This should handle the error gracefully and not crash
      # Invalid ICO
      result = PrismaticCer.vet_supplier("99999999")
      assert match?({:error, _}, result)
    end

    test "handles database connection issues" do
      # Test with malformed data that should trigger validation errors
      invalid_attrs = %{
        # Required field
        id: nil,
        # Should be 8 digits
        ico: "invalid",
        # Should be 0.0-1.0
        risk_score: 2.0,
        # Invalid enum value
        risk_level: :invalid,
        # Required field
        compliant: nil,
        # Required field
        vetted_at: nil
      }

      assert {:error, changeset} = VettingResult.save(invalid_attrs)
      assert changeset.valid? == false
    end
  end

  describe "Cache Functionality" do
    test "ETS cache is working" do
      # Test cache put/get operations
      test_key = "test_cache_#{System.unique_integer()}"
      test_value = %{test: "data", timestamp: DateTime.utc_now()}

      # Put data in cache
      :ok = PrismaticCer.Cache.put(:cer_cache, test_key, test_value)

      # Retrieve from cache
      assert {:ok, cached_value} = PrismaticCer.Cache.get(:cer_cache, test_key)
      assert cached_value.test == test_value.test
    end

    test "cache miss returns proper error" do
      non_existent_key = "non_existent_#{System.unique_integer()}"
      assert :miss = PrismaticCer.Cache.get(:cer_cache, non_existent_key)
    end
  end
end
