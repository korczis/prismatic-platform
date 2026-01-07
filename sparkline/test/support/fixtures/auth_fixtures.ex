defmodule Sparkline.AuthFixtures do
  @moduledoc """
  Fixtures for authentication-related test data.
  """

  alias Sparkline.Auth.User
  alias Sparkline.Repo

  @doc """
  Creates a user fixture with optional attributes.
  """
  def user_fixture(attrs \\ %{}) do
    unique_id = System.unique_integer([:positive])

    password = attrs[:password] || "TestPassword123!"

    hashed_password =
      if Code.ensure_loaded?(Bcrypt) do
        apply(Bcrypt, :hash_pwd_salt, [password])
      else
        :crypto.hash(:sha256, password) |> Base.encode64()
      end

    default_attrs = %{
      email: "user#{unique_id}@example.com",
      hashed_password: hashed_password,
      confirmed_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
    }

    merged_attrs = Map.merge(default_attrs, Map.new(attrs))

    %User{}
    |> User.changeset(merged_attrs)
    |> case do
      %Ecto.Changeset{valid?: true} = changeset ->
        Repo.insert!(changeset)

      %Ecto.Changeset{valid?: false} ->
        # If changeset validation fails, insert directly
        struct!(User, Map.put(merged_attrs, :id, Ecto.UUID.generate()))
        |> Repo.insert!()
    end
  end

  @doc """
  Creates an API key fixture for a workspace.
  """
  def api_key_fixture(workspace, attrs \\ %{}) do
    unique_id = System.unique_integer([:positive])

    default_attrs = %{
      workspace_id: workspace.id,
      name: "Test API Key #{unique_id}",
      key:
        "sk_test_#{unique_id}_#{:crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false)}",
      key_hash: :crypto.hash(:sha256, "test_key_#{unique_id}") |> Base.encode64(),
      key_prefix: "sk_test_"
    }

    merged_attrs = Map.merge(default_attrs, Map.new(attrs))

    %Sparkline.Auth.ApiKey{}
    |> Sparkline.Auth.ApiKey.changeset(merged_attrs)
    |> Sparkline.Repo.insert!()
  end
end
