defmodule Prismatic.EarlyAccess.RequestTest do
  use Prismatic.DataCase

  alias Prismatic.EarlyAccess.Request

  describe "changeset/2" do
    test "validates required fields" do
      changeset = Request.changeset(%Request{}, %{})
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).name
      assert "can't be blank" in errors_on(changeset).email
      assert "can't be blank" in errors_on(changeset).use_case
    end

    test "rejects absent or false consent with a single Czech message" do
      changeset = Request.changeset(%Request{}, %{"consent" => false})
      refute changeset.valid?
      assert errors_on(changeset).consent == ["musíte souhlasit se zpracováním údajů"]
    end

    test "ignores a caller-supplied status (no mass-assignment / self-promotion)" do
      changeset =
        Request.changeset(%Request{}, %{
          "email" => "a@b.cz",
          "name" => "Test",
          "use_case" => "osint",
          "consent" => true,
          "status" => "invited"
        })

      assert changeset.valid?
      # :status is not castable — the attacker-supplied value is dropped and the
      # schema default applies.
      refute Map.has_key?(changeset.changes, :status)
      assert Ecto.Changeset.get_field(changeset, :status) == "pending"
    end

    test "rejects an invalid use_case with the Czech message" do
      changeset =
        Request.changeset(%Request{}, %{
          "email" => "a@b.cz",
          "name" => "Test",
          "use_case" => "hacking",
          "consent" => true
        })

      refute changeset.valid?
      assert "vyberte platný případ užití" in errors_on(changeset).use_case
    end

    test "validates email format" do
      changeset = Request.changeset(%Request{}, %{"email" => "invalid"})
      refute changeset.valid?
      assert "musí obsahovat @ a být bez mezer" in errors_on(changeset).email
    end

    test "downcases and trims email" do
      changeset =
        Request.changeset(%Request{}, %{
          "email" => "  TEST@EXAMPLE.COM  ",
          "name" => "Test",
          "use_case" => "osint",
          "consent" => true
        })

      assert changeset.valid?
      assert changeset.changes.email == "test@example.com"
    end
  end
end
