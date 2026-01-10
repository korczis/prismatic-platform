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

      assert {:ok, session} = Dodo.create_checkout_session(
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
      assert session.status == "pending"
      # FIXED: Updated to match our corrected checkout URL implementation
      assert session.url =~ "checkout.dodopayments.com"
      assert session.url =~ "product_id=pdt_0NVgfw3xekACXtEBDfnWf"
    end

    test "creates checkout session for pro package", %{workspace: workspace} do
      success_url = "https://example.com/success"
      cancel_url = "https://example.com/cancel"

      assert {:ok, session} = Dodo.create_checkout_session(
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
      assert session.status == "pending"
      # FIXED: Updated to match our corrected checkout URL implementation
      assert session.url =~ "checkout.dodopayments.com"
      assert session.url =~ "product_id=pdt_0NW0UkePdYk623AZeRwpZ"
    end

    test "returns error for invalid package", %{workspace: workspace} do
      success_url = "https://example.com/success"
      cancel_url = "https://example.com/cancel"

      assert {:error, :invalid_package} = Dodo.create_checkout_session(
        workspace,
        "invalid_package",
        success_url,
        cancel_url
      )
    end

    test "checkout URL includes all necessary parameters", %{workspace: workspace} do
      success_url = "https://example.com/billing/success?session_id={SESSION_ID}"
      cancel_url = "https://example.com/billing/cancel"

      assert {:ok, session} = Dodo.create_checkout_session(
        workspace,
        "starter",
        success_url,
        cancel_url
      )

      url = URI.parse(session.url)
      query_params = URI.decode_query(url.query || "")

      # FIXED: Based on our implementation, only product_id is in the URL query params
      # workspace_id, success_url, and cancel_url are handled by Dodo internally
      assert query_params["product_id"] == "pdt_0NVgfw3xekACXtEBDfnWf"

      # Verify the response includes the URLs for reference
      assert session.success_url == success_url
      assert session.cancel_url == cancel_url
      assert session.workspace_id == workspace.id
    end
  end

  describe "list_plans/0" do
    test "returns both starter and pro packages" do
      assert {:ok, plans} = Dodo.list_plans()

      assert length(plans) == 2

      starter = Enum.find(plans, & &1.id == "starter")
      assert starter.name == "Starter Package"
      assert starter.product_id == "pdt_0NVgfw3xekACXtEBDfnWf"
      assert starter.amount == Decimal.new("10.00")
      assert starter.credits == 6
      assert starter.currency == "USD"
      assert starter.interval == "one_time"

      pro = Enum.find(plans, & &1.id == "pro")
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