defmodule Prismatic.Investigations.CaseTest do
  # doctest  Prismatic.Investigations.Case
  # (broken: %{...} placeholder in @doc)

  use Prismatic.DataCase, async: true

  alias Prismatic.Investigations.Case

  describe "changeset/2" do
    test "valid case with email identifier" do
      attrs = %{
        identifier: "test@example.com",
        identifier_type: :email,
        title: "Email Investigation"
      }

      changeset = Case.changeset(%Case{}, attrs)

      assert changeset.valid?
      assert changeset.changes.identifier == "test@example.com"
      assert changeset.changes.identifier_type == :email
    end

    test "valid case with IČO identifier" do
      attrs = %{
        identifier: "12345678",
        identifier_type: :ico,
        title: "Company Investigation"
      }

      changeset = Case.changeset(%Case{}, attrs)

      assert changeset.valid?
      assert changeset.changes.identifier == "12345678"
    end

    test "valid case with URL identifier" do
      attrs = %{
        identifier: "https://example.com",
        identifier_type: :url
      }

      changeset = Case.changeset(%Case{}, attrs)

      assert changeset.valid?
    end

    test "requires identifier" do
      attrs = %{
        identifier_type: :email,
        title: "Investigation"
      }

      changeset = Case.changeset(%Case{}, attrs)

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).identifier
    end

    test "requires identifier_type" do
      attrs = %{
        identifier: "test@example.com",
        title: "Investigation"
      }

      changeset = Case.changeset(%Case{}, attrs)

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).identifier_type
    end

    test "validates email format" do
      attrs = %{
        identifier: "invalid-email",
        identifier_type: :email
      }

      changeset = Case.changeset(%Case{}, attrs)

      refute changeset.valid?
      assert "must be a valid email address" in errors_on(changeset).identifier
    end

    test "validates IČO format (8 digits)" do
      attrs = %{
        identifier: "123",
        identifier_type: :ico
      }

      changeset = Case.changeset(%Case{}, attrs)

      refute changeset.valid?
      assert "must be 8 digits" in errors_on(changeset).identifier
    end

    test "validates URL format" do
      attrs = %{
        identifier: "not-a-url",
        identifier_type: :url
      }

      changeset = Case.changeset(%Case{}, attrs)

      refute changeset.valid?

      assert "must be a valid URL starting with http:// or https://" in errors_on(changeset).identifier
    end

    test "sets default status to initialized" do
      attrs = %{
        identifier: "test@example.com",
        identifier_type: :email
      }

      changeset = Case.changeset(%Case{}, attrs)

      assert changeset.valid?
      # Status defaults to :initialized if not provided
      assert get_field(changeset, :status) == :initialized
    end

    test "sets default priority to normal" do
      attrs = %{
        identifier: "test@example.com",
        identifier_type: :email
      }

      changeset = Case.changeset(%Case{}, attrs)

      assert changeset.valid?
      assert get_field(changeset, :priority) == :normal
    end

    test "allows custom priority" do
      attrs = %{
        identifier: "test@example.com",
        identifier_type: :email,
        priority: :high
      }

      changeset = Case.changeset(%Case{}, attrs)

      assert changeset.valid?
      assert changeset.changes.priority == :high
    end

    test "validates status enum" do
      attrs = %{
        identifier: "test@example.com",
        identifier_type: :email,
        status: :invalid_status
      }

      changeset = Case.changeset(%Case{}, attrs)

      refute changeset.valid?
    end

    test "includes optional metadata" do
      attrs = %{
        identifier: "test@example.com",
        identifier_type: :email,
        metadata: %{source: "manual", tags: ["investigation", "high-priority"]}
      }

      changeset = Case.changeset(%Case{}, attrs)

      assert changeset.valid?

      assert changeset.changes.metadata == %{
               source: "manual",
               tags: ["investigation", "high-priority"]
             }
    end
  end

  describe "validation patterns" do
    test "phone number validation" do
      valid_phones = [
        "+420123456789",
        "+1234567890",
        "123456789"
      ]

      for phone <- valid_phones do
        attrs = %{identifier: phone, identifier_type: :phone}
        changeset = Case.changeset(%Case{}, attrs)
        assert changeset.valid?, "Expected #{phone} to be valid"
      end
    end

    test "domain validation" do
      valid_domains = [
        "example.com",
        "sub.example.com",
        "example.co.uk"
      ]

      for domain <- valid_domains do
        attrs = %{identifier: domain, identifier_type: :domain}
        changeset = Case.changeset(%Case{}, attrs)
        assert changeset.valid?, "Expected #{domain} to be valid"
      end
    end

    test "IP address validation" do
      valid_ips = [
        "192.168.1.1",
        "10.0.0.1",
        "8.8.8.8"
      ]

      for ip <- valid_ips do
        attrs = %{identifier: ip, identifier_type: :ip}
        changeset = Case.changeset(%Case{}, attrs)
        assert changeset.valid?, "Expected #{ip} to be valid"
      end
    end
  end
end
