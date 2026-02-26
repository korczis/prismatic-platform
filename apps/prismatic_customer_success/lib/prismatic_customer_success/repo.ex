defmodule PrismaticCustomerSuccess.Repo do
  @moduledoc """
  Ecto Repository for Prismatic Customer Success.

  Provides database access for customer success tracking,
  analytics, and reporting data.
  """

  use Ecto.Repo,
    otp_app: :prismatic_customer_success,
    adapter: Ecto.Adapters.Postgres
end
