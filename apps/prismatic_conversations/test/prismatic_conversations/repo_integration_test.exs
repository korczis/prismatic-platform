defmodule PrismaticConversations.RepoIntegrationTest do
  @moduledoc """
  DB-backed integration tests proving the migration's actual table/index
  structure matches what each schema's changeset expects.

  Changeset-only tests (`*_test.exs` in this directory) verify in-memory
  validation logic but never round-trip through `Repo.insert/1` — they
  cannot catch a mismatch between a changeset's `unique_constraint(...,
  name: :some_index)` and what the migration actually named that index,
  which would cause Ecto to silently fail to translate a real DB
  constraint violation into a changeset error (raising instead). This
  file closes that gap: every named constraint referenced by a
  `prismatic_conversations` schema is exercised here against the real
  migrated schema in PostgreSQL.
  """

  use ExUnit.Case, async: false

  alias PrismaticConversations.{
    Attachment,
    ContentBlock,
    Conversation,
    ImportRun,
    Message,
    RawBlob,
    Source
  }

  alias PrismaticConversations.Repo, as: RepoAccessor

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(RepoAccessor.repo())
    :ok
  end

  defp repo, do: RepoAccessor.repo()

  defp insert_source!(overrides \\ %{}) do
    attrs =
      Map.merge(
        %{
          provider: "openai",
          provider_variant: "chatgpt_export",
          source_kind: "export",
          account_ref: "repo-integration-#{System.unique_integer([:positive])}"
        },
        overrides
      )

    %Source{} |> Source.changeset(attrs) |> repo().insert!()
  end

  defp insert_conversation!(source, overrides \\ %{}) do
    attrs =
      Map.merge(
        %{
          provider: source.provider,
          source_id: source.id,
          first_observed_at: DateTime.utc_now(),
          last_observed_at: DateTime.utc_now(),
          provider_conversation_id: "conv-#{System.unique_integer([:positive])}"
        },
        overrides
      )

    %Conversation{} |> Conversation.changeset(attrs) |> repo().insert!()
  end

  describe "Source — unique constraint conversations_sources_identity_idx" do
    test "a second insert with the same (provider, provider_variant, account_ref) is rejected via the changeset, not a raised DB error" do
      account_ref = "dup-account-#{System.unique_integer([:positive])}"
      insert_source!(%{account_ref: account_ref})

      attrs = %{
        provider: "openai",
        provider_variant: "chatgpt_export",
        source_kind: "export",
        account_ref: account_ref
      }

      assert {:error, changeset} = %Source{} |> Source.changeset(attrs) |> repo().insert()
      assert "has already been taken" in errors_on(changeset).provider
    end
  end

  describe "ImportRun — foreign_key_constraint on source_id" do
    test "referencing a real source_id succeeds" do
      source = insert_source!()

      run =
        %ImportRun{}
        |> ImportRun.changeset(%{source_id: source.id})
        |> repo().insert!()

      assert run.source_id == source.id
    end

    test "a non-existent source_id is rejected via the changeset, not a raised DB error" do
      attrs = %{source_id: Ecto.UUID.generate()}

      assert {:error, changeset} = %ImportRun{} |> ImportRun.changeset(attrs) |> repo().insert()
      assert "does not exist" in errors_on(changeset).source_id
    end
  end

  describe "RawBlob — sha256 as primary key" do
    test "inserting and re-fetching by sha256 round-trips correctly" do
      sha256 = :crypto.hash(:sha256, "integration test content") |> Base.encode16(case: :lower)

      %RawBlob{}
      |> RawBlob.changeset(%{sha256: sha256, byte_size: 25})
      |> repo().insert!()

      fetched = repo().get(RawBlob, sha256)
      assert fetched.sha256 == sha256
      assert fetched.byte_size == 25
    end
  end

  describe "Conversation — unique constraint conversations_conversations_identity_idx" do
    test "a second insert with the same (source_id, provider_conversation_id) is rejected via the changeset" do
      source = insert_source!()
      provider_conversation_id = "dup-conv-#{System.unique_integer([:positive])}"

      insert_conversation!(source, %{provider_conversation_id: provider_conversation_id})

      attrs = %{
        provider: source.provider,
        source_id: source.id,
        first_observed_at: DateTime.utc_now(),
        last_observed_at: DateTime.utc_now(),
        provider_conversation_id: provider_conversation_id
      }

      assert {:error, changeset} = %Conversation{} |> Conversation.changeset(attrs) |> repo().insert()

      # Ecto attaches a composite unique_constraint's error to the FIRST
      # field in the list ([:source_id, :provider_conversation_id]) unless
      # a `:field` option overrides it — confirmed here against the real
      # migrated index, not assumed.
      assert "has already been taken" in errors_on(changeset).source_id
    end
  end

  describe "Message — DAG via parent_id self-reference + conversations_messages_identity_idx" do
    test "a message can reference another message as parent_id (real FK, self-join)" do
      source = insert_source!()
      conversation = insert_conversation!(source)

      parent =
        %Message{}
        |> Message.changeset(%{conversation_id: conversation.id, role: "user"})
        |> repo().insert!()

      child =
        %Message{}
        |> Message.changeset(%{conversation_id: conversation.id, role: "assistant", parent_id: parent.id})
        |> repo().insert!()

      assert child.parent_id == parent.id
    end

    test "two messages sharing one parent_id (a real branch/fork) both persist" do
      source = insert_source!()
      conversation = insert_conversation!(source)

      parent =
        %Message{}
        |> Message.changeset(%{conversation_id: conversation.id, role: "user"})
        |> repo().insert!()

      branch_a =
        %Message{}
        |> Message.changeset(%{conversation_id: conversation.id, role: "assistant", parent_id: parent.id})
        |> repo().insert!()

      branch_b =
        %Message{}
        |> Message.changeset(%{conversation_id: conversation.id, role: "assistant", parent_id: parent.id})
        |> repo().insert!()

      assert branch_a.parent_id == parent.id
      assert branch_b.parent_id == parent.id
      refute branch_a.id == branch_b.id
    end

    test "a second insert with the same (conversation_id, provider_message_id) is rejected via the changeset" do
      source = insert_source!()
      conversation = insert_conversation!(source)
      provider_message_id = "dup-msg-#{System.unique_integer([:positive])}"

      %Message{}
      |> Message.changeset(%{conversation_id: conversation.id, role: "user", provider_message_id: provider_message_id})
      |> repo().insert!()

      attrs = %{conversation_id: conversation.id, role: "user", provider_message_id: provider_message_id}

      assert {:error, changeset} = %Message{} |> Message.changeset(attrs) |> repo().insert()

      # Same Ecto convention as Conversation's test above: the error lands
      # on the first field of [:conversation_id, :provider_message_id].
      assert "has already been taken" in errors_on(changeset).conversation_id
    end
  end

  describe "ContentBlock — foreign_key_constraint on message_id" do
    test "inserting a content block against a real message succeeds" do
      source = insert_source!()
      conversation = insert_conversation!(source)

      message =
        %Message{}
        |> Message.changeset(%{conversation_id: conversation.id, role: "user"})
        |> repo().insert!()

      block =
        %ContentBlock{}
        |> ContentBlock.changeset(%{message_id: message.id, kind: "text", position: 0, text: "hello"})
        |> repo().insert!()

      assert block.message_id == message.id
    end
  end

  describe "Attachment — no uniqueness constraint on raw_blob_sha256 (design decision pinned by test)" do
    test "two Attachment rows may reference the same raw_blob_sha256 with no conflict" do
      source = insert_source!()
      conversation = insert_conversation!(source)
      sha256 = :crypto.hash(:sha256, "shared attachment content") |> Base.encode16(case: :lower)

      %RawBlob{}
      |> RawBlob.changeset(%{sha256: sha256, byte_size: 10})
      |> repo().insert!()

      attachment_a =
        %Attachment{}
        |> Attachment.changeset(%{conversation_id: conversation.id, availability: "available", raw_blob_sha256: sha256})
        |> repo().insert!()

      attachment_b =
        %Attachment{}
        |> Attachment.changeset(%{conversation_id: conversation.id, availability: "available", raw_blob_sha256: sha256})
        |> repo().insert!()

      assert attachment_a.raw_blob_sha256 == sha256
      assert attachment_b.raw_blob_sha256 == sha256
      refute attachment_a.id == attachment_b.id
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
