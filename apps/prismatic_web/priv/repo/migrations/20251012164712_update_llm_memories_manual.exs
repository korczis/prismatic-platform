defmodule PrismaticWeb.Repo.Migrations.UpdateLlmMemoriesManual do
  @moduledoc false
  use Ecto.Migration

  def change do
    execute(
      """
      ALTER TABLE llm_memories
      ADD COLUMN IF NOT EXISTS score FLOAT DEFAULT 0.0,
      ADD COLUMN IF NOT EXISTS session_id VARCHAR(255),
      ADD COLUMN IF NOT EXISTS embedding FLOAT[],
      ADD COLUMN IF NOT EXISTS expires_at TIMESTAMP;
      """,
      ""
    )

    execute(
      """
      CREATE INDEX IF NOT EXISTS llm_memories_score_index ON llm_memories (score);
      """,
      ""
    )

    execute(
      """
      CREATE INDEX IF NOT EXISTS llm_memories_session_id_index ON llm_memories (session_id);
      """,
      ""
    )

    execute(
      """
      CREATE INDEX IF NOT EXISTS llm_memories_expires_at_index ON llm_memories (expires_at);
      """,
      ""
    )
  end
end
