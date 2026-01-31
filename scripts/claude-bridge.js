#!/usr/bin/env node
/**
 * Claude Code → Ollama Bridge (Node.js)
 *
 * Minimal HTTP proxy that translates Anthropic API requests to Ollama format.
 * Enables Claude Code to work with local Ollama models.
 *
 * Usage:
 *   node scripts/claude-bridge.js
 *
 * Configure Claude Code:
 *   export ANTHROPIC_BASE_URL=http://localhost:8000
 *   export ANTHROPIC_AUTH_TOKEN=local
 *   claude --model qwen3-coder "Your prompt"
 */

const http = require('http');
const https = require('https');
const url = require('url');

const OLLAMA_URL = process.env.OLLAMA_BASE_URL || 'http://localhost:11434';
const PORT = process.env.CLAUDE_BRIDGE_PORT || 8000;

// Model mapping
const MODEL_MAPPING = {
  'claude-3-5-sonnet': 'qwen2.5-coder:7b',
  'claude-3-sonnet': 'qwen2.5-coder:7b',
  'claude-3-haiku': 'deepseek-coder:6.7b-instruct',
  'claude-3-opus': 'llama3.1:8b',
  'qwen3-coder': 'qwen2.5-coder:7b',
  'qwen2.5-coder': 'qwen2.5-coder:7b',
  'deepseek-coder': 'deepseek-coder:6.7b-instruct',
  'llama3': 'llama3.1:8b'
};

let requestCount = 0;

function log(message) {
  console.log(`[${new Date().toISOString()}] ${message}`);
}

function convertMessages(anthropicMessages) {
  return anthropicMessages.map(msg => ({
    role: msg.role || 'user',
    content: Array.isArray(msg.content)
      ? msg.content.filter(c => c.type === 'text').map(c => c.text).join(' ')
      : String(msg.content || '')
  }));
}

function makeOllamaRequest(model, messages, options = {}) {
  return new Promise((resolve, reject) => {
    const ollamaUrl = new URL('/api/chat', OLLAMA_URL);

    const payload = JSON.stringify({
      model,
      messages,
      stream: false,
      temperature: options.temperature || 0.7,
      max_tokens: options.max_tokens || 4000
    });

    const requestOptions = {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Content-Length': Buffer.byteLength(payload)
      }
    };

    const client = ollamaUrl.protocol === 'https:' ? https : http;

    const req = client.request(ollamaUrl, requestOptions, (res) => {
      let data = '';

      res.on('data', chunk => {
        data += chunk;
      });

      res.on('end', () => {
        if (res.statusCode === 200) {
          try {
            resolve(JSON.parse(data));
          } catch (e) {
            reject(new Error(`Invalid JSON response: ${e.message}`));
          }
        } else {
          reject(new Error(`Ollama API error: ${res.statusCode} - ${data}`));
        }
      });
    });

    req.on('error', reject);
    req.write(payload);
    req.end();
  });
}

function handleMessages(req, res) {
  let body = '';

  req.on('data', chunk => {
    body += chunk.toString();
  });

  req.on('end', async () => {
    try {
      const data = JSON.parse(body);

      const anthropicModel = data.model || 'claude-3-5-sonnet';
      const messages = data.messages || [];
      const maxTokens = data.max_tokens || 4000;
      const temperature = data.temperature || 0.7;

      // Map model
      const ollamaModel = MODEL_MAPPING[anthropicModel] || 'qwen3-coder';

      log(`Request: ${anthropicModel} → ${ollamaModel}`);

      // Convert messages
      const ollamaMessages = convertMessages(messages);

      // Call Ollama
      const ollamaResponse = await makeOllamaRequest(ollamaModel, ollamaMessages, {
        temperature,
        max_tokens: maxTokens
      });

      // Extract content
      const content = ollamaResponse.message?.content || '';

      // Convert to Anthropic format
      const response = {
        id: `msg_${Date.now()}`,
        type: 'message',
        role: 'assistant',
        content: [{
          type: 'text',
          text: content
        }],
        model: ollamaModel,
        stop_reason: 'end_turn',
        stop_sequence: null,
        usage: {
          input_tokens: ollamaMessages.reduce((sum, msg) => sum + msg.content.split(' ').length, 0),
          output_tokens: content.split(' ').length
        }
      };

      requestCount++;
      log(`✅ Request completed (${requestCount} total)`);

      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify(response));

    } catch (error) {
      log(`❌ Request failed: ${error.message}`);

      res.writeHead(500, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({
        error: {
          type: 'api_error',
          message: error.message
        }
      }));
    }
  });
}

function handleModels(req, res) {
  // Return available models
  const models = Object.keys(MODEL_MAPPING).map(anthropicName => ({
    id: anthropicName,
    object: 'model',
    created: Math.floor(Date.now() / 1000),
    owned_by: 'local-ollama'
  }));

  res.writeHead(200, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify({
    object: 'list',
    data: models
  }));
}

function handleHealth(req, res) {
  // Simple health check
  const health = {
    status: 'healthy',
    bridge: {
      requests: requestCount,
      uptime: process.uptime()
    },
    ollama: {
      url: OLLAMA_URL
    }
  };

  res.writeHead(200, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify(health));
}

function handleCORS(req, res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization, X-API-Key');
  res.setHeader('Access-Control-Max-Age', '86400');

  if (req.method === 'OPTIONS') {
    res.writeHead(200);
    res.end();
    return true;
  }

  return false;
}

// Create server
const server = http.createServer((req, res) => {
  // Handle CORS
  if (handleCORS(req, res)) return;

  const parsedUrl = url.parse(req.url, true);
  const path = parsedUrl.pathname;

  log(`${req.method} ${path}`);

  if (path === '/v1/messages' && req.method === 'POST') {
    handleMessages(req, res);
  } else if (path === '/v1/models' && req.method === 'GET') {
    handleModels(req, res);
  } else if ((path === '/health' || path === '/status') && req.method === 'GET') {
    handleHealth(req, res);
  } else {
    res.writeHead(404, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ error: { message: 'Not found' } }));
  }
});

// Start server
server.listen(PORT, 'localhost', () => {
  log('🏹 ARCHER SUPREME: Claude → Ollama Bridge Started');
  log(`Bridge: http://localhost:${PORT}`);
  log(`Ollama: ${OLLAMA_URL}`);
  log('');
  log('Configure Claude Code:');
  log(`  export ANTHROPIC_BASE_URL=http://localhost:${PORT}`);
  log('  export ANTHROPIC_AUTH_TOKEN=local');
  log('  claude --model qwen3-coder "Your prompt"');
  log('');
  log('💰 COST SAVINGS: 100% local execution - NO EXTERNAL FEES!');
});

// Handle graceful shutdown
process.on('SIGTERM', () => {
  log('Bridge shutting down...');
  server.close(() => {
    process.exit(0);
  });
});

process.on('SIGINT', () => {
  log('Bridge shutting down...');
  server.close(() => {
    process.exit(0);
  });
});