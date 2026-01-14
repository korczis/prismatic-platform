defmodule SparklineWeb.EmailTestController do
  @moduledoc """
  Email Testing Controller for Swagger UI

  Provides a simple endpoint to test Mailgun email delivery in production.
  Available only in development or when explicitly enabled.
  """

  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias Sparkline.Mailer

  require Logger

  tags(["Email Testing"])

  operation(:send_test,
    summary: "Send test email via Mailgun",
    description: """
    Send a test email to verify Mailgun configuration.

    **Purpose**: Test email delivery in production environment

    **Requirements**:
    - Email address must be authorized in Mailgun (Authorized Recipients)
    - For sandbox domains, recipients must verify their email first

    **Processing**: 1-2 seconds

    **Use Cases**:
    - Verify Mailgun API key and domain configuration
    - Test email delivery before production use
    - Check email template rendering
    """,
    security: [%{"ApiKeyBearerAuth" => []}],
    request_body:
      {"Email test request", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/TestEmailRequest"},
       required: true},
    responses: %{
      200 =>
        {"Email sent successfully", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/TestEmailResponse"}},
      400 =>
        {"Invalid email address", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/EmailTestErrorResponse"}},
      422 =>
        {"Email delivery failed", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/EmailTestErrorResponse"}},
      500 =>
        {"Server error", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/EmailTestErrorResponse"}}
    }
  )

  def send_test(conn, %{"email" => email} = _params) do
    Logger.info("Email test requested for: #{email}")

    case validate_email(email) do
      :ok ->
        case send_test_email(email) do
          {:ok, _metadata} ->
            json(conn, %{
              success: true,
              message: "Test email sent successfully",
              email: email,
              note:
                "If using sandbox domain, ensure '#{email}' is in Authorized Recipients (Mailgun Dashboard → Sending → Authorized Recipients)"
            })

          {:error, reason} ->
            Logger.error("Email delivery failed: #{inspect(reason)}")

            conn
            |> put_status(:unprocessable_entity)
            |> json(%{
              error: %{
                code: "email_delivery_failed",
                message: "Failed to send email",
                details: format_error(reason)
              }
            })
        end

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: %{
            code: "invalid_email",
            message: "Invalid email address",
            details: reason
          }
        })
    end
  end

  def send_test(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{
      error: %{
        code: "missing_email",
        message: "Email address is required",
        details: "Provide 'email' field in request body"
      }
    })
  end

  defp validate_email(email) when is_binary(email) do
    email = String.trim(email)

    cond do
      email == "" ->
        {:error, "Email cannot be empty"}

      not String.contains?(email, "@") ->
        {:error, "Email must contain @"}

      not Regex.match?(~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/, email) ->
        {:error, "Invalid email format"}

      true ->
        :ok
    end
  end

  defp validate_email(_), do: {:error, "Email must be a string"}

  defp send_test_email(email) do
    # Create a fake user struct for the mailer
    user = %{email: email}

    # Use the existing confirmation mailer function
    # This tests the full email pipeline: Swoosh → Mailgun → Recipient
    url = "https://sparkline.fly.dev/test-confirmation-link"

    Mailer.deliver_confirmation_instructions(user, url)
  end

  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp format_error(reason), do: inspect(reason)
end
