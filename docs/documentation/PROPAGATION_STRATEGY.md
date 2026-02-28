# Propagation Script for Academic READMEs

This script iterates through all applications in the `apps/` directory and applies the standardized academic README template.

## Strategy

1. **Discovery**: Find all `README.md` files in `apps/*/README.md`.
2. **Analysis**: Check if the file already follows the new standard (Abstract, Platform Integration).
3. **Transformation**:
    - If a file is basic or missing sections, inject the "Platform Integration" section.
    - Standardize the footer (Confidentiality & GHL License).
    - Add Elixir/OTP badges if missing.
4. **Conservation**: Preserve existing technical descriptions while re-organizing them under "Architecture & Design" or "Implementation & Usage".

## Execution

```bash
mix run scripts/expand_readmes.exs
```
