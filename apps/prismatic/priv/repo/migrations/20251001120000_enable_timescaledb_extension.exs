defmodule Prismatic.Repo.Migrations.EnableTimescaledbExtension do
  use Ecto.Migration

  def up do
    # Enable TimescaleDB extension
    execute "CREATE EXTENSION IF NOT EXISTS timescaledb CASCADE"
  end

  def down do
    execute "DROP EXTENSION IF EXISTS timescaledb CASCADE"
  end
end
