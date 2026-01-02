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

  def build(:user, attrs) do
    default = %Sparkline.Auth.User{
      id: Ecto.UUID.generate(),
      email: "test_#{:rand.uniform(999999)}@example.com",
      hashed_password: hash_password("password123"),
      confirmed_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
    }
    struct!(default, Enum.into(attrs, []))
  end

  def build(:workspace, attrs) do
    # If no owner_id provided, create a user and use its ID
    owner_id =
      case attrs do
        %{owner_id: id} when not is_nil(id) -> id
        _ ->
          # Create and insert a user to get a valid owner_id
          user = insert(:user)
          user.id
      end

    default = %Sparkline.Workspace.Workspace{
      id: Ecto.UUID.generate(),
      name: "Test Workspace",
      slug: "test-workspace-#{:rand.uniform(999999)}",
      owner_id: owner_id,
      max_api_calls_per_month: 10_000,
      max_analyses_per_month: 1_000
    }
    struct!(default, Enum.into(attrs, []))
  end

  def build(:api_key, attrs) do
    default = %Sparkline.Auth.ApiKey{
      id: Ecto.UUID.generate(),
      key_hash: "test_key_hash_#{:rand.uniform(999999)}",
      key_prefix: "sk_test_",
      name: "Test API Key"
    }
    struct!(default, Enum.into(attrs, []))
  end

  # Vision Test Factories
  def vision_analysis_result_factory(attrs \\ %{}) do
    Map.merge(%{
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
    }, attrs)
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
    "ext_" <> Integer.to_string(:rand.uniform(999999))
  end
end