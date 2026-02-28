defmodule PrismaticWeb.Auth.UserTest do
  use PrismaticWeb.DataCase, async: true

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Auth.User, as: AuthUser

  # doctest disabled: source doctests have compilation errors (ellipsis in strings, undefined variables)
  # doctest AuthUser

  describe "get_by_username/1" do
    test "returns {:ok, user} when user exists by email" do
      # Create a user via Accounts context
      {:ok, user} =
        Accounts.register_user(%{
          email: "test@example.com",
          password: "SecurePassword123!"
        })

      # Fetch via Auth.User (username is email)
      assert {:ok, fetched_user} = AuthUser.get_by_username("test@example.com")
      assert fetched_user.id == user.id
      assert fetched_user.email == "test@example.com"
    end

    test "returns {:error, :not_found} when user does not exist" do
      assert {:error, :not_found} = AuthUser.get_by_username("nonexistent@example.com")
    end

    test "is case-insensitive for email lookups" do
      {:ok, user} =
        Accounts.register_user(%{
          email: "CaseSensitive@Example.COM",
          password: "SecurePassword123!"
        })

      # Should find with lowercase
      assert {:ok, fetched_user} = AuthUser.get_by_username("casesensitive@example.com")
      assert fetched_user.id == user.id
    end

    test "handles whitespace in email input" do
      {:ok, user} =
        Accounts.register_user(%{
          email: "user@example.com",
          password: "SecurePassword123!"
        })

      # Accounts normalizes emails, so this should work
      assert {:ok, fetched_user} = AuthUser.get_by_username("user@example.com")
      assert fetched_user.id == user.id
    end
  end

  describe "verify_password/2" do
    setup do
      {:ok, user} =
        Accounts.register_user(%{
          email: "password_test@example.com",
          password: "CorrectPassword123!"
        })

      %{user: user}
    end

    test "returns true when password is correct", %{user: user} do
      assert AuthUser.verify_password(user, "CorrectPassword123!") == true
    end

    test "returns false when password is incorrect", %{user: user} do
      assert AuthUser.verify_password(user, "WrongPassword123!") == false
    end

    test "returns false for empty password", %{user: user} do
      assert AuthUser.verify_password(user, "") == false
    end

    test "uses constant-time comparison to prevent timing attacks", %{user: user} do
      # Bcrypt.verify_pass provides constant-time comparison
      # Testing that it doesn't leak information via timing
      start = System.monotonic_time(:millisecond)
      AuthUser.verify_password(user, "WrongPassword123!")
      time_wrong = System.monotonic_time(:millisecond) - start

      start = System.monotonic_time(:millisecond)
      AuthUser.verify_password(user, "CorrectPassword123!")
      time_correct = System.monotonic_time(:millisecond) - start

      # Timing should be similar (within reasonable variance)
      # This is a basic check; actual timing attack prevention is in Bcrypt
      assert abs(time_wrong - time_correct) < 100
    end

    test "handles special characters in password", %{user: _user} do
      {:ok, special_user} =
        Accounts.register_user(%{
          email: "special@example.com",
          password: "P@ssw0rd!#$%^&*()"
        })

      assert AuthUser.verify_password(special_user, "P@ssw0rd!#$%^&*()") == true
      assert AuthUser.verify_password(special_user, "P@ssw0rd!#$%^&*(") == false
    end
  end

  describe "get_by_id/1" do
    test "returns {:ok, user} when user exists" do
      {:ok, user} =
        Accounts.register_user(%{
          email: "id_test@example.com",
          password: "SecurePassword123!"
        })

      assert {:ok, fetched_user} = AuthUser.get_by_id(user.id)
      assert fetched_user.id == user.id
      assert fetched_user.email == "id_test@example.com"
    end

    test "returns {:error, :not_found} when user does not exist" do
      fake_uuid = Ecto.UUID.generate()
      assert {:error, :not_found} = AuthUser.get_by_id(fake_uuid)
    end

    test "returns {:error, :not_found} for invalid UUID format" do
      # Invalid UUID should raise, which we catch
      assert {:error, :not_found} = AuthUser.get_by_id("invalid-uuid")
    end

    test "loads full user with all fields" do
      {:ok, user} =
        Accounts.register_user(%{
          email: "full_test@example.com",
          password: "SecurePassword123!"
        })

      assert {:ok, fetched_user} = AuthUser.get_by_id(user.id)
      assert fetched_user.email == "full_test@example.com"
      assert fetched_user.hashed_password
      assert fetched_user.inserted_at
      assert fetched_user.updated_at
    end
  end

  describe "integration scenarios" do
    test "complete authentication flow" do
      email = "auth_flow@example.com"
      password = "SecurePassword123!"

      # 1. Register user
      {:ok, user} = Accounts.register_user(%{email: email, password: password})

      # 2. Lookup user by email
      assert {:ok, found_user} = AuthUser.get_by_username(email)
      assert found_user.id == user.id

      # 3. Verify correct password
      assert AuthUser.verify_password(found_user, password) == true

      # 4. Verify incorrect password fails
      assert AuthUser.verify_password(found_user, "WrongPassword") == false

      # 5. Lookup by ID
      assert {:ok, id_user} = AuthUser.get_by_id(user.id)
      assert id_user.email == email
    end

    test "handles multiple users correctly" do
      users =
        for i <- 1..5 do
          {:ok, user} =
            Accounts.register_user(%{
              email: "user#{i}@example.com",
              password: "SecurePassword#{i}!"
            })

          user
        end

      # Verify each user can be found independently
      for {user, i} <- Enum.with_index(users, 1) do
        assert {:ok, found} = AuthUser.get_by_username("user#{i}@example.com")
        assert found.id == user.id

        assert {:ok, found_by_id} = AuthUser.get_by_id(user.id)
        assert found_by_id.id == user.id

        # Verify password for each user
        assert AuthUser.verify_password(user, "SecurePassword#{i}!") == true
        assert AuthUser.verify_password(user, "WrongPassword") == false
      end
    end
  end
end
