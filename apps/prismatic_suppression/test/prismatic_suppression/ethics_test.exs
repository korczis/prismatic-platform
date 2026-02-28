defmodule PrismaticSuppression.EthicsTest do
  use ExUnit.Case, async: true

  alias PrismaticSuppression.Ethics

  setup do
    # Ensure ETS tables exist for each test
    ensure_tables()
    # Clear any stale context from previous tests
    Ethics.clear_research_context()
    :ok
  end

  defp ensure_tables do
    for table <- [:prismatic_suppression_ethics_audit, :prismatic_suppression_ethics_context] do
      if :ets.whereis(table) == :undefined do
        :ets.new(table, [:named_table, :public, :set])
      end
    end
  end

  # ---------------------------------------------------------------------------
  # version/0
  # ---------------------------------------------------------------------------

  describe "version/0" do
    test "returns a version string" do
      assert is_binary(Ethics.version())
    end

    test "returns 1.0.0" do
      assert Ethics.version() == "1.0.0"
    end
  end

  # ---------------------------------------------------------------------------
  # validate_research_context/1
  # ---------------------------------------------------------------------------

  describe "validate_research_context/1" do
    test "accepts valid research purpose" do
      assert :ok = Ethics.validate_research_context(%{purpose: :research})
    end

    test "accepts defensive purpose" do
      assert :ok = Ethics.validate_research_context(%{purpose: :defensive})
    end

    test "accepts analysis purpose" do
      assert :ok = Ethics.validate_research_context(%{purpose: :analysis})
    end

    test "accepts detection purpose" do
      assert :ok = Ethics.validate_research_context(%{purpose: :detection})
    end

    test "accepts academic purpose" do
      assert :ok = Ethics.validate_research_context(%{purpose: :academic})
    end

    test "rejects invalid purpose" do
      assert {:error, msg} = Ethics.validate_research_context(%{purpose: :malicious})
      assert is_binary(msg)
      assert msg =~ "Invalid purpose"
    end

    test "rejects nil purpose" do
      assert {:error, msg} = Ethics.validate_research_context(%{purpose: nil})
      assert is_binary(msg)
    end

    test "rejects missing purpose field" do
      assert {:error, msg} = Ethics.validate_research_context(%{other: :field})
      assert is_binary(msg)
    end

    test "rejects non-map context" do
      assert {:error, "Context must be a map"} = Ethics.validate_research_context("string")
      assert {:error, "Context must be a map"} = Ethics.validate_research_context(42)
      assert {:error, "Context must be a map"} = Ethics.validate_research_context(nil)
    end

    test "rejects forbidden suppression intents" do
      for intent <- [:suppress, :censor, :block, :remove, :delete, :hide] do
        assert {:error, msg} =
                 Ethics.validate_research_context(%{purpose: :research, intent: intent})

        assert msg =~ "Active suppression intent"
      end
    end

    test "accepts context with optional fields" do
      context = %{
        purpose: :academic,
        institution: "University of Testing",
        ethics_approval: "ETH-2026-001",
        principal_investigator: "Dr. Test"
      }

      assert :ok = Ethics.validate_research_context(context)
    end

    test "stores validated context for later retrieval" do
      Ethics.validate_research_context(%{purpose: :research})
      ctx = Ethics.get_current_research_context()
      assert ctx != nil
      assert ctx.purpose == :research
    end
  end

  # ---------------------------------------------------------------------------
  # get_current_research_context/0
  # ---------------------------------------------------------------------------

  describe "get_current_research_context/0" do
    test "returns nil when no context is set" do
      assert Ethics.get_current_research_context() == nil
    end

    test "returns stored context after validation" do
      Ethics.validate_research_context(%{purpose: :detection})
      ctx = Ethics.get_current_research_context()
      assert ctx.purpose == :detection
      assert %DateTime{} = ctx.validated_at
      assert is_binary(ctx.session_id)
    end
  end

  # ---------------------------------------------------------------------------
  # clear_research_context/0
  # ---------------------------------------------------------------------------

  describe "clear_research_context/0" do
    test "clears previously set context" do
      Ethics.validate_research_context(%{purpose: :research})
      assert Ethics.get_current_research_context() != nil

      assert :ok = Ethics.clear_research_context()
      assert Ethics.get_current_research_context() == nil
    end

    test "succeeds even when no context exists" do
      assert :ok = Ethics.clear_research_context()
    end
  end

  # ---------------------------------------------------------------------------
  # log_operation/3
  # ---------------------------------------------------------------------------

  describe "log_operation/3" do
    test "returns :ok" do
      assert :ok = Ethics.log_operation(:test_op, "test description", %{key: "value"})
    end

    test "creates an audit entry retrievable via get_audit_log" do
      Ethics.log_operation(:test_logging, "logged operation", %{data: 42})
      entries = Ethics.get_audit_log(operation: :test_logging)
      assert length(entries) >= 1
      entry = hd(entries)
      assert entry.operation == :test_logging
      assert entry.description == "logged operation"
    end

    test "defaults metadata to empty map when not provided" do
      assert :ok = Ethics.log_operation(:no_meta, "no metadata")
    end
  end

  # ---------------------------------------------------------------------------
  # ensure_read_only_mode/0
  # ---------------------------------------------------------------------------

  describe "ensure_read_only_mode/0" do
    test "returns :ok when no write mode context is set" do
      assert :ok = Ethics.ensure_read_only_mode()
    end

    test "returns :ok when context has write_mode false" do
      Ethics.validate_research_context(%{purpose: :research, write_mode: false})
      assert :ok = Ethics.ensure_read_only_mode()
    end

    test "raises when context has write_mode true" do
      # Manually set a context with write_mode
      if :ets.whereis(:prismatic_suppression_ethics_context) == :undefined do
        :ets.new(:prismatic_suppression_ethics_context, [:named_table, :public, :set])
      end

      :ets.insert(:prismatic_suppression_ethics_context, {:current, %{write_mode: true}})

      assert_raise RuntimeError, ~r/read-only/, fn ->
        Ethics.ensure_read_only_mode()
      end
    end
  end

  # ---------------------------------------------------------------------------
  # validate_detection_operation/3
  # ---------------------------------------------------------------------------

  describe "validate_detection_operation/3" do
    test "returns error when no research context is established" do
      assert {:error, msg} =
               Ethics.validate_detection_operation(:content_removal, "some target")

      assert msg =~ "No research context"
    end

    test "returns :ok for valid detection type with context" do
      Ethics.validate_research_context(%{purpose: :research})
      assert :ok = Ethics.validate_detection_operation(:content_removal, "some target")
    end

    test "rejects invalid detection operation type" do
      Ethics.validate_research_context(%{purpose: :research})

      assert {:error, msg} =
               Ethics.validate_detection_operation(:invalid_type, "some target")

      assert msg =~ "Invalid detection operation type"
    end

    test "accepts all valid detection types" do
      Ethics.validate_research_context(%{purpose: :research})

      valid_types = [
        :content_removal,
        :shadow_banning,
        :algorithmic_demotion,
        :search_delisting,
        :platform_moderation,
        :coordinated_reporting,
        :legal_takedown,
        :network_blocking,
        :dns_filtering,
        :topic_suppression,
        :voice_silencing,
        :reach_reduction
      ]

      for type <- valid_types do
        assert :ok = Ethics.validate_detection_operation(type, "target_#{type}")
      end
    end

    test "rejects target with PII when not approved" do
      Ethics.validate_research_context(%{purpose: :research})

      assert {:error, msg} =
               Ethics.validate_detection_operation(:content_removal, "user@example.com")

      assert msg =~ "PII"
    end

    test "allows target with PII when pii_approved is true" do
      Ethics.validate_research_context(%{purpose: :research})

      assert :ok =
               Ethics.validate_detection_operation(
                 :content_removal,
                 "user@example.com",
                 pii_approved: true
               )
    end
  end

  # ---------------------------------------------------------------------------
  # get_audit_log/1
  # ---------------------------------------------------------------------------

  describe "get_audit_log/1" do
    test "returns empty list when no entries" do
      entries = Ethics.get_audit_log()
      # May contain entries from setup clearing context, but filtering narrows it
      filtered = Ethics.get_audit_log(operation: :nonexistent_operation)
      assert filtered == []
    end

    test "filters by operation type" do
      Ethics.log_operation(:alpha, "alpha op")
      Ethics.log_operation(:beta, "beta op")

      alpha_entries = Ethics.get_audit_log(operation: :alpha)
      assert Enum.all?(alpha_entries, fn e -> e.operation == :alpha end)
    end

    test "respects limit option" do
      for i <- 1..5, do: Ethics.log_operation(:limit_test, "entry #{i}")

      limited = Ethics.get_audit_log(operation: :limit_test, limit: 2)
      assert length(limited) == 2
    end

    test "sorts results in descending timestamp order" do
      Ethics.log_operation(:sort_test, "first")
      Process.sleep(5)
      Ethics.log_operation(:sort_test, "second")

      entries = Ethics.get_audit_log(operation: :sort_test)
      timestamps = Enum.map(entries, & &1.timestamp)
      assert timestamps == Enum.sort(timestamps, {:desc, DateTime})
    end
  end

  # ---------------------------------------------------------------------------
  # get_stats/0
  # ---------------------------------------------------------------------------

  describe "get_stats/0" do
    test "returns expected keys" do
      stats = Ethics.get_stats()
      assert Map.has_key?(stats, :has_research_context)
      assert Map.has_key?(stats, :research_purpose)
      assert Map.has_key?(stats, :audit_entries)
      assert Map.has_key?(stats, :max_audit_entries)
      assert Map.has_key?(stats, :audit_retention_hours)
    end

    test "reflects whether context is set" do
      stats_before = Ethics.get_stats()
      assert stats_before.has_research_context == false

      Ethics.validate_research_context(%{purpose: :research})
      stats_after = Ethics.get_stats()
      assert stats_after.has_research_context == true
      assert stats_after.research_purpose == :research
    end
  end

  # ---------------------------------------------------------------------------
  # validate_startup_constraints/0
  # ---------------------------------------------------------------------------

  describe "validate_startup_constraints/0" do
    test "returns :ok" do
      assert :ok = Ethics.validate_startup_constraints()
    end
  end

  # ---------------------------------------------------------------------------
  # generate_shutdown_audit/0
  # ---------------------------------------------------------------------------

  describe "generate_shutdown_audit/0" do
    test "returns {:ok, entry_id} with a hex string" do
      assert {:ok, entry_id} = Ethics.generate_shutdown_audit()
      assert is_binary(entry_id)
      assert String.match?(entry_id, ~r/^[0-9a-f]+$/)
    end
  end

  # ---------------------------------------------------------------------------
  # EthicalViolationError
  # ---------------------------------------------------------------------------

  describe "EthicalViolationError" do
    test "can be raised with default message" do
      assert_raise PrismaticSuppression.Ethics.EthicalViolationError, fn ->
        raise PrismaticSuppression.Ethics.EthicalViolationError,
          message: "Test violation"
      end
    end

    test "stores violation_type and context" do
      error =
        PrismaticSuppression.Ethics.EthicalViolationError.exception(
          message: "Custom",
          violation_type: :test,
          context: %{detail: "info"}
        )

      assert error.message == "Custom"
      assert error.violation_type == :test
      assert error.context == %{detail: "info"}
    end

    test "default exception fields" do
      error = PrismaticSuppression.Ethics.EthicalViolationError.exception([])
      assert error.message == "Ethical violation detected"
      assert error.violation_type == :unknown
      assert error.context == %{}
    end
  end
end
