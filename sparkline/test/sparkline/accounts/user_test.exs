defmodule Sparkline.Accounts.UserTest do
  use ExUnit.Case, async: true

  alias Sparkline.Accounts.User

  describe "User struct" do
    test "creates a new user with default values" do
      user = User.new()

      assert user.id == nil
      assert user.email == nil
      assert user.name == nil
      assert user.status == :pending
      assert user.metadata == %{}
      assert user.created_at == nil
      assert user.updated_at == nil
    end

    test "creates a new user with provided attributes" do
      attrs = %{
        id: "user_123",
        email: "test@example.com",
        name: "Test User",
        status: :active
      }

      user = User.new(attrs)

      assert user.id == "user_123"
      assert user.email == "test@example.com"
      assert user.name == "Test User"
      assert user.status == :active
    end

    test "active?/1 returns true for active users" do
      active_user = %User{status: :active}
      assert User.active?(active_user) == true

      pending_user = %User{status: :pending}
      assert User.active?(pending_user) == false

      suspended_user = %User{status: :suspended}
      assert User.active?(suspended_user) == false
    end

    test "can_act?/1 returns true for active and pending users" do
      active_user = %User{status: :active}
      assert User.can_act?(active_user) == true

      pending_user = %User{status: :pending}
      assert User.can_act?(pending_user) == true

      suspended_user = %User{status: :suspended}
      assert User.can_act?(suspended_user) == false

      deleted_user = %User{status: :deleted}
      assert User.can_act?(deleted_user) == false
    end

    test "user struct has no dependencies on other domains" do
      # Verify the struct can be created without any external dependencies
      user = %User{
        id: "test",
        email: "test@example.com",
        name: "Test",
        status: :active,
        metadata: %{"key" => "value"},
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      assert is_struct(user)
      assert user.__struct__ == User
    end
  end

  describe "status values" do
    test "all valid status values are accepted" do
      statuses = [:pending, :active, :suspended, :deleted]

      for status <- statuses do
        user = %User{status: status}
        assert user.status == status
      end
    end
  end

  describe "metadata field" do
    test "metadata field accepts arbitrary map data" do
      user = %User{
        metadata: %{
          "preferences" => %{"theme" => "dark"},
          "custom_field" => "value",
          "tags" => ["premium", "beta"]
        }
      }

      assert is_map(user.metadata)
      assert user.metadata["preferences"]["theme"] == "dark"
      assert user.metadata["tags"] == ["premium", "beta"]
    end
  end
end
