defmodule SparklineWeb.AuthTestHelpers do
  @moduledoc """
  Authentication helpers for testing API endpoints.

  Provides utilities for:
  - User authentication in tests
  - JWT token generation
  - Session management
  - Mock user creation
  """

  import Plug.Conn
  import Phoenix.ConnTest
  import ExUnit.Assertions

  @endpoint SparklineWeb.Endpoint

  @doc """
  Authenticate a user for API testing.

  Returns a connection with proper JWT authorization header.
  """
  def authenticate(conn, user) do
    case generate_token(user) do
      {:ok, token} ->
        put_req_header(conn, "authorization", "Bearer #{token}")

      {:error, _reason} ->
        # Fallback to mock token for testing
        mock_token = "test_token_#{user.id}"
        put_req_header(conn, "authorization", "Bearer #{mock_token}")
    end
  end

  @doc """
  Generate JWT token for user.
  """
  def generate_token(user) do
    # Try to use the real Guardian if available, otherwise mock
    if Code.ensure_loaded?(SparklineWeb.Guardian) do
      SparklineWeb.Guardian.encode_and_sign(user)
    else
      {:ok, "mock_jwt_token_#{user.id}"}
    end
  end

  @doc """
  Create a test user with default attributes.
  """
  def create_test_user(attrs \\ %{}) do
    default_attrs = %{
      id: System.unique_integer([:positive]),
      email: "test#{System.unique_integer([:positive])}@example.com",
      confirmed_at: DateTime.utc_now(),
      inserted_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }

    Map.merge(default_attrs, attrs)
  end

  @doc """
  Create an unconfirmed test user.
  """
  def create_unconfirmed_user(attrs \\ %{}) do
    attrs
    |> Map.put(:confirmed_at, nil)
    |> create_test_user()
  end

  @doc """
  Create an admin test user.
  """
  def create_admin_user(attrs \\ %{}) do
    attrs
    |> Map.put(:role, :admin)
    |> create_test_user()
  end

  @doc """
  Mock the accounts context for testing.
  """
  def mock_accounts_context do
    # Mock user retrieval
    Mox.stub(SparklineWeb.MockAccounts, :get_user, fn id ->
      create_test_user(%{id: id})
    end)

    # Mock user update
    Mox.stub(SparklineWeb.MockAccounts, :update_user, fn user, params ->
      {:ok, Map.merge(user, params)}
    end)

    # Mock user deletion
    Mox.stub(SparklineWeb.MockAccounts, :delete_user, fn _user ->
      {:ok, %{}}
    end)

    # Mock password change
    Mox.stub(SparklineWeb.MockAccounts, :change_password, fn _user, _current, _new ->
      {:ok, %{}}
    end)
  end

  @doc """
  Mock billing context for testing.
  """
  def mock_billing_context do
    # Mock subscription operations
    Mox.stub(SparklineWeb.MockBilling, :get_subscription, fn _user ->
      {:ok,
       %{
         id: "sub_test_123",
         status: "active",
         plan: "pro",
         current_period_end: DateTime.utc_now() |> DateTime.add(30, :day)
       }}
    end)

    # Mock invoice generation
    Mox.stub(SparklineWeb.MockBilling, :generate_invoice, fn params ->
      {:ok,
       %{
         id: "inv_test_#{:rand.uniform(1000)}",
         amount: params["amount"],
         description: params["description"],
         status: "draft"
       }}
    end)

    # Mock payment simulation
    Mox.stub(SparklineWeb.MockBilling, :simulate_payment, fn params ->
      {:ok,
       %{
         id: "pay_test_#{:rand.uniform(1000)}",
         amount: params["amount"],
         status: "succeeded",
         payment_method: params["payment_method"]
       }}
    end)

    # Mock test cards
    Mox.stub(SparklineWeb.MockBilling, :get_test_cards, fn ->
      {:ok,
       [
         %{
           number: "4242424242424242",
           brand: "visa",
           description: "Visa - Always succeeds"
         },
         %{
           number: "4000000000000002",
           brand: "visa",
           description: "Visa - Always fails"
         },
         %{
           number: "5555555555554444",
           brand: "mastercard",
           description: "Mastercard - Always succeeds"
         }
       ]}
    end)
  end

  @doc """
  Mock webhook processing for testing.
  """
  def mock_webhook_processing do
    Mox.stub(SparklineWeb.MockWebhooks, :verify_signature, fn _payload, _signature ->
      # Always valid for testing
      true
    end)

    Mox.stub(SparklineWeb.MockWebhooks, :process_event, fn event ->
      {:ok,
       %{
         event_id: "evt_test_#{:rand.uniform(1000)}",
         status: "processed",
         event_type: event["event_type"]
       }}
    end)
  end

  @doc """
  Setup complete test environment with all mocks.
  """
  def setup_test_environment do
    mock_accounts_context()
    mock_billing_context()
    mock_webhook_processing()

    # Mock Sparkline analysis for consistent testing
    Application.put_env(:sparkline, :test_mock_analysis, %{
      confidence_score: 0.85,
      viral_probability: 0.72,
      epistemic_metadata: %{epistemic_status: :high_confidence},
      trait_analysis: %{
        trait_profile: %{
          openness: 0.8,
          conscientiousness: 0.7,
          extraversion: 0.9,
          agreeableness: 0.6,
          neuroticism: 0.3
        },
        virality_scores: %{
          viral_potential: 0.72,
          confidence: 0.85,
          modality_scores: %{
            emotional_contagion: 0.8,
            social_amplification: 0.7,
            content_shareability: 0.75
          },
          active_modalities: 3
        },
        status: :complete,
        method: :full_analysis
      },
      platform_gates: %{
        primary_platform: "linkedin",
        platform_scores: %{
          linkedin: 0.85,
          x: 0.6,
          instagram: 0.7
        }
      },
      distribution_simulation: %{
        viral_probability: 0.72,
        confidence_interval: [0.65, 0.79]
      },
      counterfactuals: %{
        scenarios: [
          %{
            modification_type: "add_emoji",
            predicted_improvement: 0.15,
            specific_changes: ["Add 2-3 relevant emojis"],
            confidence: 0.8
          }
        ]
      },
      processing_time_ms: 1250,
      deterministic_seed: "test_seed_123",
      top_reasons: [
        "Strong professional tone matches LinkedIn audience",
        "Achievement announcement triggers engagement"
      ]
    })
  end

  @doc """
  Verify API response structure.
  """
  def assert_api_response(response, expected_status) do
    assert response.status == expected_status

    case expected_status do
      200 ->
        # Success response should be valid JSON
        assert is_map(Jason.decode!(response.resp_body))

      400..499 ->
        # Error response should have error structure
        body = Jason.decode!(response.resp_body)
        assert Map.has_key?(body, "error")
        assert Map.has_key?(body["error"], "code")
        assert Map.has_key?(body["error"], "message")

      500..599 ->
        # Server error
        body = Jason.decode!(response.resp_body)
        assert Map.has_key?(body, "error")
    end
  end

  @doc """
  Create valid Sparkline analysis request.
  """
  def valid_analysis_request(type \\ :text_only) do
    case type do
      :text_only ->
        %{
          "content" => "Test content for analysis with good engagement potential 🚀",
          "platform" => "linkedin"
        }

      :image_only ->
        %{
          "image_url" => "https://images.unsplash.com/photo-1516035069371-29a1b244cc32",
          "platform" => "instagram"
        }

      :text_and_image ->
        %{
          "content" => "Amazing sunset photo from my latest adventure! 🌅",
          "image_url" => "https://images.unsplash.com/photo-1506905925346-21bda4d32df4",
          "platform" => "instagram",
          "timing" => "evening"
        }
    end
  end

  @doc """
  Create invalid request for error testing.
  """
  def invalid_analysis_request(error_type) do
    case error_type do
      :empty_content ->
        %{"content" => "", "platform" => "linkedin"}

      :invalid_platform ->
        %{"content" => "test", "platform" => "invalid"}

      :content_too_long ->
        %{"content" => String.duplicate("A", 10001), "platform" => "linkedin"}

      :invalid_image_url ->
        %{"image_url" => "invalid-url", "platform" => "instagram"}

      :missing_input ->
        %{"platform" => "linkedin"}

      :invalid_timing ->
        %{"content" => "test", "platform" => "instagram", "timing" => "invalid"}
    end
  end

  @doc """
  Assert Sparkline analysis response structure.
  """
  def assert_analysis_response(response) do
    assert %{
             "meta" => meta,
             "analysis" => analysis
           } = response

    # Meta validation
    assert Map.has_key?(meta, "engine_version")
    assert Map.has_key?(meta, "request_id")
    assert Map.has_key?(meta, "timestamp")
    assert Map.has_key?(meta, "processing_time_ms")
    assert Map.has_key?(meta, "input_type")

    # Analysis validation
    assert Map.has_key?(analysis, "score")
    assert Map.has_key?(analysis, "confidence")
    assert Map.has_key?(analysis, "decision")
    assert Map.has_key?(analysis, "decision_label")

    # Score ranges
    assert analysis["score"] >= 0.0 and analysis["score"] <= 1.0
    assert analysis["confidence"] >= 0.0 and analysis["confidence"] <= 1.0

    # Valid decisions
    assert analysis["decision"] in ["post", "revise_content", "do_not_post"]
  end
end
