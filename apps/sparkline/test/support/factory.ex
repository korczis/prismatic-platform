# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Sparkline test factory — synthetic test data.
defmodule Sparkline.Factory do
  @moduledoc """
  Test factory for creating test data.
  Simplified version that doesn't require database access.
  """

  alias Sparkline.Repo

  # Helper function to hash passwords, checking if Bcrypt is available
  defp hash_password(password) do
    if Code.ensure_loaded?(Bcrypt) do
      apply(Bcrypt, :hash_pwd_salt, [password])
    else
      # Fallback for testing without Bcrypt - not secure, just for tests
      :crypto.hash(:sha256, password) |> Base.encode64()
    end
  end

  # ExMachina-like insert function
  def insert(factory_name, attrs \\ %{}) do
    build(factory_name, attrs)
    |> Repo.insert!()
  end

  # ExMachina-like insert_list function
  def insert_list(count, factory_name, attrs \\ %{}) do
    Enum.map(1..count, fn _ ->
      insert(factory_name, attrs)
    end)
  end

  # Convenience wrapper for build/2 with empty attrs
  def build(factory_name) do
    build(factory_name, %{})
  end

  def build(:user, attrs) do
    # Convert to map if it's a keyword list
    attrs = Enum.into(attrs, %{})

    default = %Sparkline.Auth.User{
      id: Ecto.UUID.generate(),
      email: "test-#{Ecto.UUID.generate()}@example.com",
      hashed_password: hash_password("password123"),
      confirmed_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
    }

    struct!(default, Enum.into(attrs, []))
  end

  def build(:workspace, attrs) do
    # Convert to map if it's a keyword list
    attrs = Enum.into(attrs, %{})

    # If no owner_id provided, create a user and use its ID
    owner_id =
      case attrs do
        %{owner_id: id} when not is_nil(id) ->
          id

        %{owner: %{id: id}} when not is_nil(id) ->
          id

        _ ->
          # Create and insert a user to get a valid owner_id
          user = insert(:user)
          user.id
      end

    # Remove owner from attrs if present, keep owner_id
    attrs_clean =
      attrs
      |> Map.delete(:owner)
      |> Map.put(:owner_id, owner_id)

    # Handle monthly_quota and usage_count as virtual fields or metadata
    monthly_quota = Map.get(attrs, :monthly_quota)
    usage_count = Map.get(attrs, :usage_count, 0)

    # Remove these from attrs_clean to avoid struct errors
    attrs_clean =
      attrs_clean
      |> Map.delete(:monthly_quota)
      |> Map.delete(:usage_count)

    default = %Sparkline.Workspace.Workspace{
      id: Ecto.UUID.generate(),
      name: "Test Workspace",
      slug: "test-workspace-#{:rand.uniform(999_999)}",
      owner_id: owner_id,
      max_api_calls_per_month: monthly_quota || 10_000,
      max_analyses_per_month: 1_000
    }

    workspace = struct!(default, Enum.into(attrs_clean, []))

    # Add virtual fields for tests
    workspace
    |> Map.put(:monthly_quota, monthly_quota || workspace.max_api_calls_per_month)
    |> Map.put(:usage_count, usage_count)
  end

  def build(:pro_workspace, attrs) do
    # Build a workspace with pro-level quotas
    build(
      :workspace,
      Map.merge(
        %{
          name: "Pro Workspace",
          max_api_calls_per_month: 100_000,
          max_analyses_per_month: 10_000,
          monthly_quota: Map.get(attrs, :monthly_quota, 100_000)
        },
        attrs
      )
    )
  end

  def build(:api_key, attrs) do
    # Convert to map if it's a keyword list
    attrs = Enum.into(attrs, %{})

    # Handle workspace association
    workspace_id =
      case attrs do
        %{workspace_id: id} when not is_nil(id) ->
          id

        %{workspace: %{id: id}} when not is_nil(id) ->
          id

        _ ->
          # Create and insert a workspace to get a valid workspace_id
          workspace = insert(:workspace)
          workspace.id
      end

    # Generate a unique key matching the pattern used in Auth module
    unique_suffix = :crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false)
    key = "sk_test_#{unique_suffix}"
    # Use same hashing as Auth.hash_api_key/1 - SHA256 with lowercase hex
    key_hash = :crypto.hash(:sha256, key) |> Base.encode16(case: :lower)

    # Handle rate_limit as a shorthand for rate_limit_per_minute
    rate_limit = Map.get(attrs, :rate_limit)
    rate_limit_per_minute = Map.get(attrs, :rate_limit_per_minute, rate_limit || 60)

    rate_limit_per_hour =
      Map.get(attrs, :rate_limit_per_hour, (rate_limit && rate_limit * 60) || 1000)

    # Build the struct with required fields
    api_key_struct = %Sparkline.Auth.ApiKey{
      id: Ecto.UUID.generate(),
      workspace_id: workspace_id,
      key_hash: key_hash,
      key_prefix: "sk_test_",
      name: "Test API Key",
      rate_limit_per_minute: rate_limit_per_minute,
      rate_limit_per_hour: rate_limit_per_hour
    }

    # Remove workspace and rate_limit from attrs if present, keep workspace_id
    attrs_clean =
      attrs
      |> Map.delete(:workspace)
      |> Map.delete(:rate_limit)
      |> Map.put(:workspace_id, workspace_id)

    # Merge attrs and add the raw key as a virtual field for testing
    api_key_struct
    |> struct!(Enum.into(attrs_clean, []))
    # Add key as virtual field for tests
    |> Map.put(:key, key)
  end

  def build(:analysis, attrs) do
    # Convert to map if it's a keyword list
    attrs = Enum.into(attrs, %{})

    # Handle workspace association
    workspace_id =
      case attrs do
        %{workspace_id: id} when not is_nil(id) ->
          id

        %{workspace: %{id: id}} when not is_nil(id) ->
          id

        _ ->
          # Create and insert a workspace to get a valid workspace_id
          workspace = insert(:workspace)
          workspace.id
      end

    # Remove workspace from attrs if present, keep workspace_id
    attrs_clean =
      attrs
      |> Map.delete(:workspace)
      |> Map.put(:workspace_id, workspace_id)

    default = %Sparkline.Analysis.Analysis{
      id: Ecto.UUID.generate(),
      workspace_id: workspace_id,
      status: "pending",
      input_type: "text",
      input_content: "Test content for analysis",
      analysis_type: "auto",
      confidence_score: 0.85
    }

    struct!(default, Enum.into(attrs_clean, []))
  end

  def build(:subscription, attrs) do
    attrs = Enum.into(attrs, %{})

    workspace_id =
      case attrs do
        %{workspace_id: id} when not is_nil(id) -> id
        %{workspace: %{id: id}} when not is_nil(id) -> id
        _ -> Ecto.UUID.generate()
      end

    attrs_clean =
      attrs
      |> Map.delete(:workspace)
      |> Map.put(:workspace_id, workspace_id)

    default = %Sparkline.Billing.Subscription{
      id: Ecto.UUID.generate(),
      workspace_id: workspace_id,
      external_id: "sub_" <> Base.encode64(:crypto.strong_rand_bytes(8)),
      status: "active",
      plan_id: "plan_basic",
      current_period_start: DateTime.utc_now() |> DateTime.add(-15, :day),
      current_period_end: DateTime.utc_now() |> DateTime.add(15, :day),
      cancel_at_period_end: false,
      metadata: %{}
    }

    struct!(default, Enum.into(attrs_clean, []))
  end

  def build(:invoice, attrs) do
    attrs = Enum.into(attrs, %{})

    workspace_id =
      case attrs do
        %{workspace_id: id} when not is_nil(id) -> id
        %{workspace: %{id: id}} when not is_nil(id) -> id
        _ -> Ecto.UUID.generate()
      end

    attrs_clean =
      attrs
      |> Map.delete(:workspace)
      |> Map.put(:workspace_id, workspace_id)

    default = %Sparkline.Billing.Invoice{
      id: Ecto.UUID.generate(),
      workspace_id: workspace_id,
      external_id: "inv_" <> Base.encode64(:crypto.strong_rand_bytes(8)),
      invoice_number: "INV-" <> Integer.to_string(:rand.uniform(999_999)),
      status: "paid",
      amount_due: Decimal.new("29.99"),
      amount_paid: Decimal.new("29.99"),
      amount_remaining: Decimal.new("0.00"),
      currency: "USD",
      period_start: DateTime.utc_now() |> DateTime.add(-30, :day),
      period_end: DateTime.utc_now(),
      line_items: [],
      tax_amounts: [],
      discounts: [],
      metadata: %{}
    }

    struct!(default, Enum.into(attrs_clean, []))
  end

  # Vision Test Factories
  def vision_analysis_result_factory(attrs \\ %{}) do
    Map.merge(
      %{
        perception: %{
          text: "Sample extracted text",
          ocr_confidence: 0.85,
          visual_elements: ["chart", "graph", "data table"],
          visual_authority: 0.75,
          visual_quality: 0.80,
          element_count: 3
        },
        confidence: %{
          base: 0.75,
          final: 0.65,
          ocr_impact: -0.05,
          visual_impact: -0.03,
          truth_laundering_penalty: 0.02,
          total_penalty: 0.10
        },
        cost: %{
          ocr: Decimal.new("0.02"),
          vision: Decimal.new("0.08"),
          total: Decimal.new("0.10"),
          budget_enforced: false
        },
        truth_laundering: %{
          detected: false,
          indicators: [],
          authority_gap: 0.0,
          visual_authority: 0.75,
          content_credibility: 0.70
        },
        hallucination_guard: %{
          triggered: false,
          confidence_threshold: 0.70,
          marked_sections: [],
          original_text: "Sample extracted text",
          marked_text: "Sample extracted text"
        }
      },
      attrs
    )
  end

  def high_quality_vision_result_factory do
    vision_analysis_result_factory(%{
      perception: %{
        text: "High quality financial report\nRevenue: $4.2M\nGrowth: 32%",
        ocr_confidence: 0.94,
        visual_elements: ["professional chart", "clean layout", "data visualization"],
        visual_authority: 0.88,
        visual_quality: 0.91,
        element_count: 3
      },
      confidence: %{
        base: 0.85,
        final: 0.82,
        ocr_impact: -0.02,
        visual_impact: -0.01,
        truth_laundering_penalty: 0.0,
        total_penalty: 0.03
      }
    })
  end

  def low_quality_vision_result_factory do
    vision_analysis_result_factory(%{
      perception: %{
        text: "[UNREADABLE] S0m3 p00rly [UNREADABLE] t3xt",
        ocr_confidence: 0.42,
        visual_elements: ["blurry image", "poor scan"],
        visual_authority: 0.32,
        visual_quality: 0.28,
        element_count: 2
      },
      confidence: %{
        base: 0.75,
        final: 0.35,
        ocr_impact: -0.30,
        visual_impact: -0.08,
        truth_laundering_penalty: 0.02,
        total_penalty: 0.40
      },
      hallucination_guard: %{
        triggered: true,
        confidence_threshold: 0.70,
        marked_sections: [
          %{start: 0, end: 12, confidence: 0.35},
          %{start: 24, end: 35, confidence: 0.40}
        ],
        original_text: "S0m3 p00rly r3c0gn1z3d t3xt",
        marked_text: "[UNREADABLE] S0m3 p00rly [UNREADABLE] t3xt"
      }
    })
  end

  def truth_laundering_vision_result_factory do
    vision_analysis_result_factory(%{
      perception: %{
        text: "97% of Experts Agree! Revolutionary breakthrough!",
        ocr_confidence: 0.92,
        visual_elements: ["high-end infographic", "3D charts", "stock photos"],
        visual_authority: 0.93,
        visual_quality: 0.88,
        element_count: 3
      },
      confidence: %{
        base: 0.75,
        final: 0.45,
        ocr_impact: -0.03,
        visual_impact: -0.02,
        truth_laundering_penalty: 0.25,
        total_penalty: 0.30
      },
      truth_laundering: %{
        detected: true,
        indicators: [
          "unsubstantiated statistics",
          "vague expert references",
          "hyperbolic claims"
        ],
        authority_gap: 0.38,
        visual_authority: 0.93,
        content_credibility: 0.55
      }
    })
  end

  # Helper functions
  def generate_image_url(type \\ :normal) do
    case type do
      :high_quality -> "https://example.com/high_quality_chart_#{:rand.uniform(10000)}.png"
      :low_quality -> "https://example.com/low_quality_scan_#{:rand.uniform(10000)}.jpg"
      :truth_laundering -> "https://example.com/infographic_#{:rand.uniform(10000)}.png"
      _ -> "https://example.com/image_#{:rand.uniform(10000)}.png"
    end
  end

  def generate_api_key do
    "sk_test_" <> Base.encode64(:crypto.strong_rand_bytes(24))
  end

  def generate_external_id do
    "ext_" <> Integer.to_string(:rand.uniform(999_999))
  end
end
