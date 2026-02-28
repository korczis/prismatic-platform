defmodule PerimeterStandalone.Repo.Migrations.AddAnalysisDataToDiscoveries do
  use Ecto.Migration

  def change do
    alter table(:perimeter_discoveries) do
      add :dns_analysis, :map, default: %{}
      add :tls_analysis, :map, default: %{}
      add :http_analysis, :map, default: %{}
    end
  end
end
