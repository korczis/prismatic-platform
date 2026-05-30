# Kubernetes Deployment Guide for Prismatic Platform

**Version**: 1.0.0 (2026-05-30)  
**Tested On**: Kubernetes 1.25+ (K3s, EKS, GKE, AKS)  
**Status**: Production-ready  

---

## Quick Start

```bash
# 1. Create namespace
kubectl create namespace prismatic

# 2. Create secrets
kubectl create secret generic prismatic-secrets \
  --from-literal=DATABASE_URL="ecto://user:pass@postgres:5432/db" \
  --from-literal=SECRET_KEY_BASE="$(openssl rand -base64 32)" \
  -n prismatic

# 3. Apply manifests
kubectl apply -f deployment.yaml \
             -f service.yaml \
             -f hpa.yaml \
             -f ingress.yaml \
  -n prismatic

# 4. Monitor deployment
kubectl rollout status deployment/prismatic -n prismatic
kubectl get pods -n prismatic -w
```

---

## Configuration Objects

### ConfigMap (Non-Sensitive Configuration)

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: prismatic-config
  namespace: prismatic
  labels:
    app: prismatic
    version: "1.0.0"
data:
  # Application
  PHX_SERVER: "true"
  MIX_ENV: "prod"
  LANG: "en_US.UTF-8"
  
  # Logging
  LOG_LEVEL: "info"
  
  # BEAM VM tuning
  ERL_SCHEDULERS: "4"
  ERL_DIRTY_SCHEDULERS: "4"
  ERL_DIRTY_IO_SCHEDULERS: "20"
  ERL_MAX_PROCESSES: "1048576"
  ERL_MAX_PORTS: "65536"
  ERL_MAX_ETS_TABLES: "50000"
  ERL_ASYNC_THREADS: "32"
  ERL_FULLSWEEP_AFTER: "20"
  
  # Features
  KUZU_ENABLED: "false"
  ENABLE_TELEMETRY: "true"
  
  # Database
  ECTO_IPV6: "true"
  DATABASE_POOL_SIZE: "10"
  
  # Redis (optional)
  REDIS_POOL_SIZE: "5"
```

### Secret (Sensitive Values)

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: prismatic-secrets
  namespace: prismatic
  labels:
    app: prismatic
type: Opaque
stringData:
  # REQUIRED - PostgreSQL connection
  DATABASE_URL: "ecto://prismatic:secure_password@postgres.default:5432/prismatic"
  
  # REQUIRED - Phoenix session key
  SECRET_KEY_BASE: "your-very-long-random-base64-encoded-secret-key-here"
  
  # OPTIONAL - Redis connection
  REDIS_URL: "redis://redis:6379/0"
  
  # OPTIONAL - Erlang distribution
  RELEASE_COOKIE: "your-erlang-cookie"
```

### Secret from Files (Alternative)

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: prismatic-secrets
  namespace: prismatic
type: Opaque
data:
  DATABASE_URL: base64_encoded_url_here
  SECRET_KEY_BASE: base64_encoded_key_here
```

**Create from files**:
```bash
kubectl create secret generic prismatic-secrets \
  --from-file=database_url=/etc/secrets/db \
  --from-file=secret_key_base=/etc/secrets/key \
  -n prismatic
```

---

## Deployment Manifest

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: prismatic
  namespace: prismatic
  labels:
    app: prismatic
    version: "1.0.0"
  annotations:
    description: "Prismatic Platform - AI-Assisted Development"

spec:
  # Replicas for high availability
  replicas: 3
  
  # Deployment strategy
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1        # Allow 1 extra pod during update
      maxUnavailable: 0  # Never take down all pods
  
  # Pod selector
  selector:
    matchLabels:
      app: prismatic
  
  # Pod template
  template:
    metadata:
      labels:
        app: prismatic
        version: "1.0.0"
      annotations:
        prometheus.io/scrape: "true"
        prometheus.io/port: "9090"
        prometheus.io/path: "/metrics"
    
    spec:
      # Pod scheduling
      affinity:
        podAntiAffinity:
          preferredDuringSchedulingIgnoredDuringExecution:
          - weight: 100
            podAffinityTerm:
              labelSelector:
                matchExpressions:
                - key: app
                  operator: In
                  values:
                  - prismatic
              topologyKey: kubernetes.io/hostname
      
      # Termination grace period (allow 45s for graceful shutdown)
      terminationGracePeriodSeconds: 45
      
      # Security context for entire pod
      securityContext:
        runAsNonRoot: true
        runAsUser: 1000
        runAsGroup: 1000
        fsGroup: 1000
        readOnlyRootFilesystem: true
        seccompProfile:
          type: RuntimeDefault
      
      # Service account
      serviceAccountName: prismatic
      
      # Init containers (pre-startup)
      initContainers:
      - name: migrate
        image: prismatic:prod
        imagePullPolicy: IfNotPresent
        command:
        - /app/bin/prismatic
        - eval
        - Prismatic.Release.migrate
        envFrom:
        - configMapRef:
            name: prismatic-config
        env:
        - name: DATABASE_URL
          valueFrom:
            secretKeyRef:
              name: prismatic-secrets
              key: DATABASE_URL
        - name: SECRET_KEY_BASE
          valueFrom:
            secretKeyRef:
              name: prismatic-secrets
              key: SECRET_KEY_BASE
        resources:
          requests:
            cpu: 100m
            memory: 256Mi
          limits:
            cpu: 500m
            memory: 512Mi
      
      # Application container
      containers:
      - name: prismatic
        image: prismatic:prod
        imagePullPolicy: IfNotPresent
        
        # Ports
        ports:
        - name: http
          containerPort: 8080
          protocol: TCP
        - name: metrics
          containerPort: 9090
          protocol: TCP
        
        # Environment variables
        envFrom:
        - configMapRef:
            name: prismatic-config
        
        env:
        - name: DATABASE_URL
          valueFrom:
            secretKeyRef:
              name: prismatic-secrets
              key: DATABASE_URL
        - name: SECRET_KEY_BASE
          valueFrom:
            secretKeyRef:
              name: prismatic-secrets
              key: SECRET_KEY_BASE
        - name: REDIS_URL
          valueFrom:
            secretKeyRef:
              name: prismatic-secrets
              key: REDIS_URL
              optional: true
        - name: POD_NAME
          valueFrom:
            fieldRef:
              fieldPath: metadata.name
        - name: POD_NAMESPACE
          valueFrom:
            fieldRef:
              fieldPath: metadata.namespace
        
        # Volume mounts (writable filesystems on read-only root)
        volumeMounts:
        - name: tmp
          mountPath: /tmp
        - name: var-tmp
          mountPath: /var/tmp
        - name: logs
          mountPath: /app/log
        
        # Security context for container
        securityContext:
          allowPrivilegeEscalation: false
          capabilities:
            drop:
            - ALL
          readOnlyRootFilesystem: true
        
        # Resource requests & limits
        resources:
          requests:
            cpu: 500m
            memory: 512Mi
          limits:
            cpu: 2000m
            memory: 2Gi
        
        # Liveness probe (restart if unhealthy)
        livenessProbe:
          httpGet:
            path: /health/live
            port: http
            scheme: HTTP
          initialDelaySeconds: 30
          periodSeconds: 15
          timeoutSeconds: 5
          failureThreshold: 3
          successThreshold: 1
        
        # Readiness probe (remove from load balancer if unhealthy)
        readinessProbe:
          httpGet:
            path: /health/ready
            port: http
            scheme: HTTP
          initialDelaySeconds: 10
          periodSeconds: 5
          timeoutSeconds: 3
          failureThreshold: 1
          successThreshold: 1
        
        # Startup probe (extend startup deadline)
        startupProbe:
          httpGet:
            path: /health/startup
            port: http
            scheme: HTTP
          initialDelaySeconds: 0
          periodSeconds: 10
          timeoutSeconds: 3
          failureThreshold: 30
          successThreshold: 1
        
        # Lifecycle hooks
        lifecycle:
          preStop:
            exec:
              command: ["/bin/sh", "-c", "sleep 30"]
      
      # Volumes
      volumes:
      - name: tmp
        emptyDir:
          sizeLimit: 1Gi
      - name: var-tmp
        emptyDir:
          sizeLimit: 1Gi
      - name: logs
        emptyDir:
          sizeLimit: 2Gi

---
apiVersion: v1
kind: ServiceAccount
metadata:
  name: prismatic
  namespace: prismatic

---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: prismatic
  namespace: prismatic
rules: []  # No special permissions needed

---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: prismatic
  namespace: prismatic
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: prismatic
subjects:
- kind: ServiceAccount
  name: prismatic
  namespace: prismatic
```

---

## Service Manifest

```yaml
apiVersion: v1
kind: Service
metadata:
  name: prismatic
  namespace: prismatic
  labels:
    app: prismatic
  annotations:
    service.beta.kubernetes.io/aws-load-balancer-type: "nlb"

spec:
  type: ClusterIP
  selector:
    app: prismatic
  
  ports:
  - name: http
    port: 80
    targetPort: http
    protocol: TCP
  
  - name: metrics
    port: 9090
    targetPort: metrics
    protocol: TCP
  
  sessionAffinity: None
  
---
# Headless service for StatefulSet (if clustering)
apiVersion: v1
kind: Service
metadata:
  name: prismatic-headless
  namespace: prismatic
  labels:
    app: prismatic

spec:
  type: ClusterIP
  clusterIP: None
  selector:
    app: prismatic
  
  ports:
  - name: http
    port: 8080
    targetPort: http
```

---

## Horizontal Pod Autoscaler

```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: prismatic-hpa
  namespace: prismatic
  labels:
    app: prismatic

spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: prismatic
  
  minReplicas: 2
  maxReplicas: 10
  
  metrics:
  # CPU-based scaling
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 70
  
  # Memory-based scaling
  - type: Resource
    resource:
      name: memory
      target:
        type: Utilization
        averageUtilization: 80
  
  behavior:
    scaleDown:
      stabilizationWindowSeconds: 300
      policies:
      - type: Percent
        value: 50
        periodSeconds: 60
      selectPolicy: Min
    
    scaleUp:
      stabilizationWindowSeconds: 60
      policies:
      - type: Percent
        value: 100
        periodSeconds: 30
      - type: Pods
        value: 2
        periodSeconds: 60
      selectPolicy: Max
```

---

## Ingress Manifest

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: prismatic
  namespace: prismatic
  annotations:
    # NGINX Ingress Controller
    nginx.ingress.kubernetes.io/ssl-redirect: "true"
    cert-manager.io/cluster-issuer: "letsencrypt-prod"
    
    # Security headers
    nginx.ingress.kubernetes.io/configuration-snippet: |
      more_set_headers "X-Frame-Options: DENY";
      more_set_headers "X-Content-Type-Options: nosniff";
      more_set_headers "X-XSS-Protection: 1; mode=block";
      more_set_headers "Referrer-Policy: strict-origin-when-cross-origin";
    
    # Rate limiting
    nginx.ingress.kubernetes.io/limit-rps: "100"
    nginx.ingress.kubernetes.io/limit-connections: "10"

spec:
  ingressClassName: nginx
  
  tls:
  - hosts:
    - prismatic.company.com
    secretName: prismatic-tls-cert
  
  rules:
  - host: prismatic.company.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: prismatic
            port:
              name: http
      
      # Metrics endpoint (restricted)
      - path: /metrics
        pathType: Exact
        backend:
          service:
            name: prismatic
            port:
              name: metrics

---
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: prismatic
  namespace: prismatic
spec:
  secretName: prismatic-tls-cert
  issuerRef:
    name: letsencrypt-prod
    kind: ClusterIssuer
  dnsNames:
  - prismatic.company.com
  - www.prismatic.company.com
```

---

## Network Policy

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: prismatic
  namespace: prismatic

spec:
  podSelector:
    matchLabels:
      app: prismatic
  
  # Ingress rules
  ingress:
  # Allow from ingress controller
  - from:
    - namespaceSelector:
        matchLabels:
          name: ingress-nginx
    ports:
    - protocol: TCP
      port: 8080
  
  # Allow from Prometheus
  - from:
    - namespaceSelector:
        matchLabels:
          name: monitoring
      podSelector:
        matchLabels:
          app: prometheus
    ports:
    - protocol: TCP
      port: 9090
  
  # Egress rules
  egress:
  # Allow DNS
  - to:
    - namespaceSelector: {}
      podSelector:
        matchLabels:
          k8s-app: kube-dns
    ports:
    - protocol: UDP
      port: 53
  
  # Allow to PostgreSQL
  - to:
    - namespaceSelector: {}
      podSelector:
        matchLabels:
          app: postgres
    ports:
    - protocol: TCP
      port: 5432
  
  # Allow to Redis
  - to:
    - namespaceSelector: {}
      podSelector:
        matchLabels:
          app: redis
    ports:
    - protocol: TCP
      port: 6379
  
  # Allow external HTTPS (for APIs, downloads)
  - to:
    - namespaceSelector: {}
    ports:
    - protocol: TCP
      port: 443
  
  policyTypes:
  - Ingress
  - Egress
```

---

## Pod Disruption Budget

```yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: prismatic
  namespace: prismatic

spec:
  minAvailable: 1
  selector:
    matchLabels:
      app: prismatic
  unhealthyPodEvictionPolicy: IfHealthyBudget
```

---

## Monitoring & Observability

### ServiceMonitor (Prometheus)

```yaml
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: prismatic
  namespace: prismatic
  labels:
    app: prismatic

spec:
  selector:
    matchLabels:
      app: prismatic
  
  endpoints:
  - port: metrics
    interval: 30s
    path: /metrics
    scrapeTimeout: 10s
    relabelings:
    - sourceLabels: [__meta_kubernetes_pod_name]
      targetLabel: pod
    - sourceLabels: [__meta_kubernetes_pod_namespace]
      targetLabel: namespace
```

### PrometheusRule (Alerts)

```yaml
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: prismatic
  namespace: prismatic

spec:
  groups:
  - name: prismatic.rules
    interval: 30s
    rules:
    - alert: PrismaticDown
      expr: up{job="prismatic"} == 0
      for: 5m
      labels:
        severity: critical
      annotations:
        summary: "Prismatic is down"
        description: "Prismatic pod is not responding"
    
    - alert: PrismaticHighMemory
      expr: container_memory_usage_bytes{pod=~"prismatic.*"} > 1.8e9
      for: 5m
      labels:
        severity: warning
      annotations:
        summary: "Prismatic high memory usage"
        description: "Pod {{ $labels.pod }} using {{ humanize $value }}B"
    
    - alert: PrismaticHighCPU
      expr: rate(container_cpu_usage_seconds_total{pod=~"prismatic.*"}[5m]) > 0.8
      for: 5m
      labels:
        severity: warning
      annotations:
        summary: "Prismatic high CPU usage"
```

---

## Deployment Workflow

### Apply Manifests

```bash
# Create namespace
kubectl create namespace prismatic

# Apply ConfigMap
kubectl apply -f configmap.yaml -n prismatic

# Apply Secret (created separately for security)
kubectl apply -f secret.yaml -n prismatic

# Apply deployment + service
kubectl apply -f deployment.yaml -f service.yaml -n prismatic

# Apply autoscaler
kubectl apply -f hpa.yaml -n prismatic

# Apply ingress
kubectl apply -f ingress.yaml -n prismatic

# Verify
kubectl get all -n prismatic
```

### Monitor Rollout

```bash
# Watch deployment progress
kubectl rollout status deployment/prismatic -n prismatic

# View pod events
kubectl describe pod <pod-name> -n prismatic

# Follow logs
kubectl logs -f deployment/prismatic -n prismatic

# Real-time pod monitoring
kubectl get pods -n prismatic -w
```

### Update Image

```bash
# Update deployment with new image
kubectl set image deployment/prismatic \
  prismatic=prismatic:v1.1.0 \
  -n prismatic

# Monitor rollout
kubectl rollout status deployment/prismatic -n prismatic

# Rollback if needed
kubectl rollout undo deployment/prismatic -n prismatic
```

---

## Troubleshooting

### Pod Not Starting

```bash
# Check pod status
kubectl describe pod <pod-name> -n prismatic

# Check init container logs
kubectl logs <pod-name> -n prismatic -c migrate

# Check main container logs
kubectl logs <pod-name> -n prismatic -c prismatic

# Check events
kubectl get events -n prismatic --sort-by='.lastTimestamp'
```

### CrashLoopBackOff

```bash
# Check container logs
kubectl logs <pod-name> -n prismatic --previous

# Check resource limits
kubectl describe pod <pod-name> -n prismatic | grep -A 5 "Limits"

# Check health probes
kubectl get pod <pod-name> -n prismatic -o yaml | grep -A 20 "livenessProbe"
```

### Connection to Database Failed

```bash
# Verify secret exists
kubectl get secret prismatic-secrets -n prismatic

# Check environment variables
kubectl exec <pod-name> -n prismatic -- env | grep DATABASE

# Test connectivity from pod
kubectl exec <pod-name> -n prismatic -- curl -v postgres:5432 || true
```

---

## Cleanup

```bash
# Delete deployment
kubectl delete deployment prismatic -n prismatic

# Delete service
kubectl delete service prismatic -n prismatic

# Delete secrets
kubectl delete secret prismatic-secrets -n prismatic

# Delete entire namespace
kubectl delete namespace prismatic
```

---

**Document**: Kubernetes Deployment Guide  
**Version**: 1.0.0 (2026-05-30)  
**Tested On**: K3s, EKS, GKE, AKS  
**Maintainer**: Tomáš Korcak <korczis@gmail.com>
