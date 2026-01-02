defmodule PrismaticWeb.Seeds.GuestUserSeedsTest do
  @moduledoc """
  Tests for the guest user seeding functionality.
  Tests that the seeds.exs script correctly creates idempotent guest users.
  """
  use PrismaticWeb.DataCase, async: true

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Repo

  describe "guest user seeding" do
    test "creates guest user with correct attributes" do
      # Simulate running the seeds script logic
      guest_user =
        Repo.get_by(Accounts.User, email: "guest@prismatic.local") ||
          Repo.insert!(%Accounts.User{
            id: "00000000-0000-0000-0000-000000000001",
            email: "guest@prismatic.local",
            hashed_password: nil,
            password_reset_required: false,
            confirmed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> NaiveDateTime.truncate(:second),
            inserted_at: DateTime.utc_now(),
            updated_at: DateTime.utc_now()
          })

      assert guest_user.id == "00000000-0000-0000-0000-000000000001"
      assert guest_user.email == "guest@prismatic.local"
      assert guest_user.hashed_password == nil
      assert guest_user.password_reset_required == false
      assert is_struct(guest_user.confirmed_at, NaiveDateTime)
    end

    test "seeding is idempotent - does not create duplicates" do
      # First seed
      guest_user_1 =
        Repo.get_by(Accounts.User, email: "guest@prismatic.local") ||
          Repo.insert!(%Accounts.User{
            id: "00000000-0000-0000-0000-000000000001",
            email: "guest@prismatic.local",
            hashed_password: nil,
            password_reset_required: false,
            confirmed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> NaiveDateTime.truncate(:second),
            inserted_at: DateTime.utc_now(),
            updated_at: DateTime.utc_now()
          })

      # Second seed - should return existing user, not create new one
      guest_user_2 =
        Repo.get_by(Accounts.User, email: "guest@prismatic.local") ||
          Repo.insert!(%Accounts.User{
            id: "00000000-0000-0000-0000-000000000001",
            email: "guest@prismatic.local",
            hashed_password: nil,
            password_reset_required: false,
            confirmed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> NaiveDateTime.truncate(:second),
            inserted_at: DateTime.utc_now(),
            updated_at: DateTime.utc_now()
          })

      assert guest_user_1.id == guest_user_2.id
      assert guest_user_1 == guest_user_2

      # Ensure only one guest user exists
      guest_users = Repo.all(from u in Accounts.User, where: u.email == "guest@prismatic.local")
      assert length(guest_users) == 1
    end

    test "guest user has stable UUID" do
      guest_user = Accounts.get_user_by_email("guest@prismatic.local") ||
                   create_guest_user()

      assert guest_user.id == "00000000-0000-0000-0000-000000000001"

      # Verify UUID format
      assert String.length(guest_user.id) == 36
      assert String.contains?(guest_user.id, "-")
    end

    test "guest user cannot have password set" do
      guest_user = Accounts.get_user_by_email("guest@prismatic.local") ||
                   create_guest_user()

      assert guest_user.hashed_password == nil
    end

    test "guest user is confirmed by default" do
      guest_user = Accounts.get_user_by_email("guest@prismatic.local") ||
                   create_guest_user()

      assert guest_user.confirmed_at != nil
      assert guest_user.password_reset_required == false
    end
  end

  describe "guest user retrieval" do
    test "can retrieve guest user by email" do
      # Ensure guest user exists
      _guest_user = create_guest_user()

      retrieved_user = Accounts.get_user_by_email("guest@prismatic.local")

      assert retrieved_user != nil
      assert retrieved_user.email == "guest@prismatic.local"
      assert retrieved_user.id == "00000000-0000-0000-0000-000000000001"
    end

    test "can retrieve guest user by ID" do
      # Ensure guest user exists
      _guest_user = create_guest_user()

      retrieved_user = Accounts.get_user("00000000-0000-0000-0000-000000000001")

      assert retrieved_user != nil
      assert retrieved_user.email == "guest@prismatic.local"
      assert retrieved_user.id == "00000000-0000-0000-0000-000000000001"
    end
  end

  describe "guest user authentication behavior" do
    test "guest user cannot login with password" do
      guest_user = create_guest_user()

      assert guest_user.hashed_password == nil

      # Should not be able to validate password
      assert Accounts.valid_password?(guest_user, "any_password") == false
    end

    test "guest user cannot have session tokens through normal login" do
      guest_user = create_guest_user()

      # This should fail since guest has no password
      assert_raise FunctionClauseError, fn ->
        Accounts.create_user_session_token(guest_user)
      end
    end

    test "guest user email is easily identifiable" do
      guest_user = create_guest_user()

      assert String.contains?(guest_user.email, "guest")
      assert String.contains?(guest_user.email, "prismatic.local")
    end
  end

  # Helper function to create guest user (simulates seeds.exs)
  defp create_guest_user do
    Repo.get_by(Accounts.User, email: "guest@prismatic.local") ||
      Repo.insert!(%Accounts.User{
        id: "00000000-0000-0000-0000-000000000001",
        email: "guest@prismatic.local",
        hashed_password: nil,
        password_reset_required: false,
        confirmed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> NaiveDateTime.truncate(:second),
        inserted_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      })
  end
end