defmodule Sparkline.Billing.WelcomeCreditsTest do
  use Sparkline.DataCase, async: true

  import Ecto.Query
  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures

  alias Sparkline.Billing.WelcomeCredits
  alias Sparkline.Billing.CreditLedgerRepository
  alias Sparkline.Billing.Schemas.CreditTransaction
  alias Sparkline.Repo

  describe "allocate_welcome_credits/2" do
    setup do
      user = user_fixture()
      workspace = workspace_fixture(user)
      {:ok, user: user, workspace: workspace}
    end

    test "allocates 200 cents by default", %{workspace: workspace, user: user} do
      assert {:ok, balance} = WelcomeCredits.allocate_welcome_credits(workspace.id, user.id)
      assert Decimal.equal?(balance, Decimal.new(200))

      # Verify transaction was created
      transaction = Repo.get_by(CreditTransaction, reference_id: "welcome_bonus_#{user.id}")
      assert transaction
      assert transaction.transaction_type == "credit"
      assert Decimal.equal?(transaction.amount, Decimal.new(200))
      assert transaction.description == "Welcome bonus - $2.00 free analysis credits"
      assert transaction.reference_type == "purchase"
      assert transaction.reference_id == "welcome_bonus_#{user.id}"
      assert transaction.idempotency_key == "welcome_bonus_#{user.id}"
      assert transaction.metadata["user_id"] == user.id
      assert transaction.metadata["allocation_type"] == "welcome_bonus"
    end

    test "prevents duplicate allocations via idempotency", %{workspace: workspace, user: user} do
      # First allocation succeeds
      assert {:ok, balance1} = WelcomeCredits.allocate_welcome_credits(workspace.id, user.id)
      assert Decimal.equal?(balance1, Decimal.new(200))

      # Second allocation should detect duplicate and not create a new record
      # Note: Due to PostgreSQL transaction behavior, the error returned might be
      # a changeset error rather than :already_allocated in some cases
      result = WelcomeCredits.allocate_welcome_credits(workspace.id, user.id)
      assert match?({:error, _}, result)

      # Most importantly: verify only one transaction exists (idempotency protection worked)
      reference_id = "welcome_bonus_#{user.id}"
      transactions = Repo.all(from t in CreditTransaction, where: t.reference_id == ^reference_id)
      assert length(transactions) == 1
    end

    test "handles concurrent allocations safely", %{workspace: workspace, user: user} do
      # Run 5 concurrent allocation attempts
      tasks =
        1..5
        |> Enum.map(fn _ ->
          Task.async(fn ->
            WelcomeCredits.allocate_welcome_credits(workspace.id, user.id)
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # Exactly one should succeed, others should return errors
      successes = Enum.count(results, fn result -> match?({:ok, _}, result) end)
      errors = Enum.count(results, fn result -> match?({:error, _}, result) end)

      assert successes == 1
      assert errors == 4

      # Most importantly: verify only one transaction exists (database-level idempotency)
      reference_id = "welcome_bonus_#{user.id}"
      transactions = Repo.all(from t in CreditTransaction, where: t.reference_id == ^reference_id)
      assert length(transactions) == 1
    end

    test "respects configurable amount via application config" do
      # Set custom amount via application config
      old_config = Application.get_env(:sparkline, WelcomeCredits, [])
      Application.put_env(:sparkline, WelcomeCredits, enabled: true, amount_cents: 500)

      try do
        user = user_fixture()
        workspace = workspace_fixture(user)

        assert {:ok, balance} = WelcomeCredits.allocate_welcome_credits(workspace.id, user.id)
        assert Decimal.equal?(balance, Decimal.new(500))

        transaction = Repo.get_by(CreditTransaction, reference_id: "welcome_bonus_#{user.id}")
        assert Decimal.equal?(transaction.amount, Decimal.new(500))
        assert transaction.description == "Welcome bonus - $5.00 free analysis credits"
      after
        Application.put_env(:sparkline, WelcomeCredits, old_config)
      end
    end

    test "respects configurable amount via environment variable" do
      # Set environment variable
      System.put_env("WELCOME_CREDITS_AMOUNT", "300")

      try do
        user = user_fixture()
        workspace = workspace_fixture(user)

        assert {:ok, balance} = WelcomeCredits.allocate_welcome_credits(workspace.id, user.id)
        assert Decimal.equal?(balance, Decimal.new(300))

        transaction = Repo.get_by(CreditTransaction, reference_id: "welcome_bonus_#{user.id}")
        assert Decimal.equal?(transaction.amount, Decimal.new(300))
        assert transaction.description == "Welcome bonus - $3.00 free analysis credits"
      after
        System.delete_env("WELCOME_CREDITS_AMOUNT")
      end
    end

    test "returns :disabled when feature is disabled via config" do
      # Disable via application config
      old_config = Application.get_env(:sparkline, WelcomeCredits, [])
      Application.put_env(:sparkline, WelcomeCredits, enabled: false, amount_cents: 200)

      try do
        user = user_fixture()
        workspace = workspace_fixture(user)

        assert {:ok, :disabled} = WelcomeCredits.allocate_welcome_credits(workspace.id, user.id)

        # Verify no transaction was created
        refute Repo.get_by(CreditTransaction, reference_id: "welcome_bonus_#{user.id}")
      after
        Application.put_env(:sparkline, WelcomeCredits, old_config)
      end
    end

    test "returns :disabled when feature is disabled via environment variable" do
      # Disable via environment variable
      System.put_env("WELCOME_CREDITS_ENABLED", "false")

      try do
        user = user_fixture()
        workspace = workspace_fixture(user)

        assert {:ok, :disabled} = WelcomeCredits.allocate_welcome_credits(workspace.id, user.id)

        # Verify no transaction was created
        refute Repo.get_by(CreditTransaction, reference_id: "welcome_bonus_#{user.id}")
      after
        System.delete_env("WELCOME_CREDITS_ENABLED")
      end
    end

    test "handles database errors gracefully", %{workspace: workspace, user: user} do
      # Create an invalid workspace_id to trigger foreign key constraint
      invalid_workspace_id = Ecto.UUID.generate()

      assert {:error, %Ecto.Changeset{}} = WelcomeCredits.allocate_welcome_credits(invalid_workspace_id, user.id)
    end
  end

  describe "already_allocated?/1" do
    test "returns false when no allocation exists" do
      user = user_fixture()
      refute WelcomeCredits.already_allocated?(user.id)
    end

    test "returns true when allocation exists" do
      user = user_fixture()
      workspace = workspace_fixture(user)

      # Allocate welcome credits
      assert {:ok, _balance} = WelcomeCredits.allocate_welcome_credits(workspace.id, user.id)

      # Check if already allocated
      assert WelcomeCredits.already_allocated?(user.id)
    end
  end

  describe "welcome_amount/0" do
    test "returns default amount when no config is set" do
      assert Decimal.equal?(WelcomeCredits.welcome_amount(), Decimal.new(200))
    end

    test "returns configured amount from application config" do
      old_config = Application.get_env(:sparkline, WelcomeCredits, [])
      Application.put_env(:sparkline, WelcomeCredits, amount_cents: 750)

      try do
        assert Decimal.equal?(WelcomeCredits.welcome_amount(), Decimal.new(750))
      after
        Application.put_env(:sparkline, WelcomeCredits, old_config)
      end
    end

    test "returns amount from environment variable with priority over config" do
      old_config = Application.get_env(:sparkline, WelcomeCredits, [])
      Application.put_env(:sparkline, WelcomeCredits, amount_cents: 500)
      System.put_env("WELCOME_CREDITS_AMOUNT", "1000")

      try do
        assert Decimal.equal?(WelcomeCredits.welcome_amount(), Decimal.new(1000))
      after
        Application.put_env(:sparkline, WelcomeCredits, old_config)
        System.delete_env("WELCOME_CREDITS_AMOUNT")
      end
    end

    test "falls back to default when environment variable is invalid" do
      System.put_env("WELCOME_CREDITS_AMOUNT", "invalid")

      try do
        assert Decimal.equal?(WelcomeCredits.welcome_amount(), Decimal.new(200))
      after
        System.delete_env("WELCOME_CREDITS_AMOUNT")
      end
    end
  end

  describe "enabled?/0" do
    test "returns true by default" do
      assert WelcomeCredits.enabled?()
    end

    test "returns configured value from application config" do
      old_config = Application.get_env(:sparkline, WelcomeCredits, [])
      Application.put_env(:sparkline, WelcomeCredits, enabled: false)

      try do
        refute WelcomeCredits.enabled?()
      after
        Application.put_env(:sparkline, WelcomeCredits, old_config)
      end
    end

    test "returns value from environment variable with priority over config" do
      old_config = Application.get_env(:sparkline, WelcomeCredits, [])
      Application.put_env(:sparkline, WelcomeCredits, enabled: true)
      System.put_env("WELCOME_CREDITS_ENABLED", "false")

      try do
        refute WelcomeCredits.enabled?()
      after
        Application.put_env(:sparkline, WelcomeCredits, old_config)
        System.delete_env("WELCOME_CREDITS_ENABLED")
      end
    end

    test "falls back to default when environment variable is invalid" do
      System.put_env("WELCOME_CREDITS_ENABLED", "invalid")

      try do
        assert WelcomeCredits.enabled?()
      after
        System.delete_env("WELCOME_CREDITS_ENABLED")
      end
    end
  end
end