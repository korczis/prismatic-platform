defmodule Sparkline.Mailer do
  use Swoosh.Mailer, otp_app: :sparkline

  import Swoosh.Email

  @doc """
  Deliver confirmation instructions to user.
  """
  def deliver_confirmation_instructions(user, url) do
    email =
      new()
      |> to({user.email, user.email})
      |> from({"Sparkline", "noreply@sparkline.app"})
      |> subject("Confirm your Sparkline account")
      |> html_body("""
      <h2>Welcome to Sparkline!</h2>
      <p>Please confirm your email address by clicking the link below:</p>
      <p><a href="#{url}">Confirm Email</a></p>
      <p>Or copy and paste this URL into your browser:</p>
      <p>#{url}</p>
      <p>If you didn't create an account with us, please ignore this email.</p>
      """)
      |> text_body("""
      Welcome to Sparkline!

      Please confirm your email address by visiting:

      #{url}

      If you didn't create an account with us, please ignore this email.
      """)

    deliver(email)
  end

  @doc """
  Deliver reset password instructions to user.
  """
  def deliver_reset_password_instructions(user, url) do
    email =
      new()
      |> to({user.email, user.email})
      |> from({"Sparkline", "noreply@sparkline.app"})
      |> subject("Reset your Sparkline password")
      |> html_body("""
      <h2>Password Reset Request</h2>
      <p>We received a request to reset your password. Click the link below to set a new password:</p>
      <p><a href="#{url}">Reset Password</a></p>
      <p>Or copy and paste this URL into your browser:</p>
      <p>#{url}</p>
      <p>This link will expire in 24 hours.</p>
      <p>If you didn't request a password reset, please ignore this email and your password will remain unchanged.</p>
      """)
      |> text_body("""
      Password Reset Request

      We received a request to reset your password. Visit the link below to set a new password:

      #{url}

      This link will expire in 24 hours.

      If you didn't request a password reset, please ignore this email and your password will remain unchanged.
      """)

    deliver(email)
  end
end
