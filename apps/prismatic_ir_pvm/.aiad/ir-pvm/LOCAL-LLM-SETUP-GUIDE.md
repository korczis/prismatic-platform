# Local LLM Setup Guide

Complete guide for running local LLMs with the IR/PVM system.

## Overview

The IR/PVM system supports three types of local LLM integrations:

1. **Generic LocalClient** - Works with any OpenAI-compatible endpoint
2. **OllamaClient** - Optimized for Ollama (easiest setup)
3. **LMStudioClient** - Optimized for LM Studio (best UI experience)

## Why Local LLMs?

**Advantages**:
- 💰 **Zero API costs** - No per-token charges
- 🔒 **Privacy** - Data never leaves your machine
- 🚀 **Speed** - No network latency (with good hardware)
- 🔄 **Unlimited usage** - No rate limits or quotas
- 🌐 **Offline operation** - Works without internet

**Trade-offs**:
- 💻 Requires decent hardware (8-64GB RAM depending on model)
- ⚡ Slower than cloud APIs on weak hardware
- 📊 Quality varies by model size
- 🔧 More setup required

## Quick Start (Recommended: Ollama)

### 1. Install Ollama

```bash
# macOS / Linux
curl -fsSL https://ollama.ai/install.sh | sh

# Or download from: https://ollama.ai/download
```

### 2. Pull a Model

```bash
# Recommended for most use cases (8GB RAM)
ollama pull llama3.1

# For best quality (48GB+ RAM)
ollama pull llama3.1:70b

# For code generation
ollama pull codellama

# For fast prototyping (4GB RAM)
ollama pull mistral
```

### 3. Test It

```bash
# Start Ollama (usually auto-starts)
ollama serve

# Test with a simple prompt
ollama run llama3.1 "Say hello"
```

### 4. Use in IR/PVM

```elixir
# In IEx or your application
alias LLM.OllamaClient

# Test connection
OllamaClient.test_connection()
# => :ok

# Generate IR
{:ok, ir_case, metrics} = IRGenerator.generate(
  "Search for email breaches and reputation data",
  llm_client: OllamaClient,
  model: "llama3.1"
)
```

## LM Studio Setup

### 1. Install LM Studio

Download from: https://lmstudio.ai/

### 2. Download a Model

1. Open LM Studio
2. Click "Search" (magnifying glass icon)
3. Search for models:
   - `llama-3.1-8b-instruct` (recommended)
   - `mistral-7b-instruct` (fast)
   - `mixtral-8x7b-instruct` (high quality)
4. Click download

### 3. Start Local Server

1. Click "Local Server" tab (bottom left)
2. Select your downloaded model
3. Click "Start Server"
4. Default endpoint: `http://localhost:1234`

### 4. Use in IR/PVM

```elixir
alias LLM.LMStudioClient

# Test connection
LMStudioClient.test_connection()
# => :ok

# List loaded models
{:ok, models} = LMStudioClient.list_models()

# Generate IR
{:ok, ir_case, metrics} = IRGenerator.generate(
  "Search for person and analyze social media",
  llm_client: LMStudioClient,
  model: "llama-3.1-8b-instruct"
)
```

## Generic LocalClient Setup

For any other OpenAI-compatible endpoint (text-generation-webui, FastChat, vLLM, etc.):

```elixir
alias LLM.LocalClient

# Custom endpoint
{:ok, ir_case, metrics} = IRGenerator.generate(
  "Investigate company and financial records",
  llm_client: LocalClient,
  endpoint: "http://localhost:5000/v1/chat/completions",
  model: "your-model-name",
  timeout: 60_000
)
```

## Model Recommendations

### By Hardware

| Hardware | Recommended Models | Notes |
|----------|-------------------|-------|
| **8GB RAM** | llama3.1 (8b), mistral, phi3 | Good balance |
| **16GB RAM** | llama3.1 (8b), mixtral, codellama-13b | Comfortable |
| **32GB RAM** | codellama-34b, mixtral | Very good |
| **48GB+ RAM** | llama3.1:70b | Best quality |

### By Use Case

| Use Case | Ollama Model | LM Studio Model | Quality |
|----------|--------------|-----------------|---------|
| **IR Generation** | llama3.1:70b | llama-3.1-70b-instruct | ⭐⭐⭐⭐⭐ |
| **Balanced** | llama3.1 | llama-3.1-8b-instruct | ⭐⭐⭐⭐ |
| **Fast Prototyping** | mistral | mistral-7b-instruct | ⭐⭐⭐ |
| **Code Generation** | codellama:34b | codellama-34b-instruct | ⭐⭐⭐⭐⭐ |
| **Minimal Resources** | phi3 | phi-3-mini-128k-instruct | ⭐⭐ |

### Quality Comparison to Cloud APIs

| Model | Comparable To | Notes |
|-------|---------------|-------|
| llama3.1:70b | GPT-4 | Near-identical for many tasks |
| mixtral | GPT-3.5 Turbo | Excellent reasoning |
| llama3.1 (8b) | GPT-3.5 | Good for most tasks |
| mistral | GPT-3 | Fast, decent quality |
| phi3 | N/A | Surprisingly good for size |

## Configuration

### Application Config

```elixir
# config/config.exs
config :prismatic_ir_pvm, :llm,
  # Ollama
  ollama_endpoint: "http://localhost:11434/v1/chat/completions",
  ollama_model: "llama3.1",
  ollama_timeout: 120_000,

  # LM Studio
  lm_studio_endpoint: "http://localhost:1234/v1/chat/completions",
  lm_studio_model: "llama-3.1-8b-instruct",
  lm_studio_timeout: 120_000,

  # Generic Local
  local_endpoint: "http://localhost:5000/v1/chat/completions",
  local_model: "your-model",
  local_timeout: 120_000
```

### Environment Variables

```bash
# For custom setups
export LOCAL_LLM_ENDPOINT="http://localhost:11434/v1/chat/completions"
export LOCAL_LLM_MODEL="llama3.1"
export OLLAMA_MODEL="mixtral"
export LM_STUDIO_MODEL="llama-3.1-8b-instruct"
```

## Usage Examples

### Basic IR Generation

```elixir
alias LLM.{OllamaClient, IRGenerator}

# Simple workflow
{:ok, ir_case, metrics} = IRGenerator.generate(
  "Search email and check reputation",
  llm_client: OllamaClient
)

# With specific model
{:ok, ir_case, metrics} = IRGenerator.generate(
  "Investigate person via OSINT sources",
  llm_client: OllamaClient,
  model: "mixtral"
)

# With custom options
{:ok, ir_case, metrics} = IRGenerator.generate(
  "Fetch data and analyze patterns",
  llm_client: OllamaClient,
  model: "llama3.1:70b",
  temperature: 0.7,
  max_tokens: 4096,
  timeout: 180_000
)
```

### Testing Connection

```elixir
# Ollama
case OllamaClient.test_connection() do
  :ok ->
    IO.puts("✅ Ollama is ready")
  {:error, reason} ->
    IO.puts("❌ Ollama error: #{reason}")
end

# LM Studio
case LMStudioClient.test_connection() do
  :ok ->
    IO.puts("✅ LM Studio is ready")
  {:error, reason} ->
    IO.puts("❌ LM Studio error: #{reason}")
end
```

### Model Management

```elixir
# Ollama - list available models
{:ok, models} = OllamaClient.list_models()
Enum.each(models, fn model ->
  IO.puts("#{model.name} - #{model.size}")
end)

# Ollama - check if model available
if OllamaClient.model_available?("llama3.1") do
  IO.puts("✅ Model ready")
else
  IO.puts("❌ Model not found - run: ollama pull llama3.1")
end

# LM Studio - check loaded model
case LMStudioClient.current_model() do
  {:ok, model} -> IO.puts("Currently loaded: #{model}")
  {:error, "No model loaded in LM Studio"} -> IO.puts("Load a model in LM Studio")
end
```

### Advanced: Custom Endpoint

```elixir
alias LLM.LocalClient

# Connect to remote LLM server
{:ok, ir_case, metrics} = IRGenerator.generate(
  "Complex workflow description",
  llm_client: LocalClient,
  endpoint: "http://192.168.1.100:8080/v1/chat/completions",
  model: "custom-fine-tuned-model",
  temperature: 0.3,
  max_tokens: 8192,
  timeout: 300_000
)
```

## Performance Tuning

### Ollama

```bash
# Use GPU acceleration (if available)
OLLAMA_ENABLE_GPU=1 ollama serve

# Increase context window
OLLAMA_NUM_CTX=8192 ollama serve

# Set number of threads
OLLAMA_NUM_THREAD=8 ollama serve
```

### LM Studio

1. Go to "Settings" (gear icon)
2. Adjust "Context Length" (higher = more memory)
3. Enable "GPU Offload" if you have a GPU
4. Adjust "Batch Size" for speed vs memory trade-off

### General Tips

- **Temperature**: 0.3-0.5 for structured output (IR), 0.7-0.9 for creative tasks
- **Max Tokens**: 4096 minimum for IR generation, 8192 for complex workflows
- **Timeout**: Start with 120s, increase for larger models or complex prompts
- **Quantization**: Q4 models are 75% smaller with minimal quality loss

## Troubleshooting

### Ollama

**Problem**: `Connection refused`
```bash
# Check if Ollama is running
ps aux | grep ollama

# Start Ollama
ollama serve

# Check port
lsof -i :11434
```

**Problem**: `Model not found`
```bash
# List available models
ollama list

# Pull model
ollama pull llama3.1
```

**Problem**: Slow generation
```bash
# Use smaller model
ollama pull mistral

# Or use quantized version
ollama pull llama3.1:7b-q4
```

### LM Studio

**Problem**: `Connection refused`
- Check if LM Studio is running
- Check if "Local Server" is started (green indicator)
- Verify port is 1234 (or custom port in config)

**Problem**: `No model loaded`
- Go to "Local Server" tab
- Click "Select a model to load"
- Choose your downloaded model
- Click "Load Model"

**Problem**: Out of memory
- Use smaller model (7B instead of 70B)
- Reduce "Context Length" in settings
- Enable "CPU Only" mode if GPU runs out of memory

### Generic Issues

**Problem**: Very slow responses
- Model too large for hardware → use smaller model
- CPU inference → enable GPU if available
- Check CPU/memory usage with `htop` or Activity Monitor

**Problem**: Poor IR quality
- Model too small → upgrade to 8B or larger
- Temperature too high → reduce to 0.3-0.5
- Try different model (llama3.1 or mixtral recommended)

**Problem**: Timeout errors
- Increase timeout in options
- Use faster model
- Reduce max_tokens

## Hardware Requirements Summary

| Model Size | Minimum RAM | Recommended RAM | GPU VRAM (Optional) |
|------------|-------------|-----------------|---------------------|
| 1-3B | 4GB | 8GB | 4GB |
| 7-8B | 8GB | 16GB | 8GB |
| 13B | 16GB | 24GB | 12GB |
| 34B | 32GB | 48GB | 24GB |
| 70B | 48GB | 64GB | 48GB |

**Note**: Apple Silicon (M1/M2/M3) Macs can use unified memory efficiently.

## Best Practices

1. **Start with Ollama + llama3.1** - Easiest setup, good quality
2. **Test connection first** - Use `test_connection()` before generating
3. **Use appropriate model size** - Match model to your hardware
4. **Set reasonable timeouts** - 120s for 8B models, 180s+ for 70B
5. **Monitor resources** - Watch RAM/CPU usage during generation
6. **Keep models updated** - Pull latest versions periodically
7. **Use quantized models** - Q4/Q5 for 75% memory reduction
8. **Validate IR output** - Local models may need more validation iterations

## Integration Tests

Run integration tests with local LLMs:

```bash
# Set environment variables
export OLLAMA_AVAILABLE=1
export OLLAMA_MODEL=llama3.1

# Or for LM Studio
export LM_STUDIO_AVAILABLE=1
export LM_STUDIO_MODEL=llama-3.1-8b-instruct

# Run integration tests
mix test --only integration
```

## Cost Comparison

### Cloud APIs (Monthly)
- **GPT-4**: ~$100-500/month for moderate use
- **Claude**: ~$80-400/month for moderate use

### Local LLMs (One-time)
- **Hardware**: $0 (existing) to $2000 (new Mac/PC)
- **Electricity**: ~$5-20/month
- **Models**: Free

**Break-even**: 1-6 months depending on usage

## Next Steps

1. Install Ollama or LM Studio
2. Pull/download a model (llama3.1 recommended)
3. Test connection: `OllamaClient.test_connection()`
4. Generate your first IR: `IRGenerator.generate("your workflow", llm_client: OllamaClient)`
5. Iterate and optimize based on your hardware

## Resources

- **Ollama**: https://ollama.ai
- **LM Studio**: https://lmstudio.ai
- **Hugging Face**: https://huggingface.co (find models)
- **Ollama Models**: https://ollama.ai/library
- **Model Comparison**: https://artificialanalysis.ai

---

**Last Updated**: 2025-11-14
**Maintainer**: Prismatic Platform Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
