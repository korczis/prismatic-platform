defmodule PrismaticCer.Repo.Migrations.UpdateVettingDepthDefault do
  use Ecto.Migration

  def up do
    # Update any existing records with :standard depth to :comprehensive
    # This ensures consistency with the simplified vetting approach
    execute """
      UPDATE cer_vetting_results
      SET depth = 'comprehensive'
      WHERE depth IN ('standard', 'basic');
    """

    # Update the default value for new records
    alter table(:cer_vetting_results) do
      modify :depth, :string, default: "comprehensive"
    end
  end

  def down do
    # Allow rollback if needed
    alter table(:cer_vetting_results) do
      modify :depth, :string, default: "standard"
    end
  end
end
