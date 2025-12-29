defmodule Sparkline.Factory do
  @moduledoc """
  Test factory for creating test data with ExMachina.
  Provides realistic test data for all contexts.
  """

  use ExMachina.Ecto, repo: Sparkline.Repo

  alias Sparkline.Auth.{User, UserToken, ApiKey}
  alias Sparkline.Workspace.{Workspace, Membership}
  alias Sparkline.Analysis.Analysis
  alias Sparkline.Billing.{Subscription, UsageEvent, PaymentMethod, Invoice}

  # Auth Factories
  def user_factory do
    %User{
      email: sequence(:email, &"user#{&1}@example.com"),
      hashed_password: Argon2.hash_pwd_salt("password123"),
      confirmed_at: DateTime.utc_now()
    }
  end

  def admin_user_factory do
    struct!(
      user_factory(),
      %{
        email: sequence(:admin_email, &"admin#{&1}@example.com"),
        metadata: %{"role" => "admin"}
      }
    )
  end

  def unconfirmed_user_factory do
    struct!(
      user_factory(),
      %{
        confirmed_at: nil
      }
    )
  end

  def user_token_factory do
    %UserToken{
      user: build(:user),
      token: :crypto.strong_rand_bytes(32),
      context: "session",
      sent_to: nil
    }
  end

  def api_key_factory do
    %ApiKey{
      workspace_id: Ecto.UUID.generate(),
      user_id: Ecto.UUID.generate(),
      created_by_id: Ecto.UUID.generate(),
      name: sequence(:api_key_name, &"API Key #{&1}"),
      key_hash: Argon2.hash_pwd_salt(generate_api_key()),
      key_prefix: sequence(:key_prefix, &"sk_test_#{&1}"),
      permissions: ["read", "write"],
      rate_limit_per_minute: 60,
      rate_limit_per_hour: 1000,
      expires_at: DateTime.add(DateTime.utc_now(), 30, :day)
    }
  end

  # Workspace Factories
  def workspace_factory do
    %Workspace{
      name: Faker.Company.name(),
      slug: sequence(:slug, &"workspace-#{&1}"),
      settings: %{},
      subscription_plan: "free",
      is_active: true,
      metadata: %{}
    }
  end

  def membership_factory do
    %Membership{
      workspace_id: Ecto.UUID.generate(),
      user_id: Ecto.UUID.generate(),
      role: "member"
    }
  end

  # Analysis Factories
  def analysis_factory do
    %Analysis{
      workspace_id: Ecto.UUID.generate(),
      api_key_id: Ecto.UUID.generate(),
      external_id: sequence(:external_id, &"ext_#{&1}"),
      title: Faker.Lorem.sentence(),
      input_content: Faker.Lorem.paragraphs(3..10) |> Enum.join("\n\n"),
      input_type: "text",
      analysis_type: "auto",
      status: "pending"
    }
  end

  # Billing Factories
  def subscription_factory do
    %Subscription{
      workspace_id: Ecto.UUID.generate(),
      external_id: "sub_test_#{:rand.uniform(10000)}",
      plan_id: "starter",
      status: "active",
      trial_ends_at: DateTime.add(DateTime.utc_now(), 14, :day),
      current_period_start: DateTime.utc_now(),
      current_period_end: DateTime.add(DateTime.utc_now(), 30, :day),
      amount: 2900,
      currency: "usd",
      interval: "month",
      interval_count: 1
    }
  end

  def payment_method_factory do
    %PaymentMethod{
      workspace_id: Ecto.UUID.generate(),
      external_id: "pm_test_#{:rand.uniform(10000)}",
      type: "card",
      is_default: false,
      status: "active",
      card_brand: "visa",
      card_last4: "4242",
      card_exp_month: 12,
      card_exp_year: 2025
    }
  end

  def invoice_factory do
    %Invoice{
      workspace_id: Ecto.UUID.generate(),
      subscription_id: Ecto.UUID.generate(),
      external_id: "inv_test_#{:rand.uniform(10000)}",
      invoice_number: sequence(:invoice_number, &"INV-#{&1}"),
      status: "paid",
      amount_due: 2900,
      amount_paid: 2900,
      amount_remaining: 0,
      currency: "usd"
    }
  end

  def usage_event_factory do
    %UsageEvent{
      workspace_id: Ecto.UUID.generate(),
      event_type: "analysis",
      quantity: 1,
      timestamp: DateTime.utc_now(),
      metadata: %{}
    }
  end

  # Helper functions
  defp generate_api_key do
    :crypto.strong_rand_bytes(32) |> Base.encode64()
  end
end