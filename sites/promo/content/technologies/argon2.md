+++
title = "Argon2"
weight = 81
[extra]
category = "security"
description = "Memory-hard password hashing algorithm providing defense against GPU and ASIC-based cracking attacks"
url = "https://hexdocs.pm/argon2_elixir/"
version = "4.0+"
icon = "argon2"
color = "rose"
+++

## Overview

Argon2 is the password hashing algorithm used in the Prismatic Platform for secure credential storage. Winner of the Password Hashing Competition (PHC) in 2015, Argon2 is specifically designed to be resistant to GPU and ASIC-based cracking attacks by requiring significant memory in addition to CPU time -- making parallel cracking attempts prohibitively expensive.

The Prismatic Platform uses Argon2id (the hybrid variant) for all password hashing operations. This variant combines Argon2i's resistance to side-[channel](@/glossary/channel.md) attacks with Argon2d's resistance to GPU cracking, providing the best overall security profile. The platform's authentication system never stores plain-text passwords -- all credentials are hashed with Argon2id before storage.

Argon2's configurable parameters (memory, iterations, parallelism) allow the platform to tune the hashing cost to balance security and user experience, targeting a hash time of approximately 500ms on production hardware.

## Key Features

- **Memory-Hard**: Requires configurable memory (64MB+) per hash operation
- **Time-Hard**: Configurable iteration count for CPU cost tuning
- **Parallelism**: Multi-threaded hashing with configurable lane count
- **Side-Channel Resistant**: Argon2id variant resists timing attacks
- **Salt Generation**: Automatic cryptographic salt generation
- **PHC Winner**: Peer-reviewed, competition-winning algorithm

## Platform Integration

Argon2 secures all credential storage in the platform.

```elixir
defmodule PrismaticWeb.Auth.Password do
  @doc "Hash a password with Argon2id"
  def hash(password) do
    Argon2.hash_pwd_salt(password,
      t_cost: 3,         # 3 iterations
      m_cost: 16,        # 64MB memory (2^16 KB)
      parallelism: 4     # 4 threads
    )
  end

  @doc "Verify a password against its hash"
  def verify(password, hash) do
    Argon2.verify_pass(password, hash)
  end

  @doc "Check if hash needs rehashing (parameter upgrade)"
  def needs_rehash?(hash) do
    Argon2.needs_rehash?(hash, t_cost: 3, m_cost: 16)
  end
end
```

## Configuration

```elixir
config :argon2_elixir,
  t_cost: 3,
  m_cost: 16,
  parallelism: 4,
  argon2_type: 2  # Argon2id
```

## Related Technologies

- [JOSE](@/technologies/jose.md) - Token-based authentication
- [SSL/TLS](@/technologies/ssl-tls.md) - Transport encryption
- [PostgreSQL](@/technologies/postgresql.md) - Credential storage

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - User authentication
