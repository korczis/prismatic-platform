defmodule PrismaticSocialCore.Schema.RelationshipTest do
  @moduledoc """
  Unit tests for PrismaticSocialCore.Schema.Relationship.
  """
  use ExUnit.Case, async: true
  alias PrismaticSocialCore.Schema.Relationship

  describe "changeset/2" do
    test "validates required fields" do
      changeset = Relationship.changeset(%Relationship{}, %{})
      refute changeset.valid?

      errors = Keyword.keys(changeset.errors)
      assert :source_profile_id in errors
      assert :target_profile_id in errors
      assert :relationship_type in errors
      assert :platform in errors
    end

    test "accepts valid attributes" do
      attrs = %{
        source_profile_id: Ecto.UUID.generate(),
        target_profile_id: Ecto.UUID.generate(),
        relationship_type: "follows",
        platform: "facebook"
      }

      changeset = Relationship.changeset(%Relationship{}, attrs)
      assert changeset.valid?
    end

    test "validates relationship types" do
      attrs = %{
        source_profile_id: Ecto.UUID.generate(),
        target_profile_id: Ecto.UUID.generate(),
        relationship_type: "invalid_type",
        platform: "facebook"
      }

      changeset = Relationship.changeset(%Relationship{}, attrs)
      refute changeset.valid?

      assert {"must be one of: follows, friend, connection, subscriber, member, blocked", _} =
               changeset.errors[:relationship_type]
    end

    test "validates platforms" do
      attrs = %{
        source_profile_id: Ecto.UUID.generate(),
        target_profile_id: Ecto.UUID.generate(),
        relationship_type: "follows",
        platform: "invalid_platform"
      }

      changeset = Relationship.changeset(%Relationship{}, attrs)
      refute changeset.valid?

      assert {"must be one of: facebook, linkedin, twitter, instagram, tiktok, youtube, github",
              _} =
               changeset.errors[:platform]
    end

    test "validates different source and target profiles" do
      profile_id = Ecto.UUID.generate()

      attrs = %{
        source_profile_id: profile_id,
        target_profile_id: profile_id,
        relationship_type: "follows",
        platform: "facebook"
      }

      changeset = Relationship.changeset(%Relationship{}, attrs)
      refute changeset.valid?
      assert {"cannot create relationship with self", _} = changeset.errors[:target_profile_id]
    end
  end

  describe "touch_last_seen/1" do
    test "sets last_seen_at to current time" do
      relationship = %Relationship{
        source_profile_id: Ecto.UUID.generate(),
        target_profile_id: Ecto.UUID.generate(),
        relationship_type: "follows",
        platform: "facebook"
      }

      changeset = Relationship.touch_last_seen(relationship)
      assert changeset.changes[:last_seen_at]
      assert changeset.changes[:first_seen_at]
    end

    test "preserves first_seen_at if already set" do
      first_seen = ~U[2024-01-01 00:00:00Z]

      relationship = %Relationship{
        source_profile_id: Ecto.UUID.generate(),
        target_profile_id: Ecto.UUID.generate(),
        relationship_type: "follows",
        platform: "facebook",
        first_seen_at: first_seen
      }

      changeset = Relationship.touch_last_seen(relationship)
      assert changeset.changes[:last_seen_at]
      refute Map.has_key?(changeset.changes, :first_seen_at)
    end
  end
end
