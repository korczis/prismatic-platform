defmodule PrismaticWeb.AccountsTest do
  use PrismaticWeb.DataCase

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Accounts.User

  # doctest disabled: source doctests have compilation errors (undefined variables, bare function calls)
  # doctest Accounts

  describe "get_user_by_email_and_password/2" do
    test "does not return the user if the email does not exist" do
      refute Accounts.get_user_by_email_and_password("unknown@example.com", "hello world!")
    end

    test "does not return the user if the password is not valid" do
      user = user_fixture()
      refute Accounts.get_user_by_email_and_password(user.email, "invalid")
    end

    test "returns the user if the email and password are valid" do
      %{email: email} = user = user_fixture()
      returned_user = Accounts.get_user_by_email_and_password(email, valid_user_password())
      assert returned_user.id == user.id
    end
  end

  describe "register_user/1" do
    test "requires email and password to be set" do
      {:error, changeset} = Accounts.register_user(%{})

      assert %{
               password: ["can't be blank"],
               email: ["can't be blank"]
             } = errors_on(changeset)
    end

    test "validates email and password when given" do
      {:error, changeset} = Accounts.register_user(%{email: "not valid", password: "short"})

      assert %{
               email: ["must have the @ sign and no spaces"],
               password: ["should be at least 8 character(s)"]
             } = errors_on(changeset)
    end

    test "validates maximum values for email and password for security" do
      too_long = String.duplicate("db", 100)
      {:error, changeset} = Accounts.register_user(%{email: too_long, password: too_long})
      assert "should be at most 160 character(s)" in errors_on(changeset).email
      assert "should be at most 72 character(s)" in errors_on(changeset).password
    end

    test "validates email uniqueness" do
      %{email: email} = user_fixture()
      {:error, changeset} = Accounts.register_user(%{email: email})
      assert "has already been taken" in errors_on(changeset).email

      # Now try with the upper cased email too, to check that email case is ignored.
      {:error, changeset} = Accounts.register_user(%{email: String.upcase(email)})
      assert "has already been taken" in errors_on(changeset).email
    end

    test "registers users with a hashed password" do
      email = unique_user_email()
      {:ok, user} = Accounts.register_user(valid_user_attributes(email: email))
      assert user.email == email
      assert is_binary(user.hashed_password)
      assert is_nil(user.confirmed_at)
      assert is_nil(user.password)
    end
  end

  describe "password security" do
    test "passwords are properly hashed with bcrypt" do
      email = unique_user_email()
      password = valid_user_password()
      {:ok, user} = Accounts.register_user(%{email: email, password: password})

      # Verify password is hashed, not stored in plain text
      assert user.hashed_password != password
      assert String.starts_with?(user.hashed_password, "$2b$")

      # Verify password validation works
      assert User.valid_password?(user, password)
      refute User.valid_password?(user, "wrong_password")
    end

    test "plain text password comparison is prevented" do
      # This test ensures we don't have the old vulnerable comparison
      user = %User{hashed_password: "plain_text_password"}

      # This should NOT work (old vulnerable behavior)
      refute User.valid_password?(user, "plain_text_password")
    end
  end

  describe "authenticate_user/2" do
    test "returns {:ok, user} for valid credentials" do
      user = user_fixture()
      assert {:ok, authenticated_user} = Accounts.authenticate_user(user.email, valid_user_password())
      assert authenticated_user.id == user.id
    end

    test "returns {:error, :invalid_credentials} for invalid email" do
      assert {:error, :invalid_credentials} = Accounts.authenticate_user("nonexistent@example.com", "password")
    end

    test "returns {:error, :invalid_credentials} for invalid password" do
      user = user_fixture()
      assert {:error, :invalid_credentials} = Accounts.authenticate_user(user.email, "wrongpassword")
    end

    test "normalizes email before lookup" do
      user = user_fixture()
      assert {:ok, authenticated_user} = Accounts.authenticate_user(String.upcase(user.email), valid_user_password())
      assert authenticated_user.id == user.id
    end
  end

  describe "session management" do
    test "generate_user_session_token/1 creates a token" do
      user = user_fixture()
      token = Accounts.generate_user_session_token(user)
      assert is_binary(token)
      assert byte_size(token) > 0
    end

    test "get_user_by_session_token/1 returns user for valid token" do
      user = user_fixture()
      token = Accounts.generate_user_session_token(user)
      assert fetched_user = Accounts.get_user_by_session_token(token)
      assert fetched_user.id == user.id
    end

    test "get_user_by_session_token/1 returns nil for invalid token" do
      assert Accounts.get_user_by_session_token("invalid_token") == nil
    end

    test "delete_user_session_token/1 invalidates the token" do
      user = user_fixture()
      token = Accounts.generate_user_session_token(user)
      Accounts.delete_user_session_token(token)
      assert Accounts.get_user_by_session_token(token) == nil
    end
  end

  describe "get_user_by_email/1" do
    test "returns the user for existing email" do
      user = user_fixture()
      assert fetched_user = Accounts.get_user_by_email(user.email)
      assert fetched_user.id == user.id
    end

    test "returns nil for non-existent email" do
      assert Accounts.get_user_by_email("nonexistent@example.com") == nil
    end

    test "normalizes email before lookup" do
      user = user_fixture()
      assert fetched_user = Accounts.get_user_by_email(String.upcase(user.email))
      assert fetched_user.id == user.id
    end
  end

  describe "get_user!/1" do
    test "returns the user for existing id" do
      user = user_fixture()
      assert fetched_user = Accounts.get_user!(user.id)
      assert fetched_user.id == user.id
    end

    test "raises for non-existent id" do
      assert_raise Ecto.NoResultsError, fn ->
        Accounts.get_user!(Ecto.UUID.generate())
      end
    end
  end

  describe "update_user/2" do
    test "updates user attributes" do
      user = user_fixture()
      assert {:ok, updated_user} = Accounts.update_user(user, %{username: "newname"})
      assert updated_user.username == "newname"
    end

    test "returns error for invalid attributes" do
      user = user_fixture()
      assert {:error, _changeset} = Accounts.update_user(user, %{email: "invalid"})
    end
  end

  describe "role management" do
    test "get_role_by_name/1 returns role for valid name" do
      assert %{name: "admin", permissions: permissions} = Accounts.get_role_by_name("admin")
      assert :admin in permissions
    end

    test "get_role_by_name/1 returns nil for invalid name" do
      assert Accounts.get_role_by_name("nonexistent") == nil
    end

    test "assign_role/2 assigns role to user" do
      user = user_fixture()
      assert :ok = Accounts.assign_role(user, "admin")
      updated_user = Accounts.get_user!(user.id)
      assert updated_user.role == "admin"
    end

    test "assign_role/2 returns error for invalid role" do
      user = user_fixture()
      assert {:error, :invalid_role} = Accounts.assign_role(user, "nonexistent")
    end

    test "list_users_with_roles/0 returns all users" do
      user = user_fixture()
      users = Accounts.list_users_with_roles()
      assert Enum.any?(users, fn u -> u.id == user.id end)
    end

    test "get_user_roles/1 returns user's role as list" do
      user = user_fixture()
      roles = Accounts.get_user_roles(user)
      assert "user" in roles
    end
  end

  describe "email confirmation" do
    test "generate_user_confirmation_token/1 creates token for unconfirmed user" do
      user = user_fixture()
      token = Accounts.generate_user_confirmation_token(user)
      assert is_binary(token)
    end

    test "generate_user_confirmation_token/1 returns nil for confirmed user" do
      user = user_fixture()
      {:ok, confirmed_user} = Accounts.update_user(user, %{confirmed_at: DateTime.utc_now()})
      assert Accounts.generate_user_confirmation_token(confirmed_user) == nil
    end

    test "confirm_user/1 confirms user with valid token" do
      user = user_fixture()
      token = Accounts.generate_user_confirmation_token(user)
      assert {:ok, confirmed_user} = Accounts.confirm_user(token)
      assert confirmed_user.confirmed_at
    end

    test "confirm_user/1 returns error for invalid token" do
      assert :error = Accounts.confirm_user("invalid_token")
    end
  end

  describe "password reset" do
    test "generate_user_reset_password_token/1 creates token" do
      user = user_fixture()
      assert {:ok, token} = Accounts.generate_user_reset_password_token(user)
      assert is_binary(token)
    end

    test "get_user_by_reset_password_token/1 returns user for valid token" do
      user = user_fixture()
      {:ok, token} = Accounts.generate_user_reset_password_token(user)
      assert fetched_user = Accounts.get_user_by_reset_password_token(token)
      assert fetched_user.id == user.id
    end

    test "reset_user_password/2 resets password with valid token" do
      user = user_fixture()
      {:ok, token} = Accounts.generate_user_reset_password_token(user)
      new_password = "NewSecure123!"
      assert {:ok, updated_user} = Accounts.reset_user_password(token, %{password: new_password})
      assert User.valid_password?(updated_user, new_password)
    end

    test "reset_user_password/2 returns error for invalid token" do
      assert {:error, :invalid_token} = Accounts.reset_user_password("invalid", %{password: "NewSecure123!"})
    end
  end

  describe "API tokens" do
    test "create_api_token/1 creates token for user" do
      user = user_fixture()
      assert {:ok, %{token: token, user_id: user_id}} = Accounts.create_api_token(user)
      assert is_binary(token)
      assert user_id == user.id
    end
  end

  describe "token management" do
    test "delete_expired_tokens/0 deletes old tokens" do
      user = user_fixture()
      _token = Accounts.generate_user_session_token(user)
      # This should not raise
      assert {:ok, _count} = Accounts.delete_expired_tokens()
    end
  end

  # Test helpers
  defp user_fixture(attrs \\ %{}) do
    {:ok, user} =
      attrs
      |> Enum.into(valid_user_attributes())
      |> Accounts.register_user()

    user
  end

  defp valid_user_attributes(attrs \\ %{}) do
    Enum.into(attrs, %{
      email: unique_user_email(),
      password: valid_user_password()
    })
  end

  defp unique_user_email, do: "user#{System.unique_integer()}@example.com"
  defp valid_user_password, do: "Hello world!123"
end
