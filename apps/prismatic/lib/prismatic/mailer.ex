defmodule Prismatic.Mailer do
  @moduledoc """
  Mailer module for Prismatic platform email functionality.

  Uses Swoosh as the underlying email delivery system. This module provides
  a centralized way to send emails across the platform including notifications,
  alerts, and system communications.
  """

  use Swoosh.Mailer, otp_app: :prismatic
end
