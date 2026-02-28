defmodule PrismaticSocialCore.Schema.PostTest do
  @moduledoc """
  Unit tests for PrismaticSocialCore.Schema.Post.
  """
  use ExUnit.Case, async: true
  doctest PrismaticSocialCore.Schema.Post

  alias PrismaticSocialCore.Schema.Post

  describe "changeset/2" do
    test "validates required fields" do
      changeset = Post.changeset(%Post{}, %{})
      refute changeset.valid?

      errors = Keyword.keys(changeset.errors)
      assert :platform in errors
      assert :platform_id in errors
    end

    test "accepts valid attributes" do
      attrs = %{
        platform: "facebook",
        platform_id: "post_123",
        content: "Hello world!"
      }

      changeset = Post.changeset(%Post{}, attrs)
      assert changeset.valid?
    end

    test "validates platform inclusion" do
      attrs = %{
        platform: "invalid_platform",
        platform_id: "post_123"
      }

      changeset = Post.changeset(%Post{}, attrs)
      refute changeset.valid?

      assert {"must be one of: facebook, linkedin, twitter, instagram, tiktok, youtube, github",
              _} =
               changeset.errors[:platform]
    end

    test "accepts all valid platforms" do
      for platform <- ~w(facebook linkedin twitter instagram tiktok youtube github) do
        attrs = %{platform: platform, platform_id: "post_#{platform}"}
        changeset = Post.changeset(%Post{}, attrs)
        assert changeset.valid?, "Expected #{platform} to be valid"
      end
    end

    test "casts optional fields" do
      attrs = %{
        platform: "twitter",
        platform_id: "post_456",
        post_type: "tweet",
        content: "Test post",
        media_urls: ["https://example.com/img.png"],
        link_url: "https://example.com",
        hashtags: ["elixir", "otp"],
        mentions: ["@user1"],
        like_count: 10,
        comment_count: 5,
        share_count: 3,
        view_count: 100,
        metadata: %{"source" => "api"}
      }

      changeset = Post.changeset(%Post{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :content) == "Test post"
      assert Ecto.Changeset.get_change(changeset, :hashtags) == ["elixir", "otp"]
    end

    test "auto-sets captured_at when not provided" do
      attrs = %{platform: "facebook", platform_id: "post_789"}
      changeset = Post.changeset(%Post{}, attrs)
      assert Ecto.Changeset.get_change(changeset, :captured_at)
    end

    test "preserves captured_at when provided" do
      captured = ~U[2025-06-01 12:00:00.000000Z]
      attrs = %{platform: "facebook", platform_id: "post_789", captured_at: captured}
      changeset = Post.changeset(%Post{}, attrs)
      assert Ecto.Changeset.get_change(changeset, :captured_at) == captured
    end

    test "calculates engagement score when all metrics present" do
      attrs = %{
        platform: "facebook",
        platform_id: "post_eng",
        like_count: 10,
        comment_count: 5,
        share_count: 3
      }

      changeset = Post.changeset(%Post{}, attrs)
      assert changeset.valid?
      # likes * 1.0 + comments * 2.0 + shares * 3.0 = 10 + 10 + 9 = 29.0
      assert Ecto.Changeset.get_change(changeset, :engagement_score) == 29.0
    end

    test "does not calculate engagement score when metrics are missing" do
      attrs = %{
        platform: "facebook",
        platform_id: "post_no_eng",
        like_count: 10
      }

      changeset = Post.changeset(%Post{}, attrs)
      assert changeset.valid?
      refute Ecto.Changeset.get_change(changeset, :engagement_score)
    end
  end

  describe "mark_deleted/1" do
    test "sets deleted_at timestamp" do
      post = %Post{
        platform: "facebook",
        platform_id: "post_del"
      }

      changeset = Post.mark_deleted(post)
      assert changeset.changes[:deleted_at]
    end
  end

  describe "update_engagement/2" do
    test "updates engagement metrics and recalculates score" do
      post = %Post{
        platform: "facebook",
        platform_id: "post_upd",
        like_count: 5,
        comment_count: 2,
        share_count: 1
      }

      metrics = %{like_count: 20, comment_count: 10, share_count: 5}
      changeset = Post.update_engagement(post, metrics)
      # 20 * 1.0 + 10 * 2.0 + 5 * 3.0 = 20 + 20 + 15 = 55.0
      assert Ecto.Changeset.get_change(changeset, :engagement_score) == 55.0
    end
  end

  describe "struct defaults" do
    test "has expected default values" do
      post = %Post{}
      assert post.media_urls == []
      assert post.hashtags == []
      assert post.mentions == []
      assert post.metadata == %{}
      assert post.platform == nil
    end
  end
end
