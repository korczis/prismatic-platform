defmodule Prismatic.Accounts.UserTermsAcceptedTest do
  @moduledoc """
  Tests for terms_accepted field validation in user registration.

  ARCHER SUPREME: 2025-12-25 - Hawkeye Register Checkbox Bug Fix
  Verifies that terms_accepted field is properly validated during registration.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Accounts.User

  describe "registration_changeset/3 with terms_accepted" do
    test "valid changeset when terms_accepted is true" do
      attrs = %{
        email: "test@example.com",
        password: "ValidPassword123!",
        name: "Test User",
        terms_accepted: true
      }

      changeset =
        User.registration_changeset(%User{}, attrs, hash_password: false, validate_email: false)

      assert changeset.valid?
      refute changeset.errors[:terms_accepted]
    end

    test "invalid changeset when terms_accepted is false" do
      attrs = %{
        email: "test@example.com",
        password: "ValidPassword123!",
        name: "Test User",
        terms_accepted: false
      }

      changeset =
        User.registration_changeset(%User{}, attrs, hash_password: false, validate_email: false)

      refute changeset.valid?
      assert {:terms_accepted, _} = hd(changeset.errors)
    end

    test "invalid changeset when terms_accepted is nil" do
      attrs = %{
        email: "test@example.com",
        password: "ValidPassword123!",
        name: "Test User"
      }

      changeset =
        User.registration_changeset(%User{}, attrs, hash_password: false, validate_email: false)

      refute changeset.valid?

      assert {:terms_accepted, {"musíte souhlasit s podmínkami používání", []}} in changeset.errors
    end

    test "invalid changeset when terms_accepted is string 'false'" do
      attrs = %{
        email: "test@example.com",
        password: "ValidPassword123!",
        name: "Test User",
        terms_accepted: "false"
      }

      changeset =
        User.registration_changeset(%User{}, attrs, hash_password: false, validate_email: false)

      # String "false" should be cast to boolean false
      refute changeset.valid?
    end

    test "valid changeset when terms_accepted is string 'true'" do
      attrs = %{
        email: "test@example.com",
        password: "ValidPassword123!",
        name: "Test User",
        terms_accepted: "true"
      }

      changeset =
        User.registration_changeset(%User{}, attrs, hash_password: false, validate_email: false)

      # String "true" should be cast to boolean true
      assert changeset.valid?
    end

    test "terms_accepted is a virtual field and not persisted" do
      # Verify the field is defined as virtual
      fields = User.__schema__(:fields)
      virtual_fields = User.__schema__(:virtual_fields)

      refute :terms_accepted in fields
      assert :terms_accepted in virtual_fields
    end

    test "terms_accepted error message is in Czech" do
      attrs = %{
        email: "test@example.com",
        password: "ValidPassword123!",
        name: "Test User",
        terms_accepted: false
      }

      changeset =
        User.registration_changeset(%User{}, attrs, hash_password: false, validate_email: false)

      {message, _opts} = changeset.errors[:terms_accepted]
      assert message == "musíte souhlasit s podmínkami používání"
    end
  end

  describe "terms_accepted field behavior" do
    test "field is cast from form params" do
      # Simulate form params with string keys
      attrs = %{
        "email" => "test@example.com",
        "password" => "ValidPassword123!",
        "name" => "Test User",
        "terms_accepted" => "true"
      }

      changeset =
        User.registration_changeset(%User{}, attrs, hash_password: false, validate_email: false)

      assert Ecto.Changeset.get_change(changeset, :terms_accepted) == true
    end

    test "checkbox unchecked sends no value (nil)" do
      # When checkbox is unchecked, the field is not sent in form params
      attrs = %{
        "email" => "test@example.com",
        "password" => "ValidPassword123!",
        "name" => "Test User"
        # terms_accepted is absent
      }

      changeset =
        User.registration_changeset(%User{}, attrs, hash_password: false, validate_email: false)

      # Should fail validation because terms not accepted
      refute changeset.valid?
      assert changeset.errors[:terms_accepted]
    end
  end
end
