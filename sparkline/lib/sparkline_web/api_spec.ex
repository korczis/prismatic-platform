defmodule SparklineWeb.ApiSpec do
  @moduledoc """
  OpenAPI specification for Sparkline API
  """

  alias OpenApiSpex.{OpenApi, Server, Info}
  alias SparklineWeb.{Endpoint, Router}

  alias SparklineWeb.Schemas.{
    SparklineAnalyzeApi,
    AnalysisApi,
    AuthApi,
    BillingApi,
    UserApi,
    EmailTestApi,
    SparklineApiKey
  }

  @behaviour OpenApi

  @impl OpenApi
  def spec do
    %OpenApi{
      info: %Info{
        title: "Sparkline CORE Analysis API",
        version: "1.1.0",
        description: """
        ## Sparkline CORE Analysis Engine

        Production API for the Sparkline CORE v1.1.0 strategic content analysis engine.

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
      servers: [
        Server.from_endpoint(Endpoint)
      ],
      paths: OpenApiSpex.Paths.from_router(Router),
      components: %OpenApiSpex.Components{
        securitySchemes: %{
          "BearerAuth" => %OpenApiSpex.SecurityScheme{
            type: "http",
            scheme: "bearer",
            bearerFormat: "JWT",
            description: """
            JWT Bearer token authentication.

            To authenticate:
            1. Call POST /api/v1/auth/login with your email and password
            2. Copy the 'access_token' from the response
            3. Click the 'Authorize' button at the top of this page
            4. Paste the token (without 'Bearer' prefix) and click 'Authorize'

            The token will be automatically included in all subsequent requests.
            """
          },
          "ApiKeyAuth" => %OpenApiSpex.SecurityScheme{
            type: "apiKey",
            in: "header",
            name: "X-API-Key",
            description: """
            API Key authentication for programmatic access.

            To use API Key:
            1. Generate an API key from your workspace settings
            2. Click the 'Authorize' button at the top of this page
            3. Enter your API key in the ApiKeyAuth field
            4. Click 'Authorize'

            The API key will be automatically included as X-API-Key header.
            """
          },
          "JwtAuth" => %OpenApiSpex.SecurityScheme{
            type: "http",
            scheme: "bearer",
            bearerFormat: "JWT",
            description: """
            JWT Bearer token authentication (alias for BearerAuth).

            To authenticate:
            1. Call POST /api/v1/auth/login with your email and password
            2. Copy the 'access_token' from the response
            3. Click the 'Authorize' button at the top of this page
            4. Paste the token (without 'Bearer' prefix) and click 'Authorize'

            The token will be automatically included in all subsequent requests.
            """
          }
        },
        schemas: %{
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
          "PlatformIntelligence" => AnalysisApi.PlatformIntelligence.schema(),
          "DecisionGatesSummary" => AnalysisApi.DecisionGatesSummary.schema(),
          "EpistemicAnalysis" => AnalysisApi.EpistemicAnalysis.schema(),
          "EpistemicSplit" => AnalysisApi.EpistemicSplit.schema(),
          "VisionAnalysis" => AnalysisApi.VisionAnalysis.schema(),
          "TraitAnalysis" => AnalysisApi.TraitAnalysis.schema(),
          "AnalysisResult" => AnalysisApi.AnalysisResult.schema(),
          "AnalysisResponse" => AnalysisApi.AnalysisResponse.schema(),
          "AnalysisListResponse" => AnalysisApi.AnalysisListResponse.schema(),
          "AnalysisStatsResponse" => AnalysisApi.AnalysisStatsResponse.schema(),
          "DeleteResponse" => AnalysisApi.DeleteResponse.schema(),
          "AnalysisErrorResponse" => AnalysisApi.ErrorResponse.schema(),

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
          "UserErrorResponse" => UserApi.ErrorResponse.schema()
        }
      },
      security: [
        # Default security - can be overridden per operation
        %{"BearerAuth" => []},
        %{"ApiKeyAuth" => []}
      ],
      tags: [
        %{
          name: "Authentication",
          description: "User authentication and session management"
        },
        %{
          name: "Billing",
          description: "Subscription, payment, and billing operations"
        },
        %{
          name: "Analysis",
          description: "Content analysis and processing"
        },
        %{
          name: "User Management",
          description: "User profile and account management"
        },
        %{
          name: "Email Testing",
          description: "Email delivery testing and verification"
        },
        %{
          name: "Lovable Integration",
          description: "API key provisioning for Lovable frontend integration"
        }
      ]
    }
  end
end
