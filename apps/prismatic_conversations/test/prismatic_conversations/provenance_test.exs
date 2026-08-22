defmodule PrismaticConversations.ProvenanceTest do
  use ExUnit.Case, async: true

  alias PrismaticConversations.{Conversation, ImportRun, Message, Provenance, Source}

  setup do
    source = %Source{
      id: Ecto.UUID.generate(),
      provider: "openai",
      provider_variant: "chatgpt_export"
    }

    import_run = %ImportRun{
      id: Ecto.UUID.generate(),
      source_id: source.id,
      parser_version: "chatgpt_export/v1"
    }

    conversation = %Conversation{
      id: Ecto.UUID.generate(),
      source_id: source.id,
      provider: "openai",
      raw_blob_sha256: String.duplicate("a", 64)
    }

    %{source: source, import_run: import_run, conversation: conversation}
  end

  describe "for_message/4" do
    test "carries provider identity through to the message-level provenance", %{
      source: source,
      import_run: import_run,
      conversation: conversation
    } do
      message = %Message{id: Ecto.UUID.generate(), conversation_id: conversation.id, role: "user"}

      ref = Provenance.for_message(message, conversation, source, import_run)

      assert ref.provider == "openai"
      assert ref.provider_variant == "chatgpt_export"
      assert ref.source_id == source.id
      assert ref.import_run_id == import_run.id
      assert ref.parser_version == "chatgpt_export/v1"
      assert ref.canonical_record_type == "message"
      assert ref.canonical_record_id == message.id
    end

    test "falls back to the conversation's raw_blob_sha256 when the message has none", %{
      source: source,
      import_run: import_run,
      conversation: conversation
    } do
      message = %Message{
        id: Ecto.UUID.generate(),
        conversation_id: conversation.id,
        role: "user",
        raw_blob_sha256: nil
      }

      ref = Provenance.for_message(message, conversation, source, import_run)

      assert ref.raw_blob_sha256 == conversation.raw_blob_sha256
    end

    test "prefers the message's own raw_blob_sha256 when present", %{
      source: source,
      import_run: import_run,
      conversation: conversation
    } do
      message_hash = String.duplicate("b", 64)

      message = %Message{
        id: Ecto.UUID.generate(),
        conversation_id: conversation.id,
        role: "user",
        raw_blob_sha256: message_hash
      }

      ref = Provenance.for_message(message, conversation, source, import_run)

      assert ref.raw_blob_sha256 == message_hash
    end

    test "handles a nil import_run (e.g. reconstructed provenance for legacy data)", %{
      source: source,
      conversation: conversation
    } do
      message = %Message{id: Ecto.UUID.generate(), conversation_id: conversation.id, role: "user"}

      ref = Provenance.for_message(message, conversation, source, nil)

      assert ref.import_run_id == nil
      assert ref.parser_version == nil
    end
  end

  describe "for_conversation/3" do
    test "builds a conversation-level provenance ref", %{
      source: source,
      import_run: import_run,
      conversation: conversation
    } do
      ref = Provenance.for_conversation(conversation, source, import_run)

      assert ref.canonical_record_type == "conversation"
      assert ref.canonical_record_id == conversation.id
      assert ref.raw_blob_sha256 == conversation.raw_blob_sha256
    end
  end

  describe "to_uri/1" do
    test "renders a citable prismatic:// URI", %{source: source, import_run: import_run, conversation: conversation} do
      ref = Provenance.for_conversation(conversation, source, import_run)

      assert Provenance.to_uri(ref) == "prismatic://conversation/#{conversation.id}"
    end
  end
end
