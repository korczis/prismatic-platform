+++
title = "RSA"
weight = 50

[extra]
description = "Rivest-Shamir-Adleman asymmetric cryptographic algorithm used for secure key exchange, digital signatures, and encryption, foundational to TLS and JWT token signing."
category = "security"
related_terms = ["token", "tls", "spf", "secrets", "zero-trust"]
tags = ["rsa", "cryptography", "encryption", "digital-signatures", "tls", "jwt", "security"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "advanced"
quality_score = 84
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "RSA provides the asymmetric cryptography foundation for JWT signing, TLS certificates, and secure key exchange in Prismatic Platform's authentication infrastructure."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["RSA", "cryptography", "encryption", "digital signatures", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "RSA - Prismatic Platform"
word_count = 860
see_also = ["capabilities", "architecture"]
+++

## Definition

**RSA** (Rivest-Shamir-Adleman) is an asymmetric cryptographic algorithm that uses a pair of mathematically related keys: a public key for encryption and a private key for decryption (or vice versa for digital signatures). Published in 1977, RSA remains one of the most widely deployed public-key cryptosystems, underpinning TLS/SSL certificates, SSH authentication, JWT token signing, and PGP email encryption.

RSA's security relies on the computational difficulty of factoring the product of two large prime numbers. Current recommendations specify a minimum key length of 2048 bits, with 4096 bits for long-term security. The increasing power of quantum computers poses a future threat to RSA, motivating the transition to post-quantum cryptographic algorithms.

## Technical Deep Dive

RSA operates through key generation, encryption/decryption, and signing/verification. Key generation selects two large random primes (p, q), computes their product n = p*q (the modulus), derives the public exponent e (commonly 65537), and computes the private exponent d using the extended Euclidean algorithm. The public key is (n, e); the private key is (n, d).

For encryption: ciphertext = message^e mod n. For decryption: message = ciphertext^d mod n. For signing: signature = hash(message)^d mod n. For verification: hash(message) == signature^e mod n.

In practice, RSA is not used to encrypt large messages directly (it is computationally expensive and limited by key size). Instead, RSA encrypts a symmetric key (AES), and the symmetric key encrypts the actual data. This hybrid approach combines RSA's key distribution strength with symmetric encryption's speed.

Erlang's `:crypto` module provides RSA operations backed by OpenSSL, giving Elixir applications access to hardware-accelerated cryptographic operations.

## Usage in Prismatic Platform

The platform uses RSA in several authentication and security contexts. JWT tokens issued by the API gateway are signed with RSA-256 (RS256), allowing any service with the public key to verify token authenticity without access to the signing secret. TLS certificates for `prismatic-prod.fly.dev` use RSA key pairs for HTTPS encryption.

SPF and DKIM records for email authentication use RSA signatures to verify email sender authenticity, which the OSINT email intelligence tools analyze during investigations.

## Code Examples

```elixir
defmodule PrismaticAuth.RSA do
  @moduledoc """
  RSA key operations for JWT signing and verification.
  Uses Erlang's :crypto module backed by OpenSSL.
  """

  @spec generate_keypair(pos_integer()) :: {:ok, %{public: binary(), private: binary()}}
  def generate_keypair(bits \\ 2048) do
    private_key = :public_key.generate_key({:rsa, bits, 65_537})
    private_pem = :public_key.pem_encode([:public_key.pem_entry_encode(:RSAPrivateKey, private_key)])

    public_key = extract_public_key(private_key)
    public_pem = :public_key.pem_encode([:public_key.pem_entry_encode(:SubjectPublicKeyInfo, public_key)])

    {:ok, %{public: public_pem, private: private_pem}}
  end

  @spec sign(binary(), binary()) :: {:ok, binary()} | {:error, term()}
  def sign(message, private_pem) do
    try do
      [entry] = :public_key.pem_decode(private_pem)
      private_key = :public_key.pem_entry_decode(entry)
      signature = :public_key.sign(message, :sha256, private_key)
      {:ok, Base.encode64(signature)}
    rescue
      error -> {:error, Exception.message(error)}
    end
  end

  @spec verify(binary(), binary(), binary()) :: boolean()
  def verify(message, signature_b64, public_pem) do
    [entry] = :public_key.pem_decode(public_pem)
    public_key = :public_key.pem_entry_decode(entry)
    signature = Base.decode64!(signature_b64)
    :public_key.verify(message, :sha256, signature, public_key)
  end

  defp extract_public_key(private_key) do
    {:RSAPrivateKey, _, modulus, public_exp, _, _, _, _, _, _, _} = private_key
    {:RSAPublicKey, modulus, public_exp}
  end
end
```

## Best Practices

1. **Use minimum 2048-bit keys** -- 1024-bit RSA is considered broken; 2048 is the minimum, 4096 recommended for long-term use.
2. **Never expose private keys** -- store in environment variables or secret managers, never in source code or configuration files.
3. **Prefer RS256 over HS256 for JWT** -- asymmetric signing allows verification without sharing the signing secret.
4. **Rotate keys periodically** -- key rotation limits the impact of key compromise; support key IDs (kid) in JWT headers.
5. **Plan for post-quantum migration** -- monitor NIST post-quantum standardization and plan transition timelines.

## Related Terms

- **Token** -- JWT tokens signed with RSA keys
- **SPF** -- email authentication that RSA signatures support
- **Secrets** -- secure storage for RSA private keys

## See Also

- [Authentication Architecture](/architecture/) -- RSA-based token signing
- [Security Capabilities](/capabilities/) -- cryptographic infrastructure

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
