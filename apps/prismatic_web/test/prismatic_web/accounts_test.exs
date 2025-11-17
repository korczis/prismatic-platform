defmodule PrismaticWeb.AccountsTest do
  doctest PrismaticWeb.Accounts

  use PrismaticWeb.DataCase

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Accounts.User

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
      assert {:ok, returned_user} = Accounts.get_user_by_email_and_password(email, valid_user_password())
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
      {:error, changeset} = Accounts.register_user(%{email: "not valid", password: "not valid"})

      assert %{
               email: ["must have the @ sign and no spaces"],
               password: ["should be at least 12 character(s)"]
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
