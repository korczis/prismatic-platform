//! Quantum Crypto NIF - Post-Quantum Cryptographic Algorithm Implementation
//!
//! Provides Rust NIFs for NIST post-quantum cryptographic algorithms:
//! - CRYSTALS-Kyber: Key Encapsulation Mechanism
//! - CRYSTALS-Dilithium: Digital Signatures
//! - FALCON: Compact Signatures
//! - SPHINCS+: Hash-based Signatures

use rustler::{Atom, Binary, Env, NifResult, Term};
use lazy_static::lazy_static;
use std::collections::HashMap;
use std::sync::RwLock;

// Algorithm imports
use pqcrypto_kyber::kyber1024;
use pqcrypto_dilithium::dilithium5;
use pqcrypto_falcon::falcon1024;
use pqcrypto_sphincsplus::sphincssha2256fsimple;

// Performance tracking
lazy_static! {
    static ref PERFORMANCE_METRICS: RwLock<HashMap<String, PerformanceMetric>> = RwLock::new(HashMap::new());
}

#[derive(Clone, Debug)]
struct PerformanceMetric {
    operation_count: u64,
    total_time_ns: u64,
    average_time_ns: u64,
    last_updated: std::time::SystemTime,
}

// Atoms for return values
rustler::atoms! {
    ok,
    error,
    invalid_input,
    algorithm_error,
    performance_degraded
}

/// Initialize the quantum crypto NIF
#[rustler::nif]
fn init() -> NifResult<Atom> {
    // Initialize performance tracking
    let mut metrics = PERFORMANCE_METRICS.write().unwrap();
    metrics.insert("kyber_keygen".to_string(), PerformanceMetric::new());
    metrics.insert("kyber_encaps".to_string(), PerformanceMetric::new());
    metrics.insert("kyber_decaps".to_string(), PerformanceMetric::new());
    metrics.insert("dilithium_keygen".to_string(), PerformanceMetric::new());
    metrics.insert("dilithium_sign".to_string(), PerformanceMetric::new());
    metrics.insert("dilithium_verify".to_string(), PerformanceMetric::new());

    Ok(ok())
}

/// CRYSTALS-Kyber Key Generation
#[rustler::nif]
fn kyber_keygen<'a>(env: Env<'a>) -> NifResult<Term<'a>> {
    let start_time = std::time::Instant::now();

    let (pk, sk) = kyber1024::keypair();

    // Track performance
    track_performance("kyber_keygen", start_time.elapsed());

    Ok((ok(), pk.as_bytes(), sk.as_bytes()).encode(env))
}

/// CRYSTALS-Kyber Encapsulation
#[rustler::nif]
fn kyber_encaps<'a>(env: Env<'a>, public_key: Binary) -> NifResult<Term<'a>> {
    let start_time = std::time::Instant::now();

    if public_key.len() != kyber1024::public_key_bytes() {
        return Ok((error(), invalid_input()).encode(env));
    }

    let pk = kyber1024::PublicKey::from_bytes(&public_key[..])
        .map_err(|_| rustler::Error::BadArg)?;

    let (ss, ct) = kyber1024::encapsulate(&pk);

    // Track performance
    track_performance("kyber_encaps", start_time.elapsed());

    Ok((ok(), ct.as_bytes(), ss.as_bytes()).encode(env))
}

/// CRYSTALS-Kyber Decapsulation
#[rustler::nif]
fn kyber_decaps<'a>(env: Env<'a>, ciphertext: Binary, secret_key: Binary) -> NifResult<Term<'a>> {
    let start_time = std::time::Instant::now();

    if ciphertext.len() != kyber1024::ciphertext_bytes() ||
       secret_key.len() != kyber1024::secret_key_bytes() {
        return Ok((error(), invalid_input()).encode(env));
    }

    let ct = kyber1024::Ciphertext::from_bytes(&ciphertext[..])
        .map_err(|_| rustler::Error::BadArg)?;
    let sk = kyber1024::SecretKey::from_bytes(&secret_key[..])
        .map_err(|_| rustler::Error::BadArg)?;

    let ss = kyber1024::decapsulate(&ct, &sk);

    // Track performance
    track_performance("kyber_decaps", start_time.elapsed());

    Ok((ok(), ss.as_bytes()).encode(env))
}

/// CRYSTALS-Dilithium Key Generation
#[rustler::nif]
fn dilithium_keygen<'a>(env: Env<'a>) -> NifResult<Term<'a>> {
    let start_time = std::time::Instant::now();

    let (pk, sk) = dilithium5::keypair();

    // Track performance
    track_performance("dilithium_keygen", start_time.elapsed());

    Ok((ok(), pk.as_bytes(), sk.as_bytes()).encode(env))
}

/// CRYSTALS-Dilithium Signing
#[rustler::nif]
fn dilithium_sign<'a>(env: Env<'a>, message: Binary, secret_key: Binary) -> NifResult<Term<'a>> {
    let start_time = std::time::Instant::now();

    if secret_key.len() != dilithium5::secret_key_bytes() {
        return Ok((error(), invalid_input()).encode(env));
    }

    let sk = dilithium5::SecretKey::from_bytes(&secret_key[..])
        .map_err(|_| rustler::Error::BadArg)?;

    let signature = dilithium5::sign(&message[..], &sk);

    // Track performance
    track_performance("dilithium_sign", start_time.elapsed());

    Ok((ok(), signature.as_bytes()).encode(env))
}

/// CRYSTALS-Dilithium Verification
#[rustler::nif]
fn dilithium_verify<'a>(env: Env<'a>, signature: Binary, message: Binary, public_key: Binary) -> NifResult<Term<'a>> {
    let start_time = std::time::Instant::now();

    if signature.len() != dilithium5::signature_bytes() ||
       public_key.len() != dilithium5::public_key_bytes() {
        return Ok((error(), invalid_input()).encode(env));
    }

    let sig = dilithium5::Signature::from_bytes(&signature[..])
        .map_err(|_| rustler::Error::BadArg)?;
    let pk = dilithium5::PublicKey::from_bytes(&public_key[..])
        .map_err(|_| rustler::Error::BadArg)?;

    let valid = dilithium5::verify(&sig, &message[..], &pk).is_ok();

    // Track performance
    track_performance("dilithium_verify", start_time.elapsed());

    Ok((ok(), valid).encode(env))
}

/// FALCON Key Generation
#[rustler::nif]
fn falcon_keygen<'a>(env: Env<'a>) -> NifResult<Term<'a>> {
    let start_time = std::time::Instant::now();

    let (pk, sk) = falcon1024::keypair();

    // Track performance
    track_performance("falcon_keygen", start_time.elapsed());

    Ok((ok(), pk.as_bytes(), sk.as_bytes()).encode(env))
}

/// FALCON Signing
#[rustler::nif]
fn falcon_sign<'a>(env: Env<'a>, message: Binary, secret_key: Binary) -> NifResult<Term<'a>> {
    let start_time = std::time::Instant::now();

    if secret_key.len() != falcon1024::secret_key_bytes() {
        return Ok((error(), invalid_input()).encode(env));
    }

    let sk = falcon1024::SecretKey::from_bytes(&secret_key[..])
        .map_err(|_| rustler::Error::BadArg)?;

    let signature = falcon1024::sign(&message[..], &sk);

    // Track performance
    track_performance("falcon_sign", start_time.elapsed());

    Ok((ok(), signature.as_bytes()).encode(env))
}

/// FALCON Verification
#[rustler::nif]
fn falcon_verify<'a>(env: Env<'a>, signature: Binary, message: Binary, public_key: Binary) -> NifResult<Term<'a>> {
    let start_time = std::time::Instant::now();

    if public_key.len() != falcon1024::public_key_bytes() {
        return Ok((error(), invalid_input()).encode(env));
    }

    let sig = falcon1024::Signature::from_bytes(&signature[..])
        .map_err(|_| rustler::Error::BadArg)?;
    let pk = falcon1024::PublicKey::from_bytes(&public_key[..])
        .map_err(|_| rustler::Error::BadArg)?;

    let valid = falcon1024::verify(&sig, &message[..], &pk).is_ok();

    // Track performance
    track_performance("falcon_verify", start_time.elapsed());

    Ok((ok(), valid).encode(env))
}

/// SPHINCS+ Key Generation
#[rustler::nif]
fn sphincs_keygen<'a>(env: Env<'a>) -> NifResult<Term<'a>> {
    let start_time = std::time::Instant::now();

    let (pk, sk) = sphincssha2256fsimple::keypair();

    // Track performance
    track_performance("sphincs_keygen", start_time.elapsed());

    Ok((ok(), pk.as_bytes(), sk.as_bytes()).encode(env))
}

/// SPHINCS+ Signing
#[rustler::nif]
fn sphincs_sign<'a>(env: Env<'a>, message: Binary, secret_key: Binary) -> NifResult<Term<'a>> {
    let start_time = std::time::Instant::now();

    if secret_key.len() != sphincssha2256fsimple::secret_key_bytes() {
        return Ok((error(), invalid_input()).encode(env));
    }

    let sk = sphincssha2256fsimple::SecretKey::from_bytes(&secret_key[..])
        .map_err(|_| rustler::Error::BadArg)?;

    let signature = sphincssha2256fsimple::sign(&message[..], &sk);

    // Track performance
    track_performance("sphincs_sign", start_time.elapsed());

    Ok((ok(), signature.as_bytes()).encode(env))
}

/// SPHINCS+ Verification
#[rustler::nif]
fn sphincs_verify<'a>(env: Env<'a>, signature: Binary, message: Binary, public_key: Binary) -> NifResult<Term<'a>> {
    let start_time = std::time::Instant::now();

    if public_key.len() != sphincssha2256fsimple::public_key_bytes() {
        return Ok((error(), invalid_input()).encode(env));
    }

    let sig = sphincssha2256fsimple::Signature::from_bytes(&signature[..])
        .map_err(|_| rustler::Error::BadArg)?;
    let pk = sphincssha2256fsimple::PublicKey::from_bytes(&public_key[..])
        .map_err(|_| rustler::Error::BadArg)?;

    let valid = sphincssha2256fsimple::verify(&sig, &message[..], &pk).is_ok();

    // Track performance
    track_performance("sphincs_verify", start_time.elapsed());

    Ok((ok(), valid).encode(env))
}

/// Get performance metrics for all algorithms
#[rustler::nif]
fn get_performance_metrics<'a>(env: Env<'a>) -> NifResult<Term<'a>> {
    let metrics = PERFORMANCE_METRICS.read().unwrap();
    let mut result = Vec::new();

    for (operation, metric) in metrics.iter() {
        result.push((operation.clone(), metric.to_tuple()));
    }

    Ok(result.encode(env))
}

/// Validate quantum resistance level of algorithms
#[rustler::nif]
fn validate_quantum_resistance<'a>(env: Env<'a>) -> NifResult<Term<'a>> {
    // Return quantum security levels for each algorithm
    let resistance_levels = vec![
        ("kyber1024".to_string(), 256),
        ("dilithium5".to_string(), 256),
        ("falcon1024".to_string(), 256),
        ("sphincs_sha2_256f".to_string(), 256),
    ];

    Ok((ok(), resistance_levels).encode(env))
}

// Helper functions
impl PerformanceMetric {
    fn new() -> Self {
        Self {
            operation_count: 0,
            total_time_ns: 0,
            average_time_ns: 0,
            last_updated: std::time::SystemTime::now(),
        }
    }

    fn update(&mut self, duration: std::time::Duration) {
        self.operation_count += 1;
        self.total_time_ns += duration.as_nanos() as u64;
        self.average_time_ns = self.total_time_ns / self.operation_count;
        self.last_updated = std::time::SystemTime::now();
    }

    fn to_tuple(&self) -> (u64, u64, u64, u64) {
        (
            self.operation_count,
            self.total_time_ns,
            self.average_time_ns,
            self.last_updated.duration_since(std::time::UNIX_EPOCH)
                .unwrap_or(std::time::Duration::ZERO)
                .as_secs()
        )
    }
}

fn track_performance(operation: &str, duration: std::time::Duration) {
    if let Ok(mut metrics) = PERFORMANCE_METRICS.write() {
        if let Some(metric) = metrics.get_mut(operation) {
            metric.update(duration);
        }
    }
}

// Export NIFs
rustler::init!(
    "Elixir.Prismatic.QuantumSecurity.Algorithms",
    [
        init,
        kyber_keygen,
        kyber_encaps,
        kyber_decaps,
        dilithium_keygen,
        dilithium_sign,
        dilithium_verify,
        falcon_keygen,
        falcon_sign,
        falcon_verify,
        sphincs_keygen,
        sphincs_sign,
        sphincs_verify,
        get_performance_metrics,
        validate_quantum_resistance
    ]
);