defmodule PrismaticEmbodiment.AvatarEpisodicEventTest do
  use ExUnit.Case

  alias PrismaticEmbodiment.AvatarEpisodicEvent

  describe "changeset/2" do
    test "accepts valid utterance event" do
      attrs = %{
        "avatar_id" => 1,
        "session_id" => "session-abc",
        "event_type" => :utterance,
        "payload" => %{"text" => "Hello"}
      }

      changeset = AvatarEpisodicEvent.changeset(%AvatarEpisodicEvent{}, attrs)
      assert changeset.valid?
    end

    test "rejects missing avatar_id" do
      attrs = %{"session_id" => "session-abc", "event_type" => :utterance}

      changeset = AvatarEpisodicEvent.changeset(%AvatarEpisodicEvent{}, attrs)
      refute changeset.valid?
    end

    test "rejects missing session_id" do
      attrs = %{"avatar_id" => 1, "event_type" => :utterance}

      changeset = AvatarEpisodicEvent.changeset(%AvatarEpisodicEvent{}, attrs)
      refute changeset.valid?
    end

    test "rejects invalid event_type" do
      attrs = %{
        "avatar_id" => 1,
        "session_id" => "session-abc",
        "event_type" => :invalid_type
      }

      changeset = AvatarEpisodicEvent.changeset(%AvatarEpisodicEvent{}, attrs)
      refute changeset.valid?
    end

    test "auto-sets occurred_at when missing" do
      attrs = %{
        "avatar_id" => 1,
        "session_id" => "session-abc",
        "event_type" => :utterance
      }

      changeset = AvatarEpisodicEvent.changeset(%AvatarEpisodicEvent{}, attrs)
      assert %DateTime{} = Ecto.Changeset.get_change(changeset, :occurred_at)
    end

    test "preserves caller-supplied occurred_at" do
      ts = ~U[2026-05-22 00:00:00.000000Z]

      attrs = %{
        "avatar_id" => 1,
        "session_id" => "session-abc",
        "event_type" => :utterance,
        "occurred_at" => ts
      }

      changeset = AvatarEpisodicEvent.changeset(%AvatarEpisodicEvent{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :occurred_at) == ts
    end
  end

  describe "utterance/3" do
    test "builds utterance event struct" do
      event = AvatarEpisodicEvent.utterance(42, "session-xyz", %{"text" => "hi"})

      assert event.avatar_id == 42
      assert event.session_id == "session-xyz"
      assert event.event_type == :utterance
      assert event.payload == %{"text" => "hi"}
      assert %DateTime{} = event.occurred_at
    end
  end

  describe "persona_drift/4" do
    test "builds drift event struct" do
      event = AvatarEpisodicEvent.persona_drift(42, "session-xyz", 0.75, "page_hinkley")

      assert event.avatar_id == 42
      assert event.event_type == :persona_drift
      assert event.payload == %{"magnitude" => 0.75, "method" => "page_hinkley"}
    end
  end
end
