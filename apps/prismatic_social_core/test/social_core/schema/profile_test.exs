defmodule PrismaticSocialCore.Schema.ProfileTest do
  @moduledoc """
  Unit tests for PrismaticSocialCore.Schema.Profile.
  """
  use ExUnit.Case, async: true
  doctest PrismaticSocialCore.Schema.Profile

  alias PrismaticSocialCore.Schema.Profile

  describe "changeset/2" do
    test "validates required fields" do
      changeset = Profile.changeset(%Profile{}, %{})
      refute changeset.valid?

      errors = Keyword.keys(changeset.errors)
      assert :platform in errors
      assert :platform_id in errors
    end

    test "accepts valid attributes" do
      attrs = %{
        platform: "facebook",
        platform_id: "123456789",
        username: "john.doe",
        display_name: "John Doe"
      }

      changeset = Profile.changeset(%Profile{}, attrs)
      assert changeset.valid?
    end

    test "validates platform inclusion" do
      attrs = %{
        platform: "invalid_platform",
        platform_id: "123"
      }

      changeset = Profile.changeset(%Profile{}, attrs)
      refute changeset.valid?

      assert {"must be one of: facebook, linkedin, twitter, instagram, tiktok, youtube, github",
              _} =
               changeset.errors[:platform]
    end

    test "accepts all valid platforms" do
      for platform <- ~w(facebook linkedin twitter instagram tiktok youtube github) do
        attrs = %{platform: platform, platform_id: "id_#{platform}"}
        changeset = Profile.changeset(%Profile{}, attrs)
        assert changeset.valid?, "Expected #{platform} to be valid"
      end
    end

    test "casts optional fields" do
      attrs = %{
        platform: "twitter",
        platform_id: "987",
        username: "jdoe",
        display_name: "Jane Doe",
        bio: "A bio",
        avatar_url: "https://example.com/avatar.png",
        cover_url: "https://example.com/cover.png",
        location: "Prague, CZ",
        website: "https://example.com",
        verified: true,
        follower_count: 1000,
        following_count: 500,
        post_count: 250,
        metadata: %{"key" => "value"}
      }

      changeset = Profile.changeset(%Profile{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :username) == "jdoe"
      assert Ecto.Changeset.get_change(changeset, :bio) == "A bio"
      assert Ecto.Changeset.get_change(changeset, :verified) == true
      assert Ecto.Changeset.get_change(changeset, :follower_count) == 1000
    end
  end

  describe "touch_last_seen/1" do
    test "sets last_seen_at to current time" do
      profile = %Profile{
        platform: "facebook",
        platform_id: "123"
      }

      changeset = Profile.touch_last_seen(profile)
      assert changeset.changes[:last_seen_at]
      assert changeset.changes[:first_seen_at]
    end

    test "preserves first_seen_at if already set" do
      first_seen = ~U[2024-01-01 00:00:00Z]

      profile = %Profile{
        platform: "facebook",
        platform_id: "123",
        first_seen_at: first_seen
      }

      changeset = Profile.touch_last_seen(profile)
      assert changeset.changes[:last_seen_at]
      refute Map.has_key?(changeset.changes, :first_seen_at)
    end
  end

  describe "struct defaults" do
    test "has expected default values" do
      profile = %Profile{}
      assert profile.verified == false
      assert profile.metadata == %{}
      assert profile.platform == nil
      assert profile.platform_id == nil
    end
  end
end
