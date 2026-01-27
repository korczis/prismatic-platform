defmodule Sparkline.Billing.Providers.DodoTest do
  use Sparkline.DataCase, async: false

  alias Sparkline.Billing.Providers.Dodo
  alias Sparkline.{WorkspaceFixtures, AuthFixtures}

  describe "create_checkout_session/4" do
    setup do
      user = AuthFixtures.user_fixture()
      workspace = WorkspaceFixtures.workspace_fixture(user)
      {:ok, workspace: workspace}
    end

    test "creates checkout session for starter package", %{workspace: workspace} do
      success_url = "https://example.com/success"
      cancel_url = "https://example.com/cancel"

      assert {:ok, session} =
               Dodo.create_checkout_session(
                 workspace,
                 "starter",
                 success_url,
                 cancel_url
               )

      assert session.workspace_id == workspace.id
      assert session.package_id == "starter"
      assert session.product_id == "pdt_0NVgfw3xekACXtEBDfnWf"
      assert session.credits == 6
      assert session.price == Decimal.new("10.00")
      assert session.currency == "USD"
      assert session.success_url == success_url
      assert session.cancel_url == cancel_url
      # Both are valid initial states
      assert session.status in ["pending", "open"]
      # Verify correct test environment subdomain and URL format
      assert session.url =~ "checkout.dodopayments.com"
      assert session.url =~ "/buy/pdt_0NVgfw3xekACXtEBDfnWf"
      assert session.url =~ "session=sess_"
      # Verify checkout_url field is present and matches url
      assert session.checkout_url == session.url
    end

    test "creates checkout session for pro package", %{workspace: workspace} do
      success_url = "https://example.com/success"
      cancel_url = "https://example.com/cancel"

      assert {:ok, session} =
               Dodo.create_checkout_session(
                 workspace,
                 "pro",
                 success_url,
                 cancel_url
               )

      assert session.workspace_id == workspace.id
      assert session.package_id == "pro"
      assert session.product_id == "pdt_0NW0UkePdYk623AZeRwpZ"
      assert session.credits == 25
      assert session.price == Decimal.new("30.00")
      assert session.currency == "USD"
      assert session.success_url == success_url
      assert session.cancel_url == cancel_url
      # Both are valid initial states
      assert session.status in ["pending", "open"]
      # Verify correct test environment subdomain and URL format
      assert session.url =~ "checkout.dodopayments.com"
      assert session.url =~ "/buy/pdt_0NW0UkePdYk623AZeRwpZ"
      assert session.url =~ "session=sess_"
      # Verify checkout_url field is present and matches url
      assert session.checkout_url == session.url
    end

    test "returns error for invalid package", %{workspace: workspace} do
      success_url = "https://example.com/success"
      cancel_url = "https://example.com/cancel"

      assert {:error, :invalid_package} =
               Dodo.create_checkout_session(
                 workspace,
                 "invalid_package",
                 success_url,
                 cancel_url
               )
    end

    test "checkout URL includes all necessary parameters", %{workspace: workspace} do
      success_url = "https://example.com/billing/success?session_id={SESSION_ID}"
      cancel_url = "https://example.com/billing/cancel"

      assert {:ok, session} =
               Dodo.create_checkout_session(
                 workspace,
                 "starter",
                 success_url,
                 cancel_url
               )

      url = URI.parse(session.url)
      query_params = URI.decode_query(url.query || "")

      # Based on new URL format /buy/{product_id}?session={session_id}
      # The product_id is in the path, session is in query params
      assert query_params["session"] =~ "sess_"
      assert url.path =~ "/buy/pdt_0NVgfw3xekACXtEBDfnWf"

      # Verify the response includes the URLs for reference
      assert session.success_url == success_url
      assert session.cancel_url == cancel_url
      assert session.workspace_id == workspace.id
    end

    test "checkout_url field must be returned from Dodo API response", %{workspace: workspace} do
      # REGRESSION TEST: Ensure we always return the checkout_url from Dodo's response
      # This test prevents manual URL construction
      success_url = "https://example.com/success"
      cancel_url = "https://example.com/cancel"

      assert {:ok, session} =
               Dodo.create_checkout_session(
                 workspace,
                 "starter",
                 success_url,
                 cancel_url
               )

      # Critical assertions to prevent manual URL building
      assert Map.has_key?(session, :checkout_url), "checkout_url field must be present"
      assert session.checkout_url == session.url, "checkout_url must match url field"
      assert is_binary(session.checkout_url), "checkout_url must be a string"
      assert session.checkout_url =~ ~r/^https:\/\//, "checkout_url must be a valid URL"

      # Verify the URL comes from simulated Dodo response (will be real API in production)
      assert session.checkout_url =~ "checkout.dodopayments.com"
      assert session.checkout_url =~ "/buy/"
      assert session.checkout_url =~ "session="
    end

    test "package mapping uses product_id field not id field - REGRESSION TEST", %{
      workspace: workspace
    } do
      # REGRESSION TEST for KeyError bug fix
      # This test ensures DodoClient correctly uses package.product_id instead of package.id
      # The bug was: DodoClient was trying to access package.id which doesn't exist
      # ProductMapping returns a map with :product_id, not :id

      success_url = "https://example.com/success"
      cancel_url = "https://example.com/cancel"

      # This should NOT raise a KeyError
      # If someone accidentally changes package.product_id to package.id in DodoClient,
      # this test will fail because ProductMapping doesn't have an :id field
      assert {:ok, session} =
               Dodo.create_checkout_session(
                 workspace,
                 "starter",
                 success_url,
                 cancel_url
               )

      # Verify the correct product_id was used (from ProductMapping)
      assert session.product_id == "pdt_0NVgfw3xekACXtEBDfnWf"

      # Also test with pro package to ensure it works for all packages
      assert {:ok, pro_session} =
               Dodo.create_checkout_session(
                 workspace,
                 "pro",
                 success_url,
                 cancel_url
               )

      assert pro_session.product_id == "pdt_0NW0UkePdYk623AZeRwpZ"
    end
  end

  describe "list_plans/0" do
    test "returns both starter and pro packages" do
      assert {:ok, plans} = Dodo.list_plans()

      assert length(plans) == 2

      starter = Enum.find(plans, &(&1.id == "starter"))
      assert starter.name == "Starter Package"
      assert starter.product_id == "pdt_0NVgfw3xekACXtEBDfnWf"
      assert starter.amount == Decimal.new("10.00")
      assert starter.credits == 6
      assert starter.currency == "USD"
      assert starter.interval == "one_time"

      pro = Enum.find(plans, &(&1.id == "pro"))
      assert pro.name == "Pro Package"
      assert pro.product_id == "pdt_0NW0UkePdYk623AZeRwpZ"
      assert pro.amount == Decimal.new("30.00")
      assert pro.credits == 25
      assert pro.currency == "USD"
      assert pro.interval == "one_time"
    end
  end

  describe "get_plan/1" do
    test "returns starter package details" do
      assert {:ok, plan} = Dodo.get_plan("starter")

      assert plan.id == "starter"
      assert plan.name == "Starter Package"
      assert plan.product_id == "pdt_0NVgfw3xekACXtEBDfnWf"
      assert plan.amount == Decimal.new("10.00")
      assert plan.credits == 6
      assert plan.currency == "USD"
      assert plan.interval == "one_time"
    end

    test "returns pro package details" do
      assert {:ok, plan} = Dodo.get_plan("pro")

      assert plan.id == "pro"
      assert plan.name == "Pro Package"
      assert plan.product_id == "pdt_0NW0UkePdYk623AZeRwpZ"
      assert plan.amount == Decimal.new("30.00")
      assert plan.credits == 25
      assert plan.currency == "USD"
      assert plan.interval == "one_time"
    end

    test "returns error for invalid package" do
      assert {:error, :not_found} = Dodo.get_plan("invalid")
    end
  end
end
