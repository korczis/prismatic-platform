defmodule Prismatic.Database.TransactionCoordinatorTest do
  use ExUnit.Case, async: true
  alias Prismatic.Database.TransactionCoordinator

  doctest TransactionCoordinator

  describe "create_investigation_with_sources/3" do
    test "returns transaction structure with investigation and sources" do
      investigation_attrs = %{title: "Test Investigation", status: :active}
      sources_attrs = [%{name: "Source 1", url: "https://example.com/1"}]

      result =
        TransactionCoordinator.create_investigation_with_sources(
          investigation_attrs,
          sources_attrs
        )

      # Since we're not actually running against a database in this test,
      # we verify the structure is correct
      assert {:ok, changes} = result
      assert Map.has_key?(changes, :investigation)
      assert Map.has_key?(changes, :sources)
    end

    test "handles multiple sources correctly" do
      investigation_attrs = %{title: "Multi-Source Investigation"}

      sources_attrs = [
        %{name: "Source 1", url: "https://example.com/1"},
        %{name: "Source 2", url: "https://example.com/2"},
        %{name: "Source 3", url: "https://example.com/3"}
      ]

      result =
        TransactionCoordinator.create_investigation_with_sources(
          investigation_attrs,
          sources_attrs
        )

      assert {:ok, changes} = result
      assert is_list(changes.sources)
      assert length(changes.sources) == 3
    end
  end

  describe "register_user_with_profile/3" do
    test "returns user and profile on success" do
      user_attrs = %{email: "test@example.com", password: "secure123"}
      profile_attrs = %{name: "Test User", bio: "Tester"}

      result = TransactionCoordinator.register_user_with_profile(user_attrs, profile_attrs)

      assert {:ok, changes} = result
      assert Map.has_key?(changes, :user)
      assert Map.has_key?(changes, :profile)
      assert changes.user.email == "test@example.com"
      assert changes.profile.name == "Test User"
    end

    test "includes welcome email confirmation" do
      user_attrs = %{email: "welcome@example.com", password: "test123"}
      profile_attrs = %{name: "Welcome User"}

      result = TransactionCoordinator.register_user_with_profile(user_attrs, profile_attrs)

      assert {:ok, changes} = result
      assert Map.has_key?(changes, :send_welcome_email)
      assert changes.send_welcome_email == :email_sent
    end
  end

  describe "update_investigation_status/5" do
    test "updates status and creates audit log" do
      investigation_id = "investigation-123"
      new_status = :completed
      changed_by_user_id = "user-456"
      reason = "Investigation concluded"

      result =
        TransactionCoordinator.update_investigation_status(
          investigation_id,
          new_status,
          changed_by_user_id,
          reason
        )

      assert {:ok, changes} = result
      assert Map.has_key?(changes, :updated_investigation)
      assert Map.has_key?(changes, :audit_log)
      assert changes.audit_log.action == :status_change
      assert changes.audit_log.new_value == :completed
    end

    test "handles status change without reason" do
      result =
        TransactionCoordinator.update_investigation_status(
          "inv-789",
          :archived,
          "user-123"
        )

      assert {:ok, changes} = result
      assert changes.audit_log.reason == nil
    end
  end

  describe "batch_insert_sources/2" do
    test "deduplicates sources by URL" do
      sources_attrs = [
        %{name: "Source 1", url: "https://example.com/duplicate"},
        %{name: "Source 2", url: "https://example.com/duplicate"},
        %{name: "Source 3", url: "https://example.com/unique"}
      ]

      result = TransactionCoordinator.batch_insert_sources(sources_attrs)

      assert {:ok, changes} = result
      assert Map.has_key?(changes, :sources)
      assert length(changes.sources.sources) == 2
      assert changes.sources.duplicates == 1
    end

    test "handles custom batch size" do
      sources_attrs =
        Enum.map(1..150, fn i ->
          %{name: "Source #{i}", url: "https://example.com/#{i}"}
        end)

      result = TransactionCoordinator.batch_insert_sources(sources_attrs, batch_size: 50)

      assert {:ok, changes} = result
      assert length(changes.sources.sources) == 150
    end

    test "returns empty list for no sources" do
      result = TransactionCoordinator.batch_insert_sources([])

      assert {:ok, changes} = result
      assert changes.sources.sources == []
      assert changes.sources.duplicates == 0
    end
  end

  describe "telemetry integration" do
    test "emits telemetry events for transactions" do
      # Setup telemetry listener
      test_pid = self()

      :telemetry.attach_many(
        "test-transaction-telemetry",
        [
          [:prismatic, :database, :transaction, :start],
          [:prismatic, :database, :transaction, :stop]
        ],
        fn event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      # Execute transaction
      TransactionCoordinator.create_investigation_with_sources(
        %{title: "Test"},
        []
      )

      # Verify telemetry events
      assert_receive {:telemetry, [:prismatic, :database, :transaction, :start], _, _}, 1000
      assert_receive {:telemetry, [:prismatic, :database, :transaction, :stop], _, _}, 1000

      # Cleanup
      :telemetry.detach("test-transaction-telemetry")
    end
  end
end
