//! Prismatic Quantum Security Native Interface (NIF)
//!
//! Generation 21+ Post-Quantum Cryptography Implementation
//!
//! This NIF provides high-performance implementations of post-quantum
//! cryptographic algorithms through Rust native code interfaced with Elixir.
//!
//! ## Security Features
//!
//! - **Memory Safety**: Rust ownership model prevents memory vulnerabilities
//! - **Zero Copy**: Direct binary manipulation without unnecessary allocations
//! - **Constant Time**: Algorithm implementations resistant to timing attacks
//! - **Secure Cleanup**: Automatic zeroization of sensitive material
//! - **Thread Safety**: Lock-free concurrent operations where possible

use rustler::{Env, Term, NifResult, Encoder, Decoder, Binary, OwnedBinary, NewBinary};
use rustler::types::atom::{Atom, ok, error};
use serde::{Serialize, Deserialize};
use zeroize::Zeroize;
use std::collections::HashMap;

mod algorithms;
mod kyber;
mod dilithium;
mod falcon;
mod sphincs;
mod utils;

use algorithms::*;

// Atoms for return values
rustler::atoms! {
    // Status atoms
    ok,
    error,

    // Error types
    invalid_algorithm,
    invalid_key_size,
    invalid_input,
    key_generation_failed,
    encryption_failed,
    decryption_failed,
    signing_failed,
    verification_failed,
    algorithm_not_found,
    insufficient_entropy,

    // Algorithm families
    kyber,
    kyber512,
    kyber768,
    kyber1024,
    dilithium,
    dilithium2,
    dilithium3,
    dilithium5,
    falcon,
    falcon512,
    falcon1024,
    sphincs,
    sphincs_sha256,
    sphincs_shake256,

    // Security levels
    low,
    medium,
    high,
    maximum,

    // Key types
    public_key,
    private_key,
    symmetric_key,
}

/// Algorithm metadata for registry
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AlgorithmMeta {
    pub family: String,
    pub variant: String,
    pub security_level: String,
    pub key_size: usize,
    pub signature_size: Option<usize>,
    pub ciphertext_overhead: Option<usize>,
    pub performance_class: String,
}

/// Cryptographic key pair
#[derive(Debug, Clone, Zeroize)]
#[zeroize(drop)]
pub struct KeyPair {
    pub public_key: Vec<u8>,
    pub private_key: Vec<u8>,
    pub algorithm: String,
    pub metadata: HashMap<String, String>,
}

/// Encryption result
#[derive(Debug, Clone)]
pub struct EncryptionResult {
    pub ciphertext: Vec<u8>,
    pub shared_secret: Option<Vec<u8>>,
}

/// Signature result
#[derive(Debug, Clone, Zeroize)]
#[zeroize(drop)]
pub struct SignatureResult {
    pub signature: Vec<u8>,
    pub randomness: Option<Vec<u8>>,
}

// Main NIF functions

/// Initialize the quantum cryptography system
#[rustler::nif]
fn initialize() -> NifResult<Atom> {
    // Initialize internal state, entropy sources, etc.
    utils::initialize_entropy()?;
    Ok(ok())
}

/// Get list of supported algorithms with metadata
#[rustler::nif]
fn list_algorithms() -> NifResult<Vec<(String, AlgorithmMeta)>> {
    let mut algorithms = Vec::new();

    // Add Kyber variants
    algorithms.push(("kyber512".to_string(), AlgorithmMeta {
        family: "kyber".to_string(),
        variant: "kyber512".to_string(),
        security_level: "medium".to_string(),
        key_size: 1632,  // Public key size
        signature_size: None,
        ciphertext_overhead: Some(768),
        performance_class: "fast".to_string(),
    }));

    algorithms.push(("kyber768".to_string(), AlgorithmMeta {
        family: "kyber".to_string(),
        variant: "kyber768".to_string(),
        security_level: "high".to_string(),
        key_size: 2400,
        signature_size: None,
        ciphertext_overhead: Some(1088),
        performance_class: "medium".to_string(),
    }));

    algorithms.push(("kyber1024".to_string(), AlgorithmMeta {
        family: "kyber".to_string(),
        variant: "kyber1024".to_string(),
        security_level: "maximum".to_string(),
        key_size: 3168,
        signature_size: None,
        ciphertext_overhead: Some(1568),
        performance_class: "slow".to_string(),
    }));

    // Add Dilithium variants
    algorithms.push(("dilithium2".to_string(), AlgorithmMeta {
        family: "dilithium".to_string(),
        variant: "dilithium2".to_string(),
        security_level: "medium".to_string(),
        key_size: 1312,
        signature_size: Some(2420),
        ciphertext_overhead: None,
        performance_class: "fast".to_string(),
    }));

    algorithms.push(("dilithium3".to_string(), AlgorithmMeta {
        family: "dilithium".to_string(),
        variant: "dilithium3".to_string(),
        security_level: "high".to_string(),
        key_size: 1952,
        signature_size: Some(3293),
        ciphertext_overhead: None,
        performance_class: "medium".to_string(),
    }));

    algorithms.push(("dilithium5".to_string(), AlgorithmMeta {
        family: "dilithium".to_string(),
        variant: "dilithium5".to_string(),
        security_level: "maximum".to_string(),
        key_size: 2592,
        signature_size: Some(4595),
        ciphertext_overhead: None,
        performance_class: "slow".to_string(),
    }));

    // Add FALCON variants
    algorithms.push(("falcon512".to_string(), AlgorithmMeta {
        family: "falcon".to_string(),
        variant: "falcon512".to_string(),
        security_level: "medium".to_string(),
        key_size: 897,
        signature_size: Some(690),  // Average size (variable)
        ciphertext_overhead: None,
        performance_class: "medium".to_string(),
    }));

    algorithms.push(("falcon1024".to_string(), AlgorithmMeta {
        family: "falcon".to_string(),
        variant: "falcon1024".to_string(),
        security_level: "high".to_string(),
        key_size: 1793,
        signature_size: Some(1330),  // Average size (variable)
        ciphertext_overhead: None,
        performance_class: "slow".to_string(),
    }));

    Ok(algorithms)
}

/// Generate a new key pair for specified algorithm
#[rustler::nif]
fn generate_keypair(algorithm: String) -> NifResult<(Binary, Binary)> {
    let keypair = match algorithm.as_str() {
        "kyber512" => kyber::generate_keypair_512()?,
        "kyber768" => kyber::generate_keypair_768()?,
        "kyber1024" => kyber::generate_keypair_1024()?,
        "dilithium2" => dilithium::generate_keypair_2()?,
        "dilithium3" => dilithium::generate_keypair_3()?,
        "dilithium5" => dilithium::generate_keypair_5()?,
        "falcon512" => falcon::generate_keypair_512()?,
        "falcon1024" => falcon::generate_keypair_1024()?,
        _ => return Err(rustler::Error::Atom("invalid_algorithm")),
    };

    let mut public_binary = NewBinary::new(keypair.public_key.len());
    public_binary.as_mut_slice().copy_from_slice(&keypair.public_key);

    let mut private_binary = NewBinary::new(keypair.private_key.len());
    private_binary.as_mut_slice().copy_from_slice(&keypair.private_key);

    Ok((public_binary.into(), private_binary.into()))
}

/// Encrypt data using post-quantum key encapsulation
#[rustler::nif]
fn encrypt(algorithm: String, public_key: Binary, plaintext: Binary) -> NifResult<(Binary, Binary)> {
    let result = match algorithm.as_str() {
        "kyber512" => kyber::encrypt_512(&public_key, &plaintext)?,
        "kyber768" => kyber::encrypt_768(&public_key, &plaintext)?,
        "kyber1024" => kyber::encrypt_1024(&public_key, &plaintext)?,
        _ => return Err(rustler::Error::Atom("invalid_algorithm")),
    };

    let mut ciphertext_binary = NewBinary::new(result.ciphertext.len());
    ciphertext_binary.as_mut_slice().copy_from_slice(&result.ciphertext);

    let shared_secret = result.shared_secret.unwrap_or_default();
    let mut secret_binary = NewBinary::new(shared_secret.len());
    secret_binary.as_mut_slice().copy_from_slice(&shared_secret);

    Ok((ciphertext_binary.into(), secret_binary.into()))
}

/// Decrypt data using post-quantum key encapsulation
#[rustler::nif]
fn decrypt(algorithm: String, private_key: Binary, ciphertext: Binary) -> NifResult<Binary> {
    let plaintext = match algorithm.as_str() {
        "kyber512" => kyber::decrypt_512(&private_key, &ciphertext)?,
        "kyber768" => kyber::decrypt_768(&private_key, &ciphertext)?,
        "kyber1024" => kyber::decrypt_1024(&private_key, &ciphertext)?,
        _ => return Err(rustler::Error::Atom("invalid_algorithm")),
    };

    let mut result_binary = NewBinary::new(plaintext.len());
    result_binary.as_mut_slice().copy_from_slice(&plaintext);

    Ok(result_binary.into())
}

/// Sign data using post-quantum signatures
#[rustler::nif]
fn sign(algorithm: String, private_key: Binary, message: Binary) -> NifResult<Binary> {
    let signature = match algorithm.as_str() {
        "dilithium2" => dilithium::sign_2(&private_key, &message)?,
        "dilithium3" => dilithium::sign_3(&private_key, &message)?,
        "dilithium5" => dilithium::sign_5(&private_key, &message)?,
        "falcon512" => falcon::sign_512(&private_key, &message)?,
        "falcon1024" => falcon::sign_1024(&private_key, &message)?,
        _ => return Err(rustler::Error::Atom("invalid_algorithm")),
    };

    let mut result_binary = NewBinary::new(signature.len());
    result_binary.as_mut_slice().copy_from_slice(&signature);

    Ok(result_binary.into())
}

/// Verify signature using post-quantum signatures
#[rustler::nif]
fn verify(algorithm: String, public_key: Binary, message: Binary, signature: Binary) -> NifResult<bool> {
    let valid = match algorithm.as_str() {
        "dilithium2" => dilithium::verify_2(&public_key, &message, &signature)?,
        "dilithium3" => dilithium::verify_3(&public_key, &message, &signature)?,
        "dilithium5" => dilithium::verify_5(&public_key, &message, &signature)?,
        "falcon512" => falcon::verify_512(&public_key, &message, &signature)?,
        "falcon1024" => falcon::verify_1024(&public_key, &message, &signature)?,
        _ => return Err(rustler::Error::Atom("invalid_algorithm")),
    };

    Ok(valid)
}

/// Benchmark algorithm performance
#[rustler::nif]
fn benchmark_algorithm(algorithm: String, iterations: u32) -> NifResult<HashMap<String, u64>> {
    use std::time::Instant;

    let mut results = HashMap::new();

    // Key generation benchmark
    let start = Instant::now();
    for _ in 0..iterations {
        let _ = generate_keypair(algorithm.clone())?;
    }
    results.insert("keygen_ms".to_string(), start.elapsed().as_millis() as u64);

    // TODO: Add encryption/decryption/signing benchmarks

    Ok(results)
}

/// Get system entropy quality metrics
#[rustler::nif]
fn entropy_stats() -> NifResult<HashMap<String, u64>> {
    utils::get_entropy_stats()
}

// Register all NIF functions
rustler::init!(
    "Elixir.PrismaticQuantumSecurity.Native",
    [
        initialize,
        list_algorithms,
        generate_keypair,
        encrypt,
        decrypt,
        sign,
        verify,
        benchmark_algorithm,
        entropy_stats
    ]
);