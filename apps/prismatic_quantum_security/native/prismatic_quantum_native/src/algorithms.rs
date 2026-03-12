//! Common algorithm traits and types for post-quantum cryptography
//!
//! This module defines the common interfaces and data structures used
//! across all post-quantum cryptographic algorithm implementations.

use crate::{KeyPair, EncryptionResult, SignatureResult};
use rustler::{Binary, NifResult};
use std::collections::HashMap;
use zeroize::Zeroize;

/// Common trait for key encapsulation mechanisms (KEMs)
pub trait KeyEncapsulation {
    /// Generate a new key pair
    fn generate_keypair() -> NifResult<KeyPair>;

    /// Encapsulate to generate shared secret
    fn encapsulate(public_key: &[u8]) -> NifResult<EncryptionResult>;

    /// Decapsulate to recover shared secret
    fn decapsulate(private_key: &[u8], ciphertext: &[u8]) -> NifResult<Vec<u8>>;
}

/// Common trait for digital signatures
pub trait DigitalSignature {
    /// Generate a new signing key pair
    fn generate_keypair() -> NifResult<KeyPair>;

    /// Sign a message
    fn sign(private_key: &[u8], message: &[u8]) -> NifResult<Vec<u8>>;

    /// Verify a signature
    fn verify(public_key: &[u8], message: &[u8], signature: &[u8]) -> NifResult<bool>;
}

/// Security parameters for different algorithm variants
#[derive(Debug, Clone, Copy)]
pub struct SecurityParams {
    pub n: usize,           // Primary security parameter
    pub q: u64,             // Modulus
    pub k: usize,           // Vector dimension
    pub eta1: usize,        // Noise distribution parameter 1
    pub eta2: usize,        // Noise distribution parameter 2
    pub du: usize,          // Compression parameter u
    pub dv: usize,          // Compression parameter v
}

/// Kyber security parameter sets
pub const KYBER512_PARAMS: SecurityParams = SecurityParams {
    n: 256, q: 3329, k: 2, eta1: 3, eta2: 2, du: 10, dv: 4,
};

pub const KYBER768_PARAMS: SecurityParams = SecurityParams {
    n: 256, q: 3329, k: 3, eta1: 2, eta2: 2, du: 10, dv: 4,
};

pub const KYBER1024_PARAMS: SecurityParams = SecurityParams {
    n: 256, q: 3329, k: 4, eta1: 2, eta2: 2, du: 11, dv: 5,
};

/// Dilithium security parameter sets
#[derive(Debug, Clone, Copy)]
pub struct DilithiumParams {
    pub n: usize,       // Ring dimension
    pub q: u64,         // Modulus
    pub k: usize,       // Height of matrix A
    pub l: usize,       // Width of matrix A
    pub eta: usize,     // Bound for small coefficients
    pub tau: usize,     // Number of 1's in challenge
    pub beta: usize,    // Bound for low-order bits
    pub gamma1: u64,    // Parameter for generating y
    pub gamma2: u64,    // Parameter for splitting r
}

pub const DILITHIUM2_PARAMS: DilithiumParams = DilithiumParams {
    n: 256, q: 8380417, k: 4, l: 4, eta: 2, tau: 39,
    beta: 78, gamma1: 1 << 17, gamma2: (8380417 - 1) / 88,
};

pub const DILITHIUM3_PARAMS: DilithiumParams = DilithiumParams {
    n: 256, q: 8380417, k: 6, l: 5, eta: 4, tau: 49,
    beta: 196, gamma1: 1 << 19, gamma2: (8380417 - 1) / 32,
};

pub const DILITHIUM5_PARAMS: DilithiumParams = DilithiumParams {
    n: 256, q: 8380417, k: 8, l: 7, eta: 2, tau: 60,
    beta: 120, gamma1: 1 << 19, gamma2: (8380417 - 1) / 32,
};

/// FALCON security parameter sets
#[derive(Debug, Clone, Copy)]
pub struct FalconParams {
    pub n: usize,           // Ring dimension (must be power of 2)
    pub q: u64,             // Modulus
    pub sigma: f64,         // Gaussian parameter
    pub sig_bound: f64,     // Signature bound
    pub sig_bytelen: usize, // Signature byte length (variable)
}

pub const FALCON512_PARAMS: FalconParams = FalconParams {
    n: 512, q: 12289, sigma: 165.7366171829776,
    sig_bound: 34034726, sig_bytelen: 690,
};

pub const FALCON1024_PARAMS: FalconParams = FalconParams {
    n: 1024, q: 12289, sigma: 168.38857144654395,
    sig_bound: 70265242, sig_bytelen: 1330,
};

/// Error types for algorithm implementations
#[derive(Debug, Clone)]
pub enum AlgorithmError {
    InvalidKeySize,
    InvalidInput,
    KeyGenerationFailed,
    EncryptionFailed,
    DecryptionFailed,
    SigningFailed,
    VerificationFailed,
    InsufficientEntropy,
    ParameterError(String),
}

impl From<AlgorithmError> for rustler::Error {
    fn from(err: AlgorithmError) -> Self {
        match err {
            AlgorithmError::InvalidKeySize => rustler::Error::Atom("invalid_key_size"),
            AlgorithmError::InvalidInput => rustler::Error::Atom("invalid_input"),
            AlgorithmError::KeyGenerationFailed => rustler::Error::Atom("key_generation_failed"),
            AlgorithmError::EncryptionFailed => rustler::Error::Atom("encryption_failed"),
            AlgorithmError::DecryptionFailed => rustler::Error::Atom("decryption_failed"),
            AlgorithmError::SigningFailed => rustler::Error::Atom("signing_failed"),
            AlgorithmError::VerificationFailed => rustler::Error::Atom("verification_failed"),
            AlgorithmError::InsufficientEntropy => rustler::Error::Atom("insufficient_entropy"),
            AlgorithmError::ParameterError(_) => rustler::Error::Atom("parameter_error"),
        }
    }
}

/// Secure random number generation
pub fn secure_random_bytes(len: usize) -> NifResult<Vec<u8>> {
    use rand::RngCore;
    let mut rng = rand::thread_rng();
    let mut bytes = vec![0u8; len];
    rng.try_fill_bytes(&mut bytes)
        .map_err(|_| AlgorithmError::InsufficientEntropy)?;
    Ok(bytes)
}

/// Constant-time comparison for cryptographic use
pub fn constant_time_eq(a: &[u8], b: &[u8]) -> bool {
    if a.len() != b.len() {
        return false;
    }

    let mut result = 0u8;
    for (x, y) in a.iter().zip(b.iter()) {
        result |= x ^ y;
    }
    result == 0
}

/// Hash function using SHA3-256
pub fn hash_sha3_256(data: &[u8]) -> [u8; 32] {
    use sha3::{Digest, Sha3_256};
    let mut hasher = Sha3_256::new();
    hasher.update(data);
    hasher.finalize().into()
}

/// Hash function using SHAKE256
pub fn shake256(data: &[u8], output_len: usize) -> Vec<u8> {
    use sha3::{Shake256, digest::{Update, ExtendableOutput, XofReader}};
    let mut hasher = Shake256::default();
    hasher.update(data);
    let mut reader = hasher.finalize_xof();
    let mut output = vec![0u8; output_len];
    reader.read(&mut output);
    output
}

/// Polynomial ring operations for lattice-based cryptography
pub mod polynomial {
    use super::*;

    /// Polynomial in Z_q[X]/(X^n + 1)
    #[derive(Debug, Clone, Zeroize)]
    #[zeroize(drop)]
    pub struct Polynomial {
        pub coeffs: Vec<u64>,
        pub n: usize,
        pub q: u64,
    }

    impl Polynomial {
        pub fn new(n: usize, q: u64) -> Self {
            Self {
                coeffs: vec![0; n],
                n,
                q,
            }
        }

        pub fn from_bytes(bytes: &[u8], n: usize, q: u64) -> Self {
            let mut poly = Self::new(n, q);
            // Simplified conversion from bytes to polynomial coefficients
            for (i, &byte) in bytes.iter().enumerate() {
                if i < n {
                    poly.coeffs[i] = (byte as u64) % q;
                }
            }
            poly
        }

        pub fn add(&mut self, other: &Self) {
            for (a, b) in self.coeffs.iter_mut().zip(other.coeffs.iter()) {
                *a = (*a + b) % self.q;
            }
        }

        pub fn subtract(&mut self, other: &Self) {
            for (a, b) in self.coeffs.iter_mut().zip(other.coeffs.iter()) {
                *a = (*a + self.q - b) % self.q;
            }
        }

        pub fn multiply_ntt(&mut self, other: &Self) {
            // Placeholder for NTT multiplication
            // In a real implementation, this would use Number Theoretic Transform
            for (a, b) in self.coeffs.iter_mut().zip(other.coeffs.iter()) {
                *a = (*a * b) % self.q;
            }
        }

        pub fn to_bytes(&self) -> Vec<u8> {
            // Simplified conversion from polynomial coefficients to bytes
            self.coeffs.iter().map(|&c| (c & 0xFF) as u8).collect()
        }
    }
}

/// Matrix operations for lattice-based cryptography
pub mod matrix {
    use super::polynomial::Polynomial;

    #[derive(Debug, Clone)]
    pub struct Matrix {
        pub data: Vec<Vec<Polynomial>>,
        pub rows: usize,
        pub cols: usize,
    }

    impl Matrix {
        pub fn new(rows: usize, cols: usize, n: usize, q: u64) -> Self {
            let mut data = Vec::with_capacity(rows);
            for _ in 0..rows {
                let mut row = Vec::with_capacity(cols);
                for _ in 0..cols {
                    row.push(Polynomial::new(n, q));
                }
                data.push(row);
            }

            Self { data, rows, cols }
        }

        pub fn multiply_vector(&self, vector: &[Polynomial]) -> Vec<Polynomial> {
            let mut result = Vec::new();
            for row in &self.data {
                let mut sum = row[0].clone();
                sum.multiply_ntt(&vector[0]);

                for (poly, vec_elem) in row.iter().skip(1).zip(vector.iter().skip(1)) {
                    let mut temp = poly.clone();
                    temp.multiply_ntt(vec_elem);
                    sum.add(&temp);
                }
                result.push(sum);
            }
            result
        }
    }
}