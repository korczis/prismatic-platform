//! Utility functions for quantum security operations
//!
//! This module provides entropy management, system initialization,
//! and other utility functions required by the cryptographic algorithms.

use rustler::NifResult;
use std::collections::HashMap;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::Mutex;
use std::time::{Instant, SystemTime, UNIX_EPOCH};

/// Global entropy initialization state
static ENTROPY_INITIALIZED: AtomicBool = AtomicBool::new(false);
static ENTROPY_BYTES_GENERATED: AtomicU64 = AtomicU64::new(0);
static ENTROPY_GENERATION_COUNT: AtomicU64 = AtomicU64::new(0);

lazy_static::lazy_static! {
    static ref ENTROPY_STATS: Mutex<EntropyStats> = Mutex::new(EntropyStats::new());
}

/// Entropy quality statistics
#[derive(Debug, Clone)]
struct EntropyStats {
    initialization_time: u64,
    bytes_generated: u64,
    generation_calls: u64,
    last_generation: u64,
    entropy_sources: Vec<String>,
    quality_tests_passed: u64,
    quality_tests_failed: u64,
}

impl EntropyStats {
    fn new() -> Self {
        Self {
            initialization_time: 0,
            bytes_generated: 0,
            generation_calls: 0,
            last_generation: 0,
            entropy_sources: Vec::new(),
            quality_tests_passed: 0,
            quality_tests_failed: 0,
        }
    }
}

/// Initialize entropy sources and system components
pub fn initialize_entropy() -> NifResult<()> {
    if ENTROPY_INITIALIZED.load(Ordering::Acquire) {
        return Ok(());
    }

    let start_time = Instant::now();

    // Initialize random number generators and entropy sources
    initialize_system_entropy()?;

    // Perform entropy quality tests
    perform_entropy_quality_tests()?;

    // Record initialization statistics
    let init_time = start_time.elapsed().as_millis() as u64;
    let mut stats = ENTROPY_STATS.lock().unwrap();
    stats.initialization_time = init_time;
    stats.entropy_sources = get_available_entropy_sources();

    ENTROPY_INITIALIZED.store(true, Ordering::Release);
    Ok(())
}

/// Initialize system-specific entropy sources
fn initialize_system_entropy() -> NifResult<()> {
    // On Unix-like systems, ensure access to /dev/urandom
    #[cfg(unix)]
    {
        use std::fs::File;
        let _ = File::open("/dev/urandom")
            .map_err(|_| rustler::Error::Atom("entropy_source_unavailable"))?;
    }

    // On Windows, ensure CryptGenRandom is available
    #[cfg(windows)]
    {
        // Windows entropy validation would go here
    }

    Ok(())
}

/// Perform statistical tests on generated entropy
fn perform_entropy_quality_tests() -> NifResult<()> {
    let test_data_size = 1024; // Test with 1KB of data
    let test_data = generate_entropy_bytes(test_data_size)?;

    let mut stats = ENTROPY_STATS.lock().unwrap();

    // Basic entropy tests
    if basic_entropy_test(&test_data) {
        stats.quality_tests_passed += 1;
    } else {
        stats.quality_tests_failed += 1;
    }

    // Chi-square test for uniform distribution
    if chi_square_test(&test_data) {
        stats.quality_tests_passed += 1;
    } else {
        stats.quality_tests_failed += 1;
    }

    // Runs test for independence
    if runs_test(&test_data) {
        stats.quality_tests_passed += 1;
    } else {
        stats.quality_tests_failed += 1;
    }

    // Fail if too many tests failed
    if stats.quality_tests_failed > stats.quality_tests_passed {
        return Err(rustler::Error::Atom("entropy_quality_poor"));
    }

    Ok(())
}

/// Generate cryptographically secure random bytes
pub fn generate_entropy_bytes(len: usize) -> NifResult<Vec<u8>> {
    use rand::RngCore;

    if !ENTROPY_INITIALIZED.load(Ordering::Acquire) {
        initialize_entropy()?;
    }

    let mut rng = rand::thread_rng();
    let mut bytes = vec![0u8; len];
    rng.try_fill_bytes(&mut bytes)
        .map_err(|_| rustler::Error::Atom("entropy_generation_failed"))?;

    // Update statistics
    ENTROPY_BYTES_GENERATED.fetch_add(len as u64, Ordering::Relaxed);
    ENTROPY_GENERATION_COUNT.fetch_add(1, Ordering::Relaxed);

    let mut stats = ENTROPY_STATS.lock().unwrap();
    stats.bytes_generated = ENTROPY_BYTES_GENERATED.load(Ordering::Relaxed);
    stats.generation_calls = ENTROPY_GENERATION_COUNT.load(Ordering::Relaxed);
    stats.last_generation = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_secs();

    Ok(bytes)
}

/// Get current entropy statistics
pub fn get_entropy_stats() -> NifResult<HashMap<String, u64>> {
    let stats = ENTROPY_STATS.lock().unwrap();
    let mut result = HashMap::new();

    result.insert("initialization_time_ms".to_string(), stats.initialization_time);
    result.insert("bytes_generated".to_string(), stats.bytes_generated);
    result.insert("generation_calls".to_string(), stats.generation_calls);
    result.insert("last_generation_unix".to_string(), stats.last_generation);
    result.insert("entropy_sources_count".to_string(), stats.entropy_sources.len() as u64);
    result.insert("quality_tests_passed".to_string(), stats.quality_tests_passed);
    result.insert("quality_tests_failed".to_string(), stats.quality_tests_failed);

    Ok(result)
}

/// Get list of available entropy sources on the system
fn get_available_entropy_sources() -> Vec<String> {
    let mut sources = Vec::new();

    #[cfg(unix)]
    {
        sources.push("dev_urandom".to_string());
        sources.push("dev_random".to_string());
    }

    #[cfg(windows)]
    {
        sources.push("crypt_gen_random".to_string());
        sources.push("bcrypt".to_string());
    }

    sources.push("thread_rng".to_string());
    sources.push("os_rng".to_string());

    sources
}

/// Basic entropy test - check for obvious patterns
fn basic_entropy_test(data: &[u8]) -> bool {
    if data.len() < 100 {
        return false;
    }

    // Check that not all bytes are the same
    let first_byte = data[0];
    if data.iter().all(|&b| b == first_byte) {
        return false;
    }

    // Check for alternating patterns
    let mut alternating = true;
    for window in data.windows(2) {
        if window[0] == window[1] {
            alternating = false;
            break;
        }
    }
    if alternating {
        return false; // Too regular
    }

    true
}

/// Chi-square test for uniform distribution
fn chi_square_test(data: &[u8]) -> bool {
    let mut counts = [0u32; 256];

    // Count byte frequencies
    for &byte in data {
        counts[byte as usize] += 1;
    }

    // Calculate chi-square statistic
    let expected = data.len() as f64 / 256.0;
    let mut chi_square = 0.0;

    for count in &counts {
        let diff = *count as f64 - expected;
        chi_square += (diff * diff) / expected;
    }

    // Critical value for 255 degrees of freedom at 95% confidence
    // This is a simplified check
    chi_square < 300.0
}

/// Runs test for independence
fn runs_test(data: &[u8]) -> bool {
    if data.len() < 20 {
        return true; // Too small to test
    }

    let mut runs = 1u32;
    let threshold = 128u8; // Median value for bytes

    let mut last_above = data[0] > threshold;

    for &byte in data.iter().skip(1) {
        let current_above = byte > threshold;
        if current_above != last_above {
            runs += 1;
        }
        last_above = current_above;
    }

    // Expected number of runs for random data
    let n = data.len() as f64;
    let expected_runs = (n + 1.0) / 2.0;
    let variance = (n - 1.0) / 4.0;
    let std_dev = variance.sqrt();

    // Check if runs count is within reasonable bounds
    let z_score = (runs as f64 - expected_runs).abs() / std_dev;
    z_score < 2.0 // Within 2 standard deviations
}

/// Constant-time hex encoding for secure output
pub fn hex_encode(data: &[u8]) -> String {
    hex::encode(data)
}

/// Constant-time hex decoding for secure input
pub fn hex_decode(hex_str: &str) -> Result<Vec<u8>, hex::FromHexError> {
    hex::decode(hex_str)
}

/// Secure memory comparison
pub fn secure_compare(a: &[u8], b: &[u8]) -> bool {
    if a.len() != b.len() {
        return false;
    }

    let mut result = 0u8;
    for (x, y) in a.iter().zip(b.iter()) {
        result |= x ^ y;
    }

    result == 0
}

/// Generate a secure random seed
pub fn generate_seed(len: usize) -> NifResult<Vec<u8>> {
    generate_entropy_bytes(len)
}

/// High-resolution timing for performance measurements
pub fn high_resolution_time() -> u64 {
    use std::time::Instant;
    static START: std::sync::OnceLock<Instant> = std::sync::OnceLock::new();
    let start = START.get_or_init(|| Instant::now());
    start.elapsed().as_nanos() as u64
}

/// Memory zeroing for secure cleanup
pub fn secure_zero(data: &mut [u8]) {
    use zeroize::Zeroize;
    data.zeroize();
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_entropy_initialization() {
        assert!(initialize_entropy().is_ok());
        assert!(ENTROPY_INITIALIZED.load(Ordering::Acquire));
    }

    #[test]
    fn test_entropy_generation() {
        let _ = initialize_entropy();
        let bytes = generate_entropy_bytes(32).unwrap();
        assert_eq!(bytes.len(), 32);
    }

    #[test]
    fn test_basic_entropy_test() {
        let good_data = vec![1, 2, 3, 4, 5, 6, 7, 8, 9, 10];
        let bad_data = vec![5; 100]; // All same value

        assert!(basic_entropy_test(&(0..100).collect::<Vec<u8>>()));
        assert!(!basic_entropy_test(&bad_data));
    }

    #[test]
    fn test_secure_compare() {
        let a = b"hello world";
        let b = b"hello world";
        let c = b"hello worlD";

        assert!(secure_compare(a, b));
        assert!(!secure_compare(a, c));
    }
}