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
    # Create truly unique ID with process ID, timestamp and random bytes
    unique_id = "#{System.unique_integer([:positive])}_#{:os.system_time(:microsecond)}_#{Base.url_encode64(:crypto.strong_rand_bytes(8), padding: false)}"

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
    # Create truly unique ID with timestamp and random bytes
    unique_id = "#{System.unique_integer([:positive])}_#{:os.system_time(:microsecond)}_#{Base.url_encode64(:crypto.strong_rand_bytes(4), padding: false)}"

    # Generate the actual key
    key = "sk_test_#{unique_id}_#{:crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false)}"

    # Generate key_hash using the SAME algorithm as auth system (SHA256 + Base.encode16 lowercase)
    key_hash = :crypto.hash(:sha256, key) |> Base.encode16(case: :lower)

    default_attrs = %{
      workspace_id: workspace.id,
      name: "Test API Key #{unique_id}",
      key: key,
      key_hash: key_hash,
      key_prefix: "sk_test_"
    }

    merged_attrs = Map.merge(default_attrs, Map.new(attrs))

    # Remove the key from attrs before inserting (since it's not stored in the DB)
    {plaintext_key, db_attrs} = Map.pop(merged_attrs, :key)

    api_key_record = %Sparkline.Auth.ApiKey{}
                     |> Sparkline.Auth.ApiKey.changeset(db_attrs)
                     |> Sparkline.Repo.insert!()

    # Return a struct that includes both the DB record and the plaintext key for testing
    Map.put(api_key_record, :key, plaintext_key)
  end
end
