defmodule PrismaticWeb.Repo do
  use Ecto.Repo,
    otp_app: :prismatic_web,
    adapter: Ecto.Adapters.Postgres
end
