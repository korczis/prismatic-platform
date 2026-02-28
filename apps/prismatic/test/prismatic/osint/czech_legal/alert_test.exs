defmodule Prismatic.OSINT.CzechLegal.AlertTest do
  use ExUnit.Case, async: true
  doctest Prismatic.OSINT.CzechLegal.Alert
  alias Prismatic.OSINT.CzechLegal.Alert

  @valid_attrs %{
    investigation_id: "123e4567-e89b-12d3-a456-426614174000",
    alert_type: "new_case",
    alert_name: "Test Alert",
    conditions: %{"case_type" => "bankruptcy"},
    priority: "normal",
    check_frequency_minutes: 60
  }

  describe "changeset/2" do
    test "valid changeset with required fields" do
      changeset = Alert.changeset(%Alert{}, @valid_attrs)
      assert changeset.valid?
    end

    test "requires investigation_id" do
      attrs = Map.delete(@valid_attrs, :investigation_id)
      changeset = Alert.changeset(%Alert{}, attrs)
      refute changeset.valid?
      assert %{investigation_id: ["can't be blank"]} = errors_on(changeset)
    end

    test "requires alert_type" do
      attrs = Map.delete(@valid_attrs, :alert_type)
      changeset = Alert.changeset(%Alert{}, attrs)
      refute changeset.valid?
      assert %{alert_type: ["can't be blank"]} = errors_on(changeset)
    end

    test "requires alert_name" do
      attrs = Map.delete(@valid_attrs, :alert_name)
      changeset = Alert.changeset(%Alert{}, attrs)
      refute changeset.valid?
      assert %{alert_name: ["can't be blank"]} = errors_on(changeset)
    end

    test "requires conditions" do
      # Note: conditions has a default value of %{} in the schema, so we need to
      # explicitly set it to nil to test the validation
      attrs = Map.put(@valid_attrs, :conditions, nil)
      changeset = Alert.changeset(%Alert{}, attrs)
      refute changeset.valid?
      assert %{conditions: ["can't be blank"]} = errors_on(changeset)
    end

    test "validates alert_name minimum length" do
      attrs = Map.put(@valid_attrs, :alert_name, "ab")
      changeset = Alert.changeset(%Alert{}, attrs)
      refute changeset.valid?
      assert %{alert_name: ["should be at least 3 character(s)"]} = errors_on(changeset)
    end

    test "validates alert_name maximum length" do
      long_name = String.duplicate("a", 256)
      attrs = Map.put(@valid_attrs, :alert_name, long_name)
      changeset = Alert.changeset(%Alert{}, attrs)
      refute changeset.valid?
      assert %{alert_name: ["should be at most 255 character(s)"]} = errors_on(changeset)
    end

    test "validates check_frequency_minutes greater than 0" do
      attrs = Map.put(@valid_attrs, :check_frequency_minutes, 0)
      changeset = Alert.changeset(%Alert{}, attrs)
      refute changeset.valid?
      assert %{check_frequency_minutes: ["must be greater than 0"]} = errors_on(changeset)
    end

    test "validates check_frequency_minutes negative" do
      attrs = Map.put(@valid_attrs, :check_frequency_minutes, -10)
      changeset = Alert.changeset(%Alert{}, attrs)
      refute changeset.valid?
      assert %{check_frequency_minutes: ["must be greater than 0"]} = errors_on(changeset)
    end

    test "validates fired_count non-negative" do
      attrs = Map.put(@valid_attrs, :fired_count, -1)
      changeset = Alert.changeset(%Alert{}, attrs)
      refute changeset.valid?

      assert %{fired_count: ["must be greater than or equal to 0"]} = errors_on(changeset)
    end

    test "sets default values correctly" do
      changeset = Alert.changeset(%Alert{}, @valid_attrs)
      assert changeset.valid?

      # Check defaults from schema
      alert = Ecto.Changeset.apply_changes(changeset)
      assert alert.conditions == %{"case_type" => "bankruptcy"}
      assert alert.priority == :normal
      assert alert.is_active == true
      assert alert.is_fired == false
      assert alert.fired_count == 0
      assert alert.notification_channels == %{}
      assert alert.notification_recipients == %{}
      assert alert.metadata == %{}
    end

    test "sets next_check_at when is_active is true and next_check_at is nil" do
      # Note: The implementation uses get_change, so we need to start with
      # is_active: false, then change to is_active: true to get the future time.
      # When is_active is not explicitly changed (using default), next_check_at is set to now.
      alert = %Alert{is_active: false}
      changeset = Alert.changeset(alert, Map.put(@valid_attrs, :is_active, true))
      assert changeset.valid?

      next_check_at = Ecto.Changeset.get_field(changeset, :next_check_at)
      assert next_check_at != nil
      assert DateTime.compare(next_check_at, DateTime.utc_now()) == :gt
    end

    test "sets next_check_at to now when is_active is false" do
      changeset = Alert.changeset(%Alert{}, Map.put(@valid_attrs, :is_active, false))
      assert changeset.valid?

      next_check_at = Ecto.Changeset.get_field(changeset, :next_check_at)
      assert next_check_at != nil
    end

    test "does not override existing next_check_at" do
      future_time = DateTime.add(DateTime.utc_now(), 3600, :second)
      alert = %Alert{next_check_at: future_time}
      changeset = Alert.changeset(alert, @valid_attrs)

      next_check_at = Ecto.Changeset.get_field(changeset, :next_check_at)
      assert next_check_at == future_time
    end
  end

  describe "alert_type validation" do
    test "accepts valid alert types" do
      valid_types = [
        :new_case,
        :case_update,
        :document_filed,
        :entity_mentioned,
        :deadline,
        :custom
      ]

      for type <- valid_types do
        attrs = Map.put(@valid_attrs, :alert_type, Atom.to_string(type))
        changeset = Alert.changeset(%Alert{}, attrs)
        assert changeset.valid?, "Alert type #{type} should be valid"
      end
    end

    test "rejects invalid alert types" do
      attrs = Map.put(@valid_attrs, :alert_type, "invalid_type")
      changeset = Alert.changeset(%Alert{}, attrs)
      refute changeset.valid?
      assert %{alert_type: ["is invalid"]} = errors_on(changeset)
    end
  end

  describe "priority validation" do
    test "accepts valid priority levels" do
      valid_priorities = [:low, :normal, :high, :critical]

      for priority <- valid_priorities do
        attrs = Map.put(@valid_attrs, :priority, Atom.to_string(priority))
        changeset = Alert.changeset(%Alert{}, attrs)
        assert changeset.valid?, "Priority #{priority} should be valid"
      end
    end

    test "rejects invalid priority levels" do
      attrs = Map.put(@valid_attrs, :priority, "invalid_priority")
      changeset = Alert.changeset(%Alert{}, attrs)
      refute changeset.valid?
      assert %{priority: ["is invalid"]} = errors_on(changeset)
    end
  end

  describe "optional fields" do
    test "accepts optional case_id" do
      case_id = "223e4567-e89b-12d3-a456-426614174000"
      attrs = Map.put(@valid_attrs, :case_id, case_id)
      changeset = Alert.changeset(%Alert{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :case_id) == case_id
    end

    test "accepts optional court_id" do
      court_id = "323e4567-e89b-12d3-a456-426614174000"
      attrs = Map.put(@valid_attrs, :court_id, court_id)
      changeset = Alert.changeset(%Alert{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :court_id) == court_id
    end

    test "accepts optional description" do
      description = "This alert monitors bankruptcy cases for ACME Corp"
      attrs = Map.put(@valid_attrs, :description, description)
      changeset = Alert.changeset(%Alert{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :description) == description
    end

    test "accepts complex conditions map" do
      conditions = %{
        "case_type" => "bankruptcy",
        "debtor_name_contains" => "ACME",
        "min_amount" => 100_000,
        "document_types" => ["ruling", "judgment"]
      }

      attrs = Map.put(@valid_attrs, :conditions, conditions)
      changeset = Alert.changeset(%Alert{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :conditions) == conditions
    end

    test "accepts notification configuration" do
      attrs =
        @valid_attrs
        |> Map.put(:notification_channels, %{"email" => true, "sms" => false})
        |> Map.put(:notification_recipients, %{
          "email" => ["user@example.com"],
          "sms" => []
        })

      changeset = Alert.changeset(%Alert{}, attrs)
      assert changeset.valid?
    end

    test "accepts metadata" do
      metadata = %{"created_by" => "user-123", "tags" => ["urgent", "bankruptcy"]}
      attrs = Map.put(@valid_attrs, :metadata, metadata)
      changeset = Alert.changeset(%Alert{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :metadata) == metadata
    end
  end

  describe "state fields" do
    test "accepts is_fired and related timestamps" do
      now = DateTime.utc_now()

      attrs =
        @valid_attrs
        |> Map.put(:is_fired, true)
        |> Map.put(:fired_at, now)
        |> Map.put(:fired_count, 3)
        |> Map.put(:last_fired_at, now)

      changeset = Alert.changeset(%Alert{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :is_fired) == true
      assert Ecto.Changeset.get_field(changeset, :fired_count) == 3
    end

    test "accepts matched_data and result_message" do
      attrs =
        @valid_attrs
        |> Map.put(:matched_data, %{"case_number" => "12345", "case_type" => "bankruptcy"})
        |> Map.put(:result_message, "Found 1 matching case")

      changeset = Alert.changeset(%Alert{}, attrs)
      assert changeset.valid?
    end

    test "accepts scheduling fields" do
      now = DateTime.utc_now()
      next_check = DateTime.add(now, 3600, :second)

      attrs =
        @valid_attrs
        |> Map.put(:last_checked_at, now)
        |> Map.put(:next_check_at, next_check)
        |> Map.put(:check_frequency_minutes, 30)

      changeset = Alert.changeset(%Alert{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :check_frequency_minutes) == 30
    end
  end

  describe "query functions" do
    # Note: These tests demonstrate the query structure but would need
    # a database setup to actually execute. They verify the query builds correctly.

    test "needs_checking/0 builds query for active alerts needing check" do
      import Ecto.Query

      query = Alert.needs_checking()
      assert %Ecto.Query{} = query

      # Verify query structure
      assert query.from.source == {"czech_alerts", Alert}
      assert !Enum.empty?(query.wheres)
      assert !Enum.empty?(query.order_bys)
    end

    test "by_priority/1 builds query for specific priority" do
      query = Alert.by_priority(:high)
      assert %Ecto.Query{} = query
      assert !Enum.empty?(query.wheres)
    end

    test "fired_alerts/0 builds query for fired alerts" do
      query = Alert.fired_alerts()
      assert %Ecto.Query{} = query
      assert !Enum.empty?(query.wheres)
    end

    test "for_investigation/1 builds query for investigation alerts" do
      investigation_id = "123e4567-e89b-12d3-a456-426614174000"
      query = Alert.for_investigation(investigation_id)
      assert %Ecto.Query{} = query
      assert !Enum.empty?(query.wheres)
    end
  end

  describe "example scenarios" do
    test "new bankruptcy case alert scenario" do
      attrs = %{
        investigation_id: "123e4567-e89b-12d3-a456-426614174000",
        alert_type: "new_case",
        alert_name: "New bankruptcy cases",
        description: "Monitor for new bankruptcy filings",
        conditions: %{
          "case_type" => "bankruptcy",
          "debtor_name_contains" => "ACME Corp"
        },
        priority: "high",
        check_frequency_minutes: 30,
        notification_channels: %{"email" => true},
        notification_recipients: %{"email" => ["lawyer@example.com"]}
      }

      changeset = Alert.changeset(%Alert{}, attrs)
      assert changeset.valid?
    end

    test "entity mention alert scenario" do
      attrs = %{
        investigation_id: "123e4567-e89b-12d3-a456-426614174000",
        alert_type: "entity_mentioned",
        alert_name: "John Doe mentions",
        description: "Alert when John Doe is mentioned in court documents",
        conditions: %{
          "entity_name" => "John Doe",
          "document_types" => ["ruling", "judgment"]
        },
        priority: "critical",
        notification_channels: %{"email" => true, "sms" => true},
        notification_recipients: %{
          "email" => ["investigator@example.com"],
          "sms" => ["+420123456789"]
        }
      }

      changeset = Alert.changeset(%Alert{}, attrs)
      assert changeset.valid?
    end

    test "deadline alert scenario" do
      attrs = %{
        investigation_id: "123e4567-e89b-12d3-a456-426614174000",
        case_id: "223e4567-e89b-12d3-a456-426614174000",
        alert_type: "deadline",
        alert_name: "Case deadline approaching",
        description: "Alert 7 days before case deadline",
        conditions: %{
          "days_before_deadline" => 7,
          "deadline_type" => "filing"
        },
        priority: "high",
        check_frequency_minutes: 1440
      }

      changeset = Alert.changeset(%Alert{}, attrs)
      assert changeset.valid?
    end
  end

  # Helper function to extract changeset errors
  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
