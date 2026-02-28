defmodule PerimeterStandalone.Repo.Migrations.AddPhase5EnhancedDiscoveryFields do
  @moduledoc """
  Migration to add Phase 5 Enhanced Discovery fields to perimeter_discoveries table.

  Adds Certificate Transparency, RDAP, ASN, GeoIP, and Reverse DNS analysis fields.
  """

  use Ecto.Migration

  def change do
    alter table(:perimeter_discoveries) do
      # Phase 5 Enhanced Discovery Fields
      add :certificate_transparency, :map, default: %{}
      add :rdap_analysis, :map, default: %{}
      add :asn_analysis, :map, default: %{}
      add :geoip_analysis, :map, default: %{}
      add :reverse_dns_analysis, :map, default: %{}
    end
  end
end