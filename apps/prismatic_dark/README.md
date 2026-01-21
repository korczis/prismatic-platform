# Prismatic Dark

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Educational Surveillance Simulation System with Strict Ethical Constraints**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[OSINT Core](../prismatic_osint_core/README.md)** - OSINT foundation

---

⚠️ **IMPORTANT DISCLAIMER**: This system is designed for educational purposes only. It simulates surveillance and intelligence gathering techniques using 100% synthetic data with built-in ethical safeguards to prevent misuse.

## Purpose

PrismaticDark Reference provides a sandboxed environment for studying and understanding:
- Modern surveillance techniques and their implications
- Data correlation and analysis methods
- Privacy implications of mass data collection
- Ethical considerations in intelligence gathering
- Technical countermeasures and privacy protection

## Ethical Framework

### Core Principles
1. **Synthetic Data Only** - No real PII, no external connections to live systems
2. **Educational Purpose** - Learning about surveillance to understand and defend against it
3. **Transparency** - All data sources clearly marked as synthetic/educational
4. **Harm Prevention** - Technical safeguards prevent real-world application
5. **Privacy by Design** - Built-in protections against data leakage

### Technical Safeguards
- **Compile-time constraints** - System won't compile without ethical validations
- **Runtime validation** - Continuous monitoring for constraint violations
- **Network isolation** - No external network access in simulation mode
- **Data watermarking** - All synthetic data clearly marked as fake
- **Audit logging** - Complete activity logging for educational review

## Architecture

```
apps/prismatic_dark/
├── lib/
│   ├── prismatic_dark/
│   │   ├── ethics/           # Ethical constraint system
│   │   ├── sandbox/          # Isolation mechanisms
│   │   ├── synthetic/        # Synthetic data generation
│   │   ├── domain/           # Entity modeling (synthetic entities)
│   │   ├── ingest/           # Simulated data ingestion
│   │   ├── model/            # Analysis simulation
│   │   └── web/              # Educational dashboards
│   └── prismatic_dark.ex
├── test/
└── priv/
    ├── synthetic_datasets/   # Pre-generated synthetic data
    └── educational_content/  # Learning materials
```

## Core Modules

### Ethics Module (`PrismaticDark.Ethics`)
- Constraint validation and enforcement
- Ethical boundary checking
- Audit logging and compliance monitoring
- Harm prevention mechanisms

### Sandbox Module (`PrismaticDark.Sandbox`)
- Network isolation
- Filesystem isolation
- Process isolation
- Resource limitation

### Synthetic Module (`PrismaticDark.Synthetic`)
- Realistic but obviously fake data generation
- Watermarked synthetic entities
- Relationship modeling
- Communication simulation

### Domain Module (`PrismaticDark.Domain`)
- Synthetic person profiles
- Synthetic organization modeling
- Synthetic relationship networks
- Synthetic digital footprints

### Ingest Module (`PrismaticDark.Ingest`)
- Simulated OSINT collection
- Simulated SIGINT patterns
- Simulated FININT transactions
- Simulated GEOINT locations

### Model Module (`PrismaticDark.Model`)
- Entity resolution algorithms
- Link analysis techniques
- Pattern detection methods
- Risk assessment modeling

## Educational Use Cases

1. **Understanding Surveillance Techniques**
   - Learn how modern surveillance systems work
   - Understand data correlation methods
   - Study entity resolution algorithms

2. **Privacy Awareness**
   - See how personal data can be correlated
   - Understand tracking mechanisms
   - Learn about digital footprint analysis

3. **Countermeasure Development**
   - Test privacy protection techniques
   - Evaluate anonymization methods
   - Develop detection countermeasures

4. **Ethical Analysis**
   - Study implications of mass surveillance
   - Analyze ethical boundaries and violations
   - Understand consent and privacy principles

## Quick Start

```bash
# Install dependencies
mix deps.get

# Run ethical constraint validation
mix prismatic_dark.ethics.validate

# Generate synthetic dataset
mix prismatic_dark.synthetic.generate

# Start educational dashboard
mix phx.server
# Visit http://localhost:4000/dark/dashboard
```

## Commands

```bash
mix prismatic_dark.ethics.validate     # Validate all ethical constraints
mix prismatic_dark.sandbox.status      # Check sandbox isolation status
mix prismatic_dark.synthetic.generate  # Generate new synthetic dataset
mix prismatic_dark.synthetic.validate  # Validate synthetic data integrity
mix prismatic_dark.ingest.simulate     # Run simulated data ingestion
mix prismatic_dark.model.analyze       # Run analysis on synthetic data
mix prismatic_dark.audit.report        # Generate audit report
```

## Safety Features

- **Automatic Data Watermarking**: All data clearly marked as `[SYNTHETIC-EDUCATIONAL-DATA]`
- **Network Isolation**: No external network access in simulation mode
- **Audit Trail**: Complete logging of all operations
- **Constraint Validation**: Continuous monitoring for ethical violations
- **Educational Context**: Built-in learning materials and explanations

## Legal and Ethical Compliance

This system is designed to comply with:
- Educational fair use principles
- Privacy protection regulations
- Ethical AI development guidelines
- Academic research standards

**Remember**: The goal is to understand surveillance to better defend against it, not to enable it.

## License

Educational use only. See LICENSE file for details.