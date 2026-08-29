defmodule Prismatic.AccountsTest do
  @moduledoc """
  Unit tests for the Accounts context.

  Tests user registration, authentication, password hashing, session tokens,
  email verification, and password reset functionality.
  """
  use Prismatic.DataCase

  doctest Prismatic.Accounts

  alias Prismatic.Accounts
  alias Prismatic.Accounts.{User, UserToken}

  describe "register_user/1" do
    @valid_attrs %{
      name: "Test User",
      email: "test@example.com",
      password: "SecurePass123!"
    }

    @invalid_attrs %{
      name: nil,
      email: "invalid",
      password: "short"
    }

    test "registers user with valid attributes" do
      assert {:ok, %User{} = user} = Accounts.register_user(@valid_attrs)
      assert user.name == "Test User"
      assert user.email == "test@example.com"
      assert user.hashed_password != nil
      assert user.confirmed_at == nil
    end

    test "hashes password on registration" do
      {:ok, user} = Accounts.register_user(@valid_attrs)
      assert user.hashed_password != @valid_attrs.password
      assert Bcrypt.verify_pass(@valid_attrs.password, user.hashed_password)
    end

    test "requires name" do
      attrs = Map.put(@valid_attrs, :name, nil)
      assert {:error, changeset} = Accounts.register_user(attrs)
      assert %{name: ["can't be blank"]} = errors_on(changeset)
    end

    test "requires email" do
      attrs = Map.put(@valid_attrs, :email, nil)
      assert {:error, changeset} = Accounts.register_user(attrs)
      assert %{email: ["can't be blank"]} = errors_on(changeset)
    end

    test "validates email format" do
      attrs = Map.put(@valid_attrs, :email, "invalid_email")
      assert {:error, changeset} = Accounts.register_user(attrs)
      assert %{email: ["must have the @ sign and no spaces"]} = errors_on(changeset)
    end

    test "requires unique email" do
      {:ok, _user} = Accounts.register_user(@valid_attrs)
      assert {:error, changeset} = Accounts.register_user(@valid_attrs)
      assert %{email: ["has already been taken"]} = errors_on(changeset)
    end

    test "requires password" do
      attrs = Map.put(@valid_attrs, :password, nil)
      assert {:error, changeset} = Accounts.register_user(attrs)
      assert %{password: ["can't be blank"]} = errors_on(changeset)
    end

    test "validates password length" do
      attrs = Map.put(@valid_attrs, :password, "short")
      assert {:error, changeset} = Accounts.register_user(attrs)
      assert %{password: ["should be at least 8 character(s)"]} = errors_on(changeset)
    end

    test "trims whitespace from email" do
      attrs = Map.put(@valid_attrs, :email, "  test@example.com  ")
      {:ok, user} = Accounts.register_user(attrs)
      assert user.email == "test@example.com"
    end

    test "downcases email" do
      attrs = Map.put(@valid_attrs, :email, "Test@EXAMPLE.com")
      {:ok, user} = Accounts.register_user(attrs)
      assert user.email == "test@example.com"
    end
  end

  describe "authenticate_user/2" do
    setup do
      {:ok, user} =
        Accounts.register_user(%{
          name: "Auth User",
          email: "auth@example.com",
          password: "SecurePass123!"
        })

      %{user: user}
    end

    test "authenticates with correct credentials", %{user: user} do
      assert {:ok, authenticated_user} =
               Accounts.authenticate_user("auth@example.com", "SecurePass123!")

      assert authenticated_user.id == user.id
      assert authenticated_user.email == user.email
    end

    test "fails with incorrect password", %{user: _user} do
      assert {:error, :invalid_credentials} =
               Accounts.authenticate_user("auth@example.com", "WrongPassword")
    end

    test "fails with non-existent email" do
      assert {:error, :invalid_credentials} =
               Accounts.authenticate_user("nonexistent@example.com", "AnyPassword")
    end

    test "fails with nil email" do
      assert {:error, :invalid_credentials} = Accounts.authenticate_user(nil, "AnyPassword")
    end

    test "fails with nil password", %{user: _user} do
      assert {:error, :invalid_credentials} = Accounts.authenticate_user("auth@example.com", nil)
    end

    test "is case-insensitive for email", %{user: user} do
      assert {:ok, authenticated_user} =
               Accounts.authenticate_user("AUTH@EXAMPLE.COM", "SecurePass123!")

      assert authenticated_user.id == user.id
    end
  end

  describe "get_user_by_email/1" do
    setup do
      {:ok, user} =
        Accounts.register_user(%{
          name: "Lookup User",
          email: "lookup@example.com",
          password: "SecurePass123!"
        })

      %{user: user}
    end

    test "finds user by email", %{user: user} do
      found_user = Accounts.get_user_by_email("lookup@example.com")
      assert found_user.id == user.id
      assert found_user.email == user.email
    end

    test "returns nil for non-existent email" do
      assert Accounts.get_user_by_email("nonexistent@example.com") == nil
    end

    test "is case-insensitive", %{user: user} do
      found_user = Accounts.get_user_by_email("LOOKUP@EXAMPLE.COM")
      assert found_user.id == user.id
    end

    test "returns nil for nil email" do
      assert Accounts.get_user_by_email(nil) == nil
    end
  end

  describe "generate_user_session_token/1" do
    setup do
      {:ok, user} =
        Accounts.register_user(%{
          name: "Token User",
          email: "token@example.com",
          password: "SecurePass123!"
        })

      %{user: user}
    end

    test "generates a session token", %{user: user} do
      token = Accounts.generate_user_session_token(user)
      assert is_binary(token)
      assert byte_size(token) == 32
    end

    test "creates token record in database", %{user: user} do
      token = Accounts.generate_user_session_token(user)

      user_token = Repo.get_by(UserToken, token: token)
      assert user_token != nil
      assert user_token.user_id == user.id
      assert user_token.context == "session"
    end

    test "generates unique tokens", %{user: user} do
      token1 = Accounts.generate_user_session_token(user)
      token2 = Accounts.generate_user_session_token(user)

      assert token1 != token2
    end
  end

  describe "get_user_by_session_token/1" do
    setup do
      {:ok, user} =
        Accounts.register_user(%{
          name: "Session User",
          email: "session@example.com",
          password: "SecurePass123!"
        })

      token = Accounts.generate_user_session_token(user)
      %{user: user, token: token}
    end

    test "returns user for valid token", %{user: user, token: token} do
      found_user = Accounts.get_user_by_session_token(token)
      assert found_user.id == user.id
      assert found_user.email == user.email
    end

    test "returns nil for invalid token" do
      invalid_token = :crypto.strong_rand_bytes(32)
      assert Accounts.get_user_by_session_token(invalid_token) == nil
    end

    test "returns nil for nil token" do
      assert Accounts.get_user_by_session_token(nil) == nil
    end

    test "returns nil for expired token", %{user: user} do
      # Create an expired token (more than 60 days old)
      token = :crypto.strong_rand_bytes(32)
      expired_at = DateTime.utc_now() |> DateTime.add(-61, :day)

      %UserToken{}
      |> UserToken.changeset(%{
        user_id: user.id,
        token: token,
        context: "session",
        inserted_at: expired_at
      })
      |> Repo.insert!()

      assert Accounts.get_user_by_session_token(token) == nil
    end
  end

  describe "delete_user_session_token/1" do
    setup do
      {:ok, user} =
        Accounts.register_user(%{
          name: "Delete Token User",
          email: "deletetoken@example.com",
          password: "SecurePass123!"
        })

      token = Accounts.generate_user_session_token(user)
      %{user: user, token: token}
    end

    test "deletes the session token", %{token: token} do
      assert :ok = Accounts.delete_user_session_token(token)

      user_token = Repo.get_by(UserToken, token: token)
      assert user_token == nil
    end

    test "returns :ok for non-existent token" do
      invalid_token = :crypto.strong_rand_bytes(32)
      assert :ok = Accounts.delete_user_session_token(invalid_token)
    end

    test "returns :ok for nil token" do
      assert :ok = Accounts.delete_user_session_token(nil)
    end
  end

  describe "change_user_registration/1" do
    test "returns changeset for new user" do
      changeset = Accounts.change_user_registration(%User{})
      assert %Ecto.Changeset{} = changeset
      assert changeset.data == %User{}
    end

    test "returns changeset with changes" do
      changeset =
        Accounts.change_user_registration(%User{}, %{
          name: "Test",
          email: "test@example.com"
        })

      assert changeset.changes.name == "Test"
      assert changeset.changes.email == "test@example.com"
    end
  end

  describe "deliver_user_confirmation_instructions/2" do
    setup do
      {:ok, user} =
        Accounts.register_user(%{
          name: "Confirmation User",
          email: "confirmation@example.com",
          password: "SecurePass123!"
        })

      %{user: user}
    end

    test "generates confirmation token and sends email", %{user: user} do
      url_fun = fn token -> "http://example.com/confirm/#{token}" end

      assert {:ok, _email} = Accounts.deliver_user_confirmation_instructions(user, url_fun)

      # Verify token was created
      token = Repo.get_by(UserToken, user_id: user.id, context: "confirm")
      assert token != nil
    end

    test "creates token with confirm context", %{user: user} do
      url_fun = fn token -> "http://example.com/confirm/#{token}" end

      {:ok, _email} = Accounts.deliver_user_confirmation_instructions(user, url_fun)

      token = Repo.get_by(UserToken, user_id: user.id, context: "confirm")
      assert token.context == "confirm"
    end
  end

  describe "update_user/2" do
    setup do
      {:ok, user} =
        Accounts.register_user(%{
          name: "Update User",
          email: "update@example.com",
          password: "SecurePass123!"
        })

      %{user: user}
    end

    test "updates user attributes", %{user: user} do
      {:ok, updated_user} = Accounts.update_user(user, %{name: "New Name"})
      assert updated_user.name == "New Name"
      assert updated_user.email == user.email
    end

    test "validates email format on update", %{user: user} do
      {:error, changeset} = Accounts.update_user(user, %{email: "invalid_email"})
      assert %{email: ["must have the @ sign and no spaces"]} = errors_on(changeset)
    end

    test "requires unique email on update", %{user: user} do
      {:ok, _other_user} =
        Accounts.register_user(%{
          name: "Other User",
          email: "other@example.com",
          password: "SecurePass123!"
        })

      {:error, changeset} = Accounts.update_user(user, %{email: "other@example.com"})
      assert %{email: ["has already been taken"]} = errors_on(changeset)
    end
  end
end
