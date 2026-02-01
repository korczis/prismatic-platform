+++
title = "Nginx"
weight = 53
[extra]
category = "infrastructure"
description = "High-performance reverse proxy, load balancer, and HTTP cache for production traffic management"
url = "https://nginx.org"
version = "1.25+"
icon = "nginx"
color = "green"
+++

## Overview

Nginx serves as the reverse proxy and load balancer in the Prismatic Platform's production infrastructure. It handles TLS termination, HTTP/2 multiplexing, WebSocket upgrade, static asset serving, and request routing to the platform's Phoenix application servers running behind it.

The Prismatic Platform uses Nginx for its ability to handle tens of thousands of concurrent connections with minimal resource usage. Nginx efficiently serves static assets (CSS, JavaScript, images) directly while proxying dynamic requests to the Phoenix application, reducing load on the BEAM VM for non-application traffic.

Nginx's WebSocket proxy support is critical for the platform's LiveView and Channel connections, which require long-lived bidirectional connections between the browser and server.

## Key Features

- **Reverse Proxy**: Route requests to upstream application servers
- **Load Balancing**: Round-robin, least-connections, and IP-hash strategies
- **TLS Termination**: SSL/TLS handling with HTTP/2 support
- **WebSocket Proxy**: Bidirectional WebSocket connection forwarding
- **Static File Serving**: Efficient direct serving with cache headers
- **Rate Limiting**: Request rate limiting and connection throttling

## Platform Integration

Nginx proxies traffic to the Phoenix application servers.

```nginx
upstream prismatic {
    server 127.0.0.1:4000;
    server 127.0.0.1:4001;
}

server {
    listen 443 ssl http2;
    server_name prismatic.fly.dev;

    ssl_certificate /etc/ssl/certs/prismatic.pem;
    ssl_certificate_key /etc/ssl/private/prismatic.key;

    location / {
        proxy_pass http://prismatic;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    location /live {
        proxy_pass http://prismatic;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
    }
}
```

## Configuration

```nginx
# Performance tuning
worker_processes auto;
worker_connections 1024;
keepalive_timeout 65;
gzip on;
gzip_types text/plain text/css application/json application/javascript;
```

## Related Technologies

- [Phoenix Framework](@/technologies/phoenix.md) - Application server behind Nginx
- [SSL/TLS](@/technologies/ssl-tls.md) - TLS termination
- [WebSockets](@/technologies/websockets.md) - WebSocket proxy support
- [Fly.io](@/technologies/flyio.md) - Deployment platform

## Related Apps

- Infrastructure layer serving all Prismatic web applications
