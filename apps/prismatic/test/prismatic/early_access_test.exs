defmodule Prismatic.EarlyAccessTest do
  @moduledoc """
  Tests for the early-access registration context.
  """

  use Prismatic.DataCase, async: true

  alias Prismatic.EarlyAccess
  alias Prismatic.EarlyAccess.Request

  @valid_attrs %{
    name: "Jana Nováková",
    email: "Jana.Novakova@Example.CZ",
    organization: "Acme s.r.o.",
    role: "Analytik",
    use_case: "due_diligence",
    message: "Pracujeme na M&A prověrkách.",
    consent: true
  }

  describe "create_request/1" do
    test "persists a valid request with pending status and normalized email" do
      assert {:ok, %Request{} = request} = EarlyAccess.create_request(@valid_attrs)
      assert request.status == "pending"
      # email is trimmed + downcased
      assert request.email == "jana.novakova@example.cz"
      assert request.use_case == "due_diligence"
    end

    test "rejects an invalid email" do
      assert {:error, %Ecto.Changeset{} = cs} =
               EarlyAccess.create_request(%{@valid_attrs | email: "not-an-email"})

      assert errors_on(cs)[:email]
    end

    test "rejects when consent is false" do
      assert {:error, %Ecto.Changeset{} = cs} =
               EarlyAccess.create_request(%{@valid_attrs | consent: false})

      assert errors_on(cs)[:consent]
    end

    test "requires name, email and use_case" do
      assert {:error, %Ecto.Changeset{} = cs} = EarlyAccess.create_request(%{consent: true})
      errors = errors_on(cs)
      assert errors[:name]
      assert errors[:email]
      assert errors[:use_case]
    end

    test "handles a duplicate email gracefully" do
      assert {:ok, _} = EarlyAccess.create_request(@valid_attrs)

      # Same email (different case) is a duplicate after normalization.
      assert {:error, :already_registered} =
               EarlyAccess.create_request(%{@valid_attrs | email: "jana.novakova@example.cz"})
    end
  end

  describe "change_request/2" do
    test "returns a changeset" do
      assert %Ecto.Changeset{} = EarlyAccess.change_request(%Request{})
    end
  end

  describe "list_requests/1" do
    test "lists requests and filters by status" do
      {:ok, _} = EarlyAccess.create_request(@valid_attrs)

      assert [%Request{}] = EarlyAccess.list_requests()
      assert [%Request{}] = EarlyAccess.list_requests(status: "pending")
      assert [] = EarlyAccess.list_requests(status: "invited")
    end
  end
end
