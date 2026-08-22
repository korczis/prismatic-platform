defmodule PrismaticConversations.Source do
  @moduledoc """
  A registered origin of imported conversations: one provider account/export lineage.

  A `Source` identifies *where* conversations came from (which provider, which
  variant of that provider's data — export vs. API vs. local session store —
  and which account), independent of any single import. Multiple `ImportRun`s
  reference the same `Source` over time (e.g. weekly ChatGPT export downloads).

  ## Provider / variant examples

      provider: "openai",   provider_variant: "chatgpt_export"
      provider: "openai",   provider_variant: "codex_local"
      provider: "anthropic", provider_variant: "claude_export"
      provider: "anthropic", provider_variant: "claude_code_local"
      provider: "google",   provider_variant: "gemini_takeout"
      provider: "generic",  provider_variant: "jsonl_v1"
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @source_kinds ~w(export api local_session generic_file)

  schema "conversations_sources" do
    field(:provider, :string)
    field(:provider_variant, :string)
    field(:account_ref, :string)
    field(:workspace_ref, :string)
    field(:external_id, :string)
    field(:source_kind, :string)
    field(:capabilities, :map, default: %{})
    field(:first_seen_at, :utc_datetime_usec)
    field(:last_seen_at, :utc_datetime_usec)
    field(:metadata, :map, default: %{})

    has_many(:import_runs, PrismaticConversations.ImportRun)
    has_many(:conversations, PrismaticConversations.Conversation)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(provider provider_variant source_kind)a
  @optional_fields ~w(account_ref workspace_ref external_id capabilities
                       first_seen_at last_seen_at metadata)a

  @doc """
  Changeset for creating/updating a source.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(source, attrs) do
    source
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:source_kind, @source_kinds)
    |> unique_constraint([:provider, :provider_variant, :account_ref],
      name: :conversations_sources_identity_idx
    )
  end

  @doc "Valid `source_kind` values."
  @spec source_kinds() :: [String.t()]
  def source_kinds, do: @source_kinds
end
