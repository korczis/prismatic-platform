#!/usr/bin/env python3
"""
AI Drift Test Case Generator for Mega Validation (No NumPy version)
Generates 10,000+ test cases with controlled drift patterns
"""

import json
import random
import math
from datetime import datetime, timedelta
import argparse
import sys

# Set deterministic seed for reproducibility
def set_seed(seed):
    """Set seed for random generators"""
    random.seed(seed)

def normal_distribution_samples(mu, sigma, n):
    """Generate samples from normal distribution using Box-Muller transform"""
    samples = []
    for _ in range(n):
        # Box-Muller transform for generating normal distribution
        u1 = random.random()
        u2 = random.random()
        z0 = math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
        sample = mu + sigma * z0
        samples.append(sample)
    return samples

def calculate_stats(samples):
    """Calculate basic statistics for samples"""
    if not samples:
        return {"mean": 0, "std": 0, "min": 0, "max": 0, "count": 0}

    n = len(samples)
    mean = sum(samples) / n

    # Calculate standard deviation
    variance = sum((x - mean) ** 2 for x in samples) / n
    std = math.sqrt(variance)

    return {
        "mean": mean,
        "std": std,
        "min": min(samples),
        "max": max(samples),
        "count": n
    }

def generate_baseline(mu=100, sigma=10, n=200):
    """Generate baseline distribution samples"""
    return normal_distribution_samples(mu, sigma, n)

def generate_no_drift(baseline_mu, baseline_sigma, n):
    """Generate samples from same distribution (no drift)"""
    return normal_distribution_samples(baseline_mu, baseline_sigma, n)

def generate_mean_shift(baseline_mu, baseline_sigma, shift_factor, n):
    """Generate samples with mean shift (drift in location)"""
    shifted_mu = baseline_mu + (shift_factor * baseline_sigma)
    return normal_distribution_samples(shifted_mu, baseline_sigma, n)

def generate_variance_shift(baseline_mu, baseline_sigma, scale_factor, n):
    """Generate samples with variance shift (drift in spread)"""
    shifted_sigma = baseline_sigma * scale_factor
    return normal_distribution_samples(baseline_mu, shifted_sigma, n)

def generate_degenerate():
    """Generate degenerate case (zero variance)"""
    return [100.0] * 10  # All same value

def generate_mixed_drift(baseline_mu, baseline_sigma, mean_shift, var_scale, n):
    """Generate samples with both mean and variance shifts"""
    shifted_mu = baseline_mu + (mean_shift * baseline_sigma)
    shifted_sigma = baseline_sigma * var_scale
    return normal_distribution_samples(shifted_mu, shifted_sigma, n)

def create_test_case(case_type, baseline_params, test_params, case_id, tenant_id="default", system_id="test_system"):
    """Create a single test case with metadata"""

    # Generate baseline samples
    baseline_samples = generate_baseline(
        baseline_params["mu"],
        baseline_params["sigma"],
        baseline_params["n"]
    )

    # Generate test samples based on case type
    if case_type == "NO_DRIFT":
        test_samples = generate_no_drift(
            baseline_params["mu"],
            baseline_params["sigma"],
            test_params["n"]
        )
        expected_drift = False
        drift_magnitude = 0.0

    elif case_type == "MEAN_SHIFT":
        test_samples = generate_mean_shift(
            baseline_params["mu"],
            baseline_params["sigma"],
            test_params["shift_factor"],
            test_params["n"]
        )
        expected_drift = abs(test_params["shift_factor"]) >= 3.0  # 3 sigma rule
        drift_magnitude = abs(test_params["shift_factor"]) / 10.0  # Normalized

    elif case_type == "VAR_SHIFT":
        test_samples = generate_variance_shift(
            baseline_params["mu"],
            baseline_params["sigma"],
            test_params["scale_factor"],
            test_params["n"]
        )
        expected_drift = abs(test_params["scale_factor"] - 1.0) >= 0.5
        drift_magnitude = abs(test_params["scale_factor"] - 1.0) / 2.0

    elif case_type == "MIXED_DRIFT":
        test_samples = generate_mixed_drift(
            baseline_params["mu"],
            baseline_params["sigma"],
            test_params["mean_shift"],
            test_params["var_scale"],
            test_params["n"]
        )
        expected_drift = True
        drift_magnitude = max(
            abs(test_params["mean_shift"]) / 10.0,
            abs(test_params["var_scale"] - 1.0) / 2.0
        )

    elif case_type == "DEGENERATE":
        baseline_samples = generate_degenerate()
        test_samples = generate_degenerate()
        expected_drift = False
        drift_magnitude = 0.0

    else:
        raise ValueError(f"Unknown case type: {case_type}")

    # Calculate actual statistics for validation
    baseline_stats = calculate_stats(baseline_samples)
    test_stats = calculate_stats(test_samples)

    # Build the test case
    now = datetime.utcnow()

    return {
        "case_id": case_id,
        "case_type": case_type,
        "tenant_id": tenant_id,
        "system_id": f"{system_id}_{case_id}",
        "baseline": {
            "samples": baseline_samples,
            "stats": baseline_stats,
            "params": baseline_params
        },
        "test": {
            "samples": test_samples,
            "stats": test_stats,
            "params": test_params
        },
        "expected": {
            "drift": expected_drift,
            "magnitude": drift_magnitude,
            "confidence_min": 0.8 if expected_drift else 0.0,
            "confidence_max": 1.0 if expected_drift else 0.2
        },
        "metadata": {
            "generated_at": now.isoformat() + "Z",
            "seed": case_id,
            "profile": "balanced"  # Can be: strict, balanced, lenient
        }
    }

def generate_test_suite(n_cases=10000, seed=1337):
    """Generate complete test suite with various drift patterns"""
    set_seed(seed)

    cases = []
    case_id = 0

    # Configuration for different test scenarios
    baseline_configs = [
        {"mu": 100, "sigma": 10, "n": 50},    # Small baseline
        {"mu": 100, "sigma": 10, "n": 200},   # Medium baseline
        {"mu": 100, "sigma": 10, "n": 1000},  # Large baseline
        {"mu": 0, "sigma": 1, "n": 200},      # Standard normal
        {"mu": 50, "sigma": 25, "n": 200},    # High variance
    ]

    # NO_DRIFT cases (30% - should have very low FPR)
    n_no_drift = int(n_cases * 0.30)
    for i in range(n_no_drift):
        base_config = random.choice(baseline_configs)
        test_config = {"n": random.choice([50, 100, 200, 500])}

        case = create_test_case(
            "NO_DRIFT",
            base_config,
            test_config,
            f"no_drift_{case_id:06d}"
        )
        cases.append(case)
        case_id += 1

    # MEAN_SHIFT cases (30% - varying magnitudes)
    n_mean_shift = int(n_cases * 0.30)
    mean_shifts = [0.5, 1.0, 2.0, 3.0, 5.0, 10.0, 20.0]  # In units of sigma

    for i in range(n_mean_shift):
        base_config = random.choice(baseline_configs)
        test_config = {
            "n": random.choice([50, 100, 200, 500]),
            "shift_factor": random.choice(mean_shifts)
        }

        case = create_test_case(
            "MEAN_SHIFT",
            base_config,
            test_config,
            f"mean_shift_{case_id:06d}"
        )
        cases.append(case)
        case_id += 1

    # VAR_SHIFT cases (30% - varying scales)
    n_var_shift = int(n_cases * 0.30)
    var_scales = [0.5, 0.7, 1.2, 1.5, 2.0, 3.0, 5.0]

    for i in range(n_var_shift):
        base_config = random.choice(baseline_configs)
        test_config = {
            "n": random.choice([50, 100, 200, 500]),
            "scale_factor": random.choice(var_scales)
        }

        case = create_test_case(
            "VAR_SHIFT",
            base_config,
            test_config,
            f"var_shift_{case_id:06d}"
        )
        cases.append(case)
        case_id += 1

    # MIXED_DRIFT cases (8% - both mean and variance shifts)
    n_mixed = int(n_cases * 0.08)

    for i in range(n_mixed):
        base_config = random.choice(baseline_configs)
        test_config = {
            "n": random.choice([50, 100, 200, 500]),
            "mean_shift": random.choice([1.0, 2.0, 3.0, 5.0]),
            "var_scale": random.choice([0.5, 1.5, 2.0, 3.0])
        }

        case = create_test_case(
            "MIXED_DRIFT",
            base_config,
            test_config,
            f"mixed_drift_{case_id:06d}"
        )
        cases.append(case)
        case_id += 1

    # DEGENERATE cases (2% - edge cases)
    n_degenerate = n_cases - len(cases)  # Fill remaining with degenerate

    for i in range(n_degenerate):
        case = create_test_case(
            "DEGENERATE",
            {"mu": 100, "sigma": 0, "n": 10},
            {},
            f"degenerate_{case_id:06d}"
        )
        cases.append(case)
        case_id += 1

    return cases

def main():
    parser = argparse.ArgumentParser(description="Generate AI Drift test cases")
    parser.add_argument("--out", default="artifacts/ai_drift_cases.jsonl",
                        help="Output file path")
    parser.add_argument("--n", type=int, default=10000,
                        help="Number of test cases to generate")
    parser.add_argument("--seed", type=int, default=1337,
                        help="Random seed for reproducibility")
    parser.add_argument("--compact", action="store_true",
                        help="Compact JSON output (no samples, only stats)")

    args = parser.parse_args()

    print(f"Generating {args.n} test cases with seed {args.seed}...")
    cases = generate_test_suite(args.n, args.seed)

    # Write to JSONL file
    with open(args.out, "w") as f:
        for case in cases:
            if args.compact:
                # Remove samples for compact output
                compact_case = case.copy()
                compact_case["baseline"].pop("samples", None)
                compact_case["test"].pop("samples", None)
                f.write(json.dumps(compact_case) + "\n")
            else:
                f.write(json.dumps(case) + "\n")

    # Print summary statistics
    print(f"\nGenerated {len(cases)} test cases:")
    print(f"  NO_DRIFT:    {sum(1 for c in cases if c['case_type'] == 'NO_DRIFT')}")
    print(f"  MEAN_SHIFT:  {sum(1 for c in cases if c['case_type'] == 'MEAN_SHIFT')}")
    print(f"  VAR_SHIFT:   {sum(1 for c in cases if c['case_type'] == 'VAR_SHIFT')}")
    print(f"  MIXED_DRIFT: {sum(1 for c in cases if c['case_type'] == 'MIXED_DRIFT')}")
    print(f"  DEGENERATE:  {sum(1 for c in cases if c['case_type'] == 'DEGENERATE')}")
    print(f"\nOutput written to: {args.out}")

    return 0

if __name__ == "__main__":
    sys.exit(main())