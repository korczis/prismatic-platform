defmodule SparklineWeb.ApiSpec do
  @moduledoc """
  OpenAPI specification for Viral Expert API
  """

  alias OpenApiSpex.{Info, OpenApi, Server}
  alias SparklineWeb.{Endpoint, Router}

  alias SparklineWeb.Schemas.{
    AnalysisApi,
    AuthApi,
    BillingApi,
    Common,
    CreditApi,
    DualAnalysisApi,
    EmailTestApi,
    SparklineAnalyzeApi,
    SparklineApiKey,
    UserApi
  }

  alias SparklineWeb.Schemas.Api.V1.AnalysisHistory

  @behaviour OpenApi

  @impl OpenApi
  def spec do
    %OpenApi{
      info: %Info{
        title: "Viral Expert CORE Analysis API",
        version: "1.1.0",
        description: """
        ## Viral Expert CORE Analysis Engine

        Production API for the Viral Expert CORE v1.1.0 strategic content analysis engine.

        ### Single Mode Operation:
        - **CORE Mode ONLY**: Full epistemic analysis with Monte Carlo simulation (~8s)
        - **No Mode Switching**: API always uses CORE - no parameters or fallback options
        - **Internal Baseline**: LITE exists only internally for validation (not exposed)

        ### CORE Engine Features:
        - Deterministic analysis with seeded randomness
        - Epistemic confidence splitting (content vs model confidence)
        - Monte Carlo distribution simulation (1000+ iterations)
        - Platform-specific algorithmic gates analysis
        - Counterfactual scenario generation with impact scoring
        - Audience resonance modeling across archetypes
        - Truth claims extraction with confidence scoring
        - Uncertainty detection and conflict resolution

        ### Production Use Cases:
        - Strategic content optimization for paying customers
        - Data-driven posting decisions based on epistemic confidence
        - Platform-specific content adaptation strategies
        - A/B testing scenarios with counterfactual analysis
        - Engagement prediction with distribution modeling
        """
      },
      servers: servers_for_environment(),
      paths: filter_paths(OpenApiSpex.Paths.from_router(Router)),
      components: %OpenApiSpex.Components{
        securitySchemes: %{
          "BearerAuth" => %OpenApiSpex.SecurityScheme{
            type: "http",
            scheme: "bearer",
            bearerFormat: "JWT",
            description: """
            JWT Bearer token authentication for user-authenticated endpoints.

            To authenticate:
            1. Call POST /api/v1/auth/login with your email and password
            2. Copy the 'access_token' from the response
            3. Click the 'Authorize' button at the top of this page
            4. In the BearerAuth field, paste the token (without 'Bearer' prefix)
            5. Click 'Authorize'

            The token will be sent as: Authorization: Bearer eyJ...
            Used for: Billing, User Profile, Workspace Management endpoints
            """
          },
          "ApiKeyBearerAuth" => %OpenApiSpex.SecurityScheme{
            type: "http",
            scheme: "bearer",
            bearerFormat: "API_KEY",
            description: """
            API Key authentication using Bearer scheme for programmatic access.

            To authenticate with API Key:

            **FOR STAGING (sparkline-staging.fly.dev)**:
            1. First obtain a JWT token:
               - POST /api/v1/auth/register to create account
               - POST /api/v1/auth/login to get JWT token
            2. Use JWT to provision API key:
               - POST /api/v1/sparkline_api_key with JWT Bearer token
            3. Use the API key in this field (without 'Bearer' prefix)

            **FOR PRODUCTION**:
            1. Generate an API key from your workspace settings
            2. Click the 'Authorize' button at the top of this page
            3. In the ApiKeyBearerAuth field, enter your API key (without 'Bearer' prefix)
            4. Click 'Authorize'

            The API key will be sent as: Authorization: Bearer sk_...
            Used for: Analysis endpoints (/api/sparkline/v1/analyze, /api/v1/analyze, /api/sparkline/v1/history)
            """
          }
        },
        schemas: %{
          # Common schemas used across multiple endpoints
          "ErrorResponse" => Common.ErrorResponse.schema(),

          # Legacy Sparkline schemas - explicitly call schema() method
          "SparklineAnalyzeRequest" => SparklineAnalyzeApi.AnalyzeRequest.schema(),
          "SparklineAnalyzeResponse" => SparklineAnalyzeApi.AnalyzeResponse.schema(),
          "SparklineErrorResponse" => SparklineAnalyzeApi.ErrorResponse.schema(),

          # Email Testing schemas
          "TestEmailRequest" => EmailTestApi.TestEmailRequest.schema(),
          "TestEmailResponse" => EmailTestApi.TestEmailResponse.schema(),
          "EmailTestErrorResponse" => EmailTestApi.ErrorResponse.schema(),

          # Sparkline API Key Provisioning schemas
          "SparklineApiKeyProvisionRequest" => SparklineApiKey.ProvisionRequest.schema(),
          "SparklineApiKeyCreatedResponse" => SparklineApiKey.ProvisionCreatedResponse.schema(),
          "SparklineApiKeyExistsResponse" => SparklineApiKey.ProvisionExistsResponse.schema(),
          "SparklineApiKeyErrorResponse" => SparklineApiKey.ErrorResponse.schema(),

          # Analysis API schemas
          "AnalysisCreateRequest" => AnalysisApi.AnalysisCreateRequest.schema(),
          "AnalysisCreateResponse" => AnalysisApi.AnalysisCreateResponse.schema(),
          "PlatformIntelligence" => AnalysisApi.PlatformIntelligence.schema(),
          "DecisionGatesSummary" => AnalysisApi.DecisionGatesSummary.schema(),
          "EpistemicAnalysis" => AnalysisApi.EpistemicAnalysis.schema(),
          "EpistemicSplit" => AnalysisApi.EpistemicSplit.schema(),
          "VisionAnalysis" => AnalysisApi.VisionAnalysis.schema(),
          "TraitAnalysis" => AnalysisApi.TraitAnalysis.schema(),
          "AnalysisTraits" => AnalysisApi.AnalysisTraits.schema(),
          "AnalysisResult" => AnalysisApi.AnalysisResult.schema(),
          "AnalysisResponse" => AnalysisApi.AnalysisResponse.schema(),
          "AnalysisListResponse" => AnalysisApi.AnalysisListResponse.schema(),
          "AnalysisStatsResponse" => AnalysisApi.AnalysisStatsResponse.schema(),
          "DeleteResponse" => AnalysisApi.DeleteResponse.schema(),
          "AnalysisErrorResponse" => AnalysisApi.AnalysisErrorResponse.schema(),

          # Dual Analysis API schemas
          "DualAnalysisRequest" => DualAnalysisApi.DualAnalysisRequest.schema(),
          "DualAnalysisResponse" => DualAnalysisApi.DualAnalysisResponse.schema(),
          "DualAnalysisErrorResponse" => DualAnalysisApi.DualAnalysisErrorResponse.schema(),
          "DualHistoryResponse" => DualAnalysisApi.DualHistoryResponse.schema(),
          "DualHistoryItem" => DualAnalysisApi.DualHistoryItem.schema(),
          "ComparisonResult" => DualAnalysisApi.ComparisonResult.schema(),
          "ComparisonMetrics" => DualAnalysisApi.ComparisonMetrics.schema(),

          # Auth API schemas
          "RegisterRequest" => AuthApi.RegisterRequest.schema(),
          "RegisterResponse" => AuthApi.RegisterResponse.schema(),
          "LoginRequest" => AuthApi.LoginRequest.schema(),
          "LoginResponse" => AuthApi.LoginResponse.schema(),
          "RefreshRequest" => AuthApi.RefreshRequest.schema(),
          "RefreshResponse" => AuthApi.RefreshResponse.schema(),
          "ForgotPasswordRequest" => AuthApi.ForgotPasswordRequest.schema(),
          "ResetPasswordRequest" => AuthApi.ResetPasswordRequest.schema(),
          "LogoutRequest" => AuthApi.LogoutRequest.schema(),
          "LogoutResponse" => AuthApi.LogoutResponse.schema(),
          "AccountLockedResponse" => AuthApi.AccountLockedResponse.schema(),
          "MessageResponse" => AuthApi.MessageResponse.schema(),
          "AuthErrorResponse" => AuthApi.ErrorResponse.schema(),
          "UserData" => AuthApi.UserData.schema(),
          "UserDataDetailed" => AuthApi.UserDataDetailed.schema(),
          "WorkspaceData" => AuthApi.WorkspaceData.schema(),
          "TokenData" => AuthApi.TokenData.schema(),

          # Billing API schemas
          "UpdateSubscriptionRequest" => BillingApi.UpdateSubscriptionRequest.schema(),
          "CancelSubscriptionRequest" => BillingApi.CancelSubscriptionRequest.schema(),
          "QuotaCheckRequest" => BillingApi.QuotaCheckRequest.schema(),
          "CheckoutSessionRequest" => BillingApi.CheckoutSessionRequest.schema(),
          "PortalSessionRequest" => BillingApi.PortalSessionRequest.schema(),
          "PaymentMethodRequest" => BillingApi.PaymentMethodRequest.schema(),
          "DodoWebhookRequest" => BillingApi.DodoWebhookRequest.schema(),
          "WebhookResponse" => BillingApi.WebhookResponse.schema(),
          "UsageResponse" => BillingApi.UsageResponse.schema(),
          "QuotaResponse" => BillingApi.QuotaResponse.schema(),
          "SubscriptionData" => BillingApi.SubscriptionData.schema(),
          "SubscriptionResponse" => BillingApi.SubscriptionResponse.schema(),
          "InvoiceData" => BillingApi.InvoiceData.schema(),
          "PaymentMethodData" => BillingApi.PaymentMethodData.schema(),
          "PlanData" => BillingApi.PlanData.schema(),
          "InvoicesResponse" => BillingApi.InvoicesResponse.schema(),
          "PaymentMethodsResponse" => BillingApi.PaymentMethodsResponse.schema(),
          "PurchasesResponse" => BillingApi.PurchasesResponse.schema(),
          "PurchaseData" => BillingApi.PurchaseData.schema(),
          "CheckoutSessionResponse" => BillingApi.CheckoutSessionResponse.schema(),
          "PortalSessionResponse" => BillingApi.PortalSessionResponse.schema(),
          "PlansResponse" => BillingApi.PlansResponse.schema(),
          "ReconciliationReportResponse" => BillingApi.ReconciliationReportResponse.schema(),
          "PaymentRequiredResponse" => BillingApi.PaymentRequiredResponse.schema(),
          "NotFoundResponse" => BillingApi.NotFoundResponse.schema(),
          "ForbiddenResponse" => BillingApi.ForbiddenResponse.schema(),
          "ValidationErrorResponse" => BillingApi.ValidationErrorResponse.schema(),
          "BillingErrorResponse" => BillingApi.ErrorResponse.schema(),

          # User API schemas
          "UpdateProfileRequest" => UserApi.UpdateProfileRequest.schema(),
          "UpdateProfileResponse" => UserApi.UpdateProfileResponse.schema(),
          "ChangePasswordRequest" => UserApi.ChangePasswordRequest.schema(),
          "PasswordChangedResponse" => UserApi.PasswordChangedResponse.schema(),
          "DeleteAccountRequest" => UserApi.DeleteAccountRequest.schema(),
          "UserProfileResponse" => UserApi.UserProfileResponse.schema(),
          "UserDetails" => UserApi.UserDetails.schema(),
          "WorkspaceWithRole" => UserApi.WorkspaceWithRole.schema(),
          "UserMessageResponse" => UserApi.MessageResponse.schema(),
          "UserErrorResponse" => UserApi.ErrorResponse.schema(),

          # Credit API schemas
          "CreditPurchaseRequest" => CreditApi.PurchaseRequest.schema(),
          "CreditPackage" => CreditApi.CreditPackage.schema(),
          "CreditBalanceResponse" => CreditApi.CreditBalanceResponse.schema(),
          "CreditPurchaseResponse" => CreditApi.PurchaseResponse.schema(),
          "CreditWebhookRequest" => CreditApi.WebhookRequest.schema(),
          "CreditWebhookResponse" => CreditApi.WebhookResponse.schema(),
          "CreditErrorResponse" => CreditApi.CreditError.schema(),
          "CreditTransaction" => CreditApi.CreditTransaction.schema(),
          "CreditHistoryResponse" => CreditApi.CreditHistoryResponse.schema(),

          # Analysis History API schemas
          "AnalysisHistoryItem" => AnalysisHistory.AnalysisHistoryItem.schema(),
          "AnalysisHistoryMeta" => AnalysisHistory.AnalysisHistoryMeta.schema(),
          "AnalysisHistoryResponse" => AnalysisHistory.AnalysisHistoryResponse.schema(),
          "AnalysisHistoryErrorResponse" => AnalysisHistory.ErrorResponse.schema()
        }
      },
      # No default security - each endpoint must declare its own
      tags: [
        %{
          name: "Analyze",
          description: "Content analysis and processing with CORE engine"
        },
        %{
          name: "Credits",
          description: "Credit management and purchase operations"
        },
        %{
          name: "Payments",
          description: "Payment methods and checkout operations"
        },
        %{
          name: "Invoices",
          description: "Invoice management and history"
        },
        %{
          name: "Webhooks",
          description: "Webhook endpoints for payment processors"
        },
        %{
          name: "Authentication",
          description: "User authentication and session management"
        },
        %{
          name: "User Management",
          description: "User profile and account management"
        }
      ]
    }
  end

  # Filters out legacy subscription/plan endpoints from the OpenAPI spec.
  # This function removes endpoints that use legacy subscription terminology
  # and keeps only credit-based billing endpoints.
  defp filter_paths(paths) do
    # List of endpoints to exclude from the OpenAPI spec
    excluded_endpoints = [
      # Legacy subscription/plan endpoints - MUST BE HIDDEN
      # GET/PUT/DELETE subscription operations
      "/api/v1/billing/subscription",
      # GET plans listing
      "/api/v1/billing/plans",
      # Dev sandbox subscription reset
      "/api/v1/dev/billing/reset_subscription"
    ]

    paths
    |> Enum.reject(fn {path, _path_item} ->
      # Check if the path should be excluded
      Enum.any?(excluded_endpoints, fn excluded ->
        # Match exact path or path with parameters (e.g., /api/v1/billing/subscription/{id})
        path == excluded || String.starts_with?(path, excluded <> "/")
      end)
    end)
    |> Map.new()
  end

  # Staging-only server override to prevent production URLs in staging Swagger UI
  # In staging: Uses relative server URL "/" so Swagger UI calls staging host
  # In production: Uses Server.from_endpoint(Endpoint) for https://api.viral.expert
  defp servers_for_environment do
    if System.get_env("FLY_APP_NAME") == "sparkline-staging" or
         System.get_env("ENVIRONMENT") == "staging" do
      [
        %OpenApiSpex.Server{
          url: "/",
          description: "Staging (relative to current host)",
          variables: %{}
        }
      ]
    else
      # Production: Use endpoint configuration (PHX_HOST -> api.viral.expert)
      [Server.from_endpoint(Endpoint)]
    end
  end
end
