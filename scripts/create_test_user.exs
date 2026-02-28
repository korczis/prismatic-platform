#!/usr/bin/env elixir

# Quick script to create test user without starting full application
Mix.install([:ecto_sql, :postgrex, :bcrypt_elixir])

defmodule QuickUser do
  def create do
    # Connect directly to database
    {:ok, pid} = Postgrex.start_link(
      hostname: "localhost",
      username: "postgres",
      password: "postgres",
      database: "prismatic_web_dev"
    )

    email = "test@example.com"
    password = "TestPassword123!"

    # Check if user exists
    case Postgrex.query(pid, "SELECT id, email FROM users WHERE email = $1", [email]) do
      {:ok, %{num_rows: 1, rows: [[id, email]]}} ->
        IO.puts("✅ Test user already exists: #{email}")
        IO.puts("   ID: #{id}")

      {:ok, %{num_rows: 0}} ->
        # Create user
        id = Ecto.UUID.generate()
        {:ok, id_binary} = Ecto.UUID.dump(id)  # Convert to 16-byte binary
        hashed_password = Bcrypt.hash_pwd_salt(password)
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        {:ok, _} = Postgrex.query(pid, """
          INSERT INTO users (id, email, hashed_password, inserted_at, updated_at)
          VALUES ($1, $2, $3, $4, $5)
        """, [id_binary, email, hashed_password, now, now])

        IO.puts("✅ Test user created: #{email}")
        IO.puts("   Password: #{password}")
        IO.puts("   ID: #{id}")
    end

    :ok
  end
end

QuickUser.create()
