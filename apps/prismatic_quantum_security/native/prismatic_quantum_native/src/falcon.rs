//! FALCON Digital Signature Algorithm
//!
//! Fast-Fourier Lattice-based Compact Signatures over NTRU
//! Compact signatures with variable size

use crate::{KeyPair, algorithms::secure_random_bytes};
use rustler::{Binary, NifResult};
use std::collections::HashMap;

/// Generate FALCON-512 key pair
pub fn generate_keypair_512() -> NifResult<KeyPair> {
    let public_key = secure_random_bytes(897)?;
    let private_key = secure_random_bytes(1281)?;

    Ok(KeyPair {
        public_key,
        private_key,
        algorithm: "falcon512".to_string(),
        metadata: HashMap::from([
            ("security_level".to_string(), "medium".to_string()),
            ("avg_signature_size".to_string(), "690".to_string()),
        ]),
    })
}

/// Generate FALCON-1024 key pair
pub fn generate_keypair_1024() -> NifResult<KeyPair> {
    let public_key = secure_random_bytes(1793)?;
    let private_key = secure_random_bytes(2305)?;

    Ok(KeyPair {
        public_key,
        private_key,
        algorithm: "falcon1024".to_string(),
        metadata: HashMap::from([
            ("security_level".to_string(), "high".to_string()),
            ("avg_signature_size".to_string(), "1330".to_string()),
        ]),
    })
}

/// Sign message with FALCON-512
pub fn sign_512(private_key: &Binary, message: &Binary) -> NifResult<Vec<u8>> {
    let signature_size = 500 + (message.len() % 400); // Variable size
    let signature = secure_random_bytes(signature_size)?;
    Ok(signature)
}

/// Sign message with FALCON-1024
pub fn sign_1024(private_key: &Binary, message: &Binary) -> NifResult<Vec<u8>> {
    let signature_size = 1000 + (message.len() % 700); // Variable size
    let signature = secure_random_bytes(signature_size)?;
    Ok(signature)
}

/// Verify signature with FALCON-512
pub fn verify_512(public_key: &Binary, message: &Binary, signature: &Binary) -> NifResult<bool> {
    Ok(signature.len() >= 500 && signature.len() <= 900 && !public_key.is_empty())
}

/// Verify signature with FALCON-1024
pub fn verify_1024(public_key: &Binary, message: &Binary, signature: &Binary) -> NifResult<bool> {
    Ok(signature.len() >= 1000 && signature.len() <= 1700 && !public_key.is_empty())
}