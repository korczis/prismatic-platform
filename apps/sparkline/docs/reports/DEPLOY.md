# Sparkline Fly.io Deployment Guide

This guide walks through deploying the Sparkline Phoenix/Elixir backend to Fly.io for consumption by Lovable frontend.

## Prerequisites

1. **Install flyctl**: `brew install flyctl` (already installed)
2. **Authenticate**: `flyctl auth login` (requires user interaction)

## Deployment Steps

### 1. Authentication and App Creation

```bash
# Login to Fly.io (opens browser)
flyctl auth login

# Create the app (use the name from fly.toml)
flyctl launch --no-deploy --copy-config --name sparkline

# Or if you want a different name:
flyctl apps create sparkline-backend
```

### 2. Database Setup

```bash
# Create PostgreSQL database
flyctl postgres create --name sparkline-db --region sjc

# Attach the database to your app
flyctl postgres attach --app sparkline sparkline-db

# This automatically sets DATABASE_URL and DIRECT_DATABASE_URL secrets
```

### 3. Set Required Secrets

```bash
# Generate secret key base
SECRET_KEY_BASE=$(mix phx.gen.secret)

# Set required secrets
flyctl secrets set SECRET_KEY_BASE="$SECRET_KEY_BASE" \
  ANTHROPIC_API_KEY="your_anthropic_key_here" \
  GUARDIAN_SECRET_KEY="your_guardian_secret_here" \
  --app sparkline

# Optional: Additional secrets for enhanced functionality
flyctl secrets set \
  OPENAI_API_KEY="your_openai_key_here" \
  CORS_ALLOWED_ORIGINS="https://app.lovable.dev,https://preview.lovable.dev,https://*.lovableproject.com" \
  --app sparkline
```

### 4. Deploy

```bash
# Deploy the application
flyctl deploy

# Check deployment status
flyctl status

# View logs
flyctl logs
```

### 5. Verify Deployment

```bash
# Check health endpoint
curl https://sparkline.fly.dev/health

# Check OpenAPI spec
curl https://sparkline.fly.dev/api/openapi

# Check Swagger UI
open https://sparkline.fly.dev/api/swaggerui
```

## Configuration Details

### Environment Variables (set in fly.toml)

- **PHX_SERVER**: "true" (enables Phoenix server in production)
- **PHX_HOST**: "sparkline.fly.dev" (your Fly.io app domain)
- **PORT**: "8080" (Fly.io standard port)
- **Vision Processing**: All vision features enabled by default

### CORS Configuration

The application includes a custom CORS plug (`SparklineWeb.Plugs.CORS`) that allows:

- **Lovable production domains**: `*.lovable.dev`, `app.lovable.dev`, `preview.lovable.dev`
- **Lovable preview domains**: `*.lovableproject.com` (including all preview subdomains)
- **Development**: `localhost`, `127.0.0.1`
- **Production**: `sparkline.fly.dev`, custom domains via `CORS_ALLOWED_ORIGINS`

### Database Migrations

Automatic database migrations run on each deployment via:
```toml
[deploy]
  release_command = "bin/sparkline eval Sparkline.Release.migrate"
```

## API Endpoints for Lovable Integration

### OpenAPI Specification
- **URL**: `https://sparkline.fly.dev/api/openapi`
- **Swagger UI**: `https://sparkline.fly.dev/api/swaggerui`

### Authentication
- **Register**: `POST /api/v1/auth/register`
- **Login**: `POST /api/v1/auth/login`
- **Refresh**: `POST /api/v1/auth/refresh`

### Main Analysis Endpoint
- **URL**: `POST /api/sparkline/v1/analyze`
- **Content-Type**: `multipart/form-data` (supports text + optional image)
- **Authentication**: Bearer token or session cookie

### Example Usage from Lovable

```javascript
// Register user
const registerResponse = await fetch('https://sparkline.fly.dev/api/v1/auth/register', {
  method: 'POST',
  headers: {
    'Content-Type': 'application/json',
  },
  body: JSON.stringify({
    email: 'user@example.com',
    password: 'securepassword',
    workspace_name: 'My Workspace'
  })
});

// Login and get token
const loginResponse = await fetch('https://sparkline.fly.dev/api/v1/auth/login', {
  method: 'POST',
  headers: {
    'Content-Type': 'application/json',
  },
  body: JSON.stringify({
    email: 'user@example.com',
    password: 'securepassword'
  })
});

const { access_token } = await loginResponse.json();

// Analyze content (text only)
const analysisResponse = await fetch('https://sparkline.fly.dev/api/sparkline/v1/analyze', {
  method: 'POST',
  headers: {
    'Authorization': `Bearer ${access_token}`,
    'Content-Type': 'application/json',
  },
  body: JSON.stringify({
    content: 'Your content to analyze',
    platform: 'x'
  })
});

// Analyze content with image (multipart)
const formData = new FormData();
formData.append('content', 'Your content to analyze');
formData.append('platform', 'x');
formData.append('image', imageFile);

const multipartAnalysis = await fetch('https://sparkline.fly.dev/api/sparkline/v1/analyze', {
  method: 'POST',
  headers: {
    'Authorization': `Bearer ${access_token}`,
  },
  body: formData
});
```

## Troubleshooting

### Common Issues

1. **CORS Errors**: Check that your Lovable domain is included in allowed origins
2. **Database Connection**: Verify `DATABASE_URL` and `DIRECT_DATABASE_URL` are set
3. **Missing Secrets**: Check all required environment variables are set
4. **Vision API Failures**: Verify `ANTHROPIC_API_KEY` is valid

### Useful Commands

```bash
# View current secrets
flyctl secrets list

# Connect to production database
flyctl postgres connect -a sparkline-db

# Scale application
flyctl scale count 2

# View real-time logs
flyctl logs -f

# SSH into running instance
flyctl ssh console
```

### Health Check Endpoints

- **Basic Health**: `/health` - Returns 200 if app is running
- **Ready Check**: `/health/ready` - Returns 200 if app and DB are ready
- **Liveness**: `/health/live` - Returns 200 if app is alive
- **Metrics**: `/health/metrics` - Returns basic metrics
- **Version**: `/health/version` - Returns version information

## Support

For deployment issues, check:
1. Fly.io logs: `flyctl logs`
2. Health endpoints: `curl https://sparkline.fly.dev/health`
3. Database connectivity: `flyctl postgres connect`
4. Environment variables: `flyctl secrets list`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
