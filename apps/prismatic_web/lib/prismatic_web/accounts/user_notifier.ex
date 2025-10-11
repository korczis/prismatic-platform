defmodule PrismaticWeb.Accounts.UserNotifier do
  @moduledoc false
  require Logger

  # Simple email delivery stub - in production, integrate with your email service
  defp deliver(recipient, subject, body) do
    Logger.info("Email delivery: #{recipient} - #{subject}")
    Logger.debug("Email body: #{body}")
    {:ok, %{to: recipient, subject: subject, body: body}}
  end

  @doc """
  Deliver instructions to confirm account.
  """
  def deliver_confirmation_instructions(user, url) do
    deliver(user.email, "Confirmation instructions", """

    ==============================

    Hi #{user.email},

    You can confirm your account by visiting the URL below:

    #{url}

    If you didn't create an account with us, please ignore this.

    ==============================
    """)
  end

  @doc """
  Deliver instructions to reset a user password.
  """
  def deliver_reset_password_instructions(user, url) do
    deliver(user.email, "Reset password instructions", """

    ==============================

    Hi #{user.email},

    You can reset your password by visiting the URL below:

    #{url}

    If you didn't request this change, please ignore this.

    ==============================
    """)
  end

  @doc """
  Deliver instructions to update a user email.
  """
  def deliver_update_email_instructions(user, url) do
    deliver(user.email, "Update email instructions", """

    ==============================

    Hi #{user.email},

    You can change your email by visiting the URL below:

    #{url}

    If you didn't request this change, please ignore this.

    ==============================
    """)
  end

  @doc """
  Deliver account locked notification.
  """
  def deliver_account_locked_notification(user, duration_seconds) do
    duration_minutes = div(duration_seconds, 60)

    deliver(user.email, "Account Locked - Security Alert", """

    ==============================

    Hi #{user.email},

    Your account has been temporarily locked due to multiple failed login attempts.

    Duration: #{duration_minutes} minutes
    Locked at: #{DateTime.utc_now() |> DateTime.to_string()}

    This is a security measure to protect your account. You will be able to log in again after the lockout period expires.

    If you did not attempt to log in, please contact support immediately.

    ==============================
    """)
  end

  @doc """
  Deliver account unlocked notification.
  """
  def deliver_account_unlocked_notification(user) do
    deliver(user.email, "Account Unlocked", """

    ==============================

    Hi #{user.email},

    Your account has been automatically unlocked. You can now log in normally.

    Unlocked at: #{DateTime.utc_now() |> DateTime.to_string()}

    If you did not expect this notification, please contact support immediately.

    ==============================
    """)
  end
end
