defmodule Sparkline.Accounts.PostgresUserRepositoryTest do
  use Sparkline.DataCase, async: true

  alias Sparkline.Accounts.PostgresUserRepository
  alias Sparkline.Auth.User, as: UserSchema

  describe "get/1" do
    test "returns user when exists" do
      user = insert(:user)
      assert {:ok, fetched} = PostgresUserRepository.get(user.id)
      assert fetched.id == user.id
      assert fetched.email == user.email
    end

    test "returns error when user not found" do
      assert {:error, :not_found} = PostgresUserRepository.get(Ecto.UUID.generate())
    end

    test "meets performance target (<5ms)" do
      user = insert(:user)

      {time, _result} =
        :timer.tc(fn ->
          PostgresUserRepository.get(user.id)
        end)

      assert time < 5000, "Query took #{time}μs, expected <5000μs (5ms)"
    end
  end

  describe "get_by_email/1" do
    test "returns user when email exists" do
      user = insert(:user, email: "test@example.com")
      assert {:ok, fetched} = PostgresUserRepository.get_by_email("test@example.com")
      assert fetched.id == user.id
    end

    test "is case-insensitive" do
      user = insert(:user, email: "Test@Example.com")
      assert {:ok, fetched} = PostgresUserRepository.get_by_email("test@example.com")
      assert fetched.id == user.id
    end

    test "returns error when email not found" do
      assert {:error, :not_found} = PostgresUserRepository.get_by_email("nonexistent@example.com")
    end
  end

  describe "create/1" do
    test "creates user with valid attributes" do
      attrs = %{
        email: "new@example.com",
        password: "SuperSecret123!"
      }

      assert {:ok, user} = PostgresUserRepository.create(attrs)
      assert user.email == "new@example.com"
      assert user.status == :pending
      refute is_nil(user.id)
    end

    test "returns error for invalid attributes" do
      attrs = %{email: "invalid"}
      assert {:error, changeset} = PostgresUserRepository.create(attrs)
      assert changeset.errors[:password] != nil
    end

    test "meets performance target (<10ms)" do
      attrs = %{
        email: "perf@example.com",
        password: "SuperSecret123!"
      }

      {time, _result} =
        :timer.tc(fn ->
          PostgresUserRepository.create(attrs)
        end)

      assert time < 10000, "Query took #{time}μs, expected <10000μs (10ms)"
    end
  end

  describe "update/2" do
    test "updates user attributes" do
      user = insert(:user, email: "old@example.com")

      assert {:ok, updated} = PostgresUserRepository.update(user.id, %{email: "new@example.com"})
      assert updated.email == "new@example.com"
    end

    test "returns error when user not found" do
      assert {:error, :not_found} =
               PostgresUserRepository.update(Ecto.UUID.generate(), %{email: "test@example.com"})
    end
  end

  describe "delete/1" do
    test "soft deletes user by setting locked_at" do
      user = insert(:user)

      assert {:ok, deleted} = PostgresUserRepository.delete(user.id)
      assert deleted.status == :suspended
    end

    test "returns error when user not found" do
      assert {:error, :not_found} = PostgresUserRepository.delete(Ecto.UUID.generate())
    end
  end

  describe "list/1" do
    setup do
      users = for i <- 1..5, do: insert(:user, email: "user#{i}@example.com")
      {:ok, users: users}
    end

    test "returns all users with no filters", %{users: users} do
      assert {:ok, fetched} = PostgresUserRepository.list()
      assert length(fetched) >= length(users)
    end

    test "applies limit option" do
      assert {:ok, fetched} = PostgresUserRepository.list(limit: 2)
      assert length(fetched) == 2
    end

    test "applies offset option" do
      assert {:ok, page1} = PostgresUserRepository.list(limit: 2, offset: 0)
      assert {:ok, page2} = PostgresUserRepository.list(limit: 2, offset: 2)

      page1_ids = Enum.map(page1, & &1.id)
      page2_ids = Enum.map(page2, & &1.id)

      assert Enum.empty?(page1_ids -- (page1_ids -- page2_ids))
    end

    test "filters by status" do
      active_user = insert(:user, confirmed_at: DateTime.utc_now())
      _locked_user = insert(:user, locked_at: DateTime.utc_now())

      assert {:ok, active_users} = PostgresUserRepository.list(status: :active)
      assert Enum.any?(active_users, &(&1.id == active_user.id))
    end

    test "meets performance target (<10ms for 100 records)" do
      # Insert more users to test with ~100 records
      for i <- 1..95, do: insert(:user, email: "bulk#{i}@example.com")

      {time, _result} =
        :timer.tc(fn ->
          PostgresUserRepository.list(limit: 100)
        end)

      assert time < 10000, "Query took #{time}μs, expected <10000μs (10ms)"
    end
  end

  # Helper function to insert test users
  defp insert(:user, attrs \\ %{}) do
    defaults = %{
      email: "user_#{System.unique_integer([:positive])}@example.com",
      hashed_password: Argon2.hash_pwd_salt("password123")
    }

    {:ok, user} =
      %UserSchema{}
      |> Ecto.Changeset.cast(Map.merge(defaults, attrs), [
        :email,
        :hashed_password,
        :confirmed_at,
        :locked_at
      ])
      |> Ecto.Changeset.validate_required([:email, :hashed_password])
      |> Repo.insert()

    user
  end
end
