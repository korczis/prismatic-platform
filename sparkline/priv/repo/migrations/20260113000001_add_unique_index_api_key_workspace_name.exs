defmodule Sparkline.Repo.Migrations.AddUniqueIndexApiKeyWorkspaceName do
  use Ecto.Migration

  def change do
    # Add unique constraint for active API keys per workspace with the same name
    # This ensures we can't have duplicate "JWT Auto-Provisioned" or "Lovable Integration" keys
    # Only applies to non-revoked keys (where revoked_at IS NULL)
    create_if_not_exists unique_index(:api_keys, [:workspace_id, :name],
                           name: :api_keys_workspace_id_name_unique_when_active,
                           where: "revoked_at IS NULL",
                           comment:
                             "Ensures unique active API key names per workspace for self-healing"
                         )
  end
end
