# Kong Ingress Controller Setup Guide

## 🎯 Purpose
Kong Ingress Controller provides Kubernetes-native API Gateway using CRDs and Ingress resources. Perfect for cloud-native applications with GitOps workflows and declarative configuration.

## 🏗️ Architecture
```
Client → LoadBalancer → Kong Proxy → Backend Services
                ↓
        Ingress Controller → Kubernetes API Server
                ↓
        KongPlugin/KongConsumer CRDs
```

## 📋 Prerequisites
- Kubernetes cluster (1.19+)
- Helm 3.x
- kubectl configured
- 2GB+ available memory

## 🚀 Quick Deployment

### 1. Install with Helm
```bash
# Add Kong Helm repository
helm repo add kong https://charts.konghq.com
helm repo update

# Install Kong Ingress Controller
helm install kong kong/kong \
  --namespace kong \
  --create-namespace \
  --values ingress-controller/helm-values.yaml
```

### 2. Deploy Sample Services
```bash
kubectl apply -f services/sample-services.yaml
```

### 3. Apply Kong Configuration
```bash
kubectl apply -f ingress-controller/ingress-examples.yaml
```

### 4. Verify Deployment
```bash
kubectl get pods -n kong
kubectl get ingress -n kong
```

## 🔧 Configuration with CRDs

### KongPlugin Resources

#### Rate Limiting Plugin
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: rate-limiting-plugin
  namespace: kong
plugin: rate-limiting
config:
  minute: 100
  hour: 1000
  policy: local
  fault_tolerant: true
  hide_client_headers: false
```

#### Authentication Plugins
```yaml
# API Key Authentication
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: key-auth-plugin
plugin: key-auth
config:
  key_names: ["apikey", "x-api-key"]
  hide_credentials: true
---
# JWT Authentication
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: jwt-auth-plugin
plugin: jwt
config:
  uri_param_names: ["jwt"]
  cookie_names: ["jwt"]
  header_names: ["authorization"]
  claims_to_verify: ["exp"]
```

### Ingress Resources with Plugins

#### Basic Ingress with Authentication
```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: user-service-ingress
  namespace: kong
  annotations:
    kubernetes.io/ingress.class: kong
    konghq.com/plugins: key-auth-plugin,rate-limiting-plugin
    konghq.com/strip-path: "true"
spec:
  rules:
  - host: api.example.com
    http:
      paths:
      - path: /users
        pathType: Prefix
        backend:
          service:
            name: user-service
            port:
              number: 80
```

#### Advanced Ingress with Multiple Plugins
```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: payment-service-ingress
  annotations:
    konghq.com/plugins: jwt-auth-plugin,cors-plugin,request-size-limiting
    konghq.com/protocols: https
    konghq.com/https-redirect-status-code: "301"
spec:
  tls:
  - hosts:
    - api.example.com
    secretName: api-tls-secret
  rules:
  - host: api.example.com
    http:
      paths:
      - path: /payments
        pathType: Prefix
        backend:
          service:
            name: payment-service
            port:
              number: 80
```

### KongConsumer and Credentials

#### Consumer with API Key
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongConsumer
metadata:
  name: mobile-app-consumer
  namespace: kong
username: mobile-app
custom_id: "mobile-app-001"
---
apiVersion: v1
kind: Secret
metadata:
  name: mobile-app-apikey
  namespace: kong
  labels:
    konghq.com/credential: key-auth
stringData:
  key: mobile-app-key-123
```

#### Consumer with JWT Credentials
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongConsumer
metadata:
  name: web-app-consumer
username: web-app
---
apiVersion: v1
kind: Secret
metadata:
  name: web-app-jwt
  labels:
    konghq.com/credential: jwt
stringData:
  key: web-jwt-key
  secret: web-jwt-secret-very-long-string-for-security
  algorithm: HS256
```

## 🔌 Advanced Plugin Configurations

### Request/Response Transformation
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: request-transformer
plugin: request-transformer
config:
  add:
    headers:
    - "X-Service-Version:1.0"
    - "X-Request-ID:$(uuid)"
  remove:
    headers:
    - "X-Internal-Header"
  replace:
    headers:
    - "User-Agent:Kong-Gateway"
```

### Circuit Breaker
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: circuit-breaker
plugin: proxy-cache
config:
  response_code: [200, 301, 404]
  request_method: ["GET", "HEAD"]
  content_type: ["text/plain", "application/json"]
  cache_ttl: 300
  strategy: memory
```

### IP Restriction
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: ip-restriction
plugin: ip-restriction
config:
  allow:
  - "192.168.1.0/24"
  - "10.0.0.0/8"
  deny:
  - "192.168.1.100"
```

## 🧪 Testing and Validation

### API Key Testing
```bash
# Get Kong proxy URL
KONG_PROXY=$(kubectl get service kong-proxy -n kong -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

# Test with valid API key
curl -H "apikey: mobile-app-key-123" \
  http://$KONG_PROXY/users

# Test without API key (should get 401)
curl http://$KONG_PROXY/users

# Test rate limiting
for i in {1..105}; do
  curl -H "apikey: mobile-app-key-123" \
    http://$KONG_PROXY/users
done
```

### JWT Testing
```bash
# Generate JWT token (example using online tool or library)
# Header: {"alg":"HS256","typ":"JWT"}
# Payload: {"iss":"web-jwt-key","exp":1735689600}
# Secret: web-jwt-secret-very-long-string-for-security

JWT_TOKEN="eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9..."

curl -H "Authorization: Bearer $JWT_TOKEN" \
  http://$KONG_PROXY/payments
```

## 📊 Monitoring and Observability

### Prometheus Integration
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: prometheus-plugin
plugin: prometheus
config:
  per_consumer: true
  status_code_metrics: true
  latency_metrics: true
  bandwidth_metrics: true
```

### Logging Configuration
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: file-log
plugin: file-log
config:
  path: "/tmp/file.log"
  reopen: true
---
# HTTP Log to external service
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: http-log
plugin: http-log
config:
  http_endpoint: "http://log-collector.monitoring.svc.cluster.local:8080/logs"
  method: "POST"
  timeout: 10000
  keepalive: 60000
```

### Distributed Tracing
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: zipkin-tracing
plugin: zipkin
config:
  http_endpoint: "http://zipkin.monitoring.svc.cluster.local:9411/api/v2/spans"
  sample_ratio: 0.1
  include_credential: true
```

## 🔒 Security Best Practices

### TLS Configuration
```yaml
# Create TLS secret
apiVersion: v1
kind: Secret
metadata:
  name: api-tls-secret
  namespace: kong
type: kubernetes.io/tls
data:
  tls.crt: LS0tLS1CRUdJTi... # base64 encoded cert
  tls.key: LS0tLS1CRUdJTi... # base64 encoded key
```

### CORS Configuration
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: cors-plugin
plugin: cors
config:
  origins:
  - "https://app.example.com"
  - "https://admin.example.com"
  methods:
  - GET
  - POST
  - PUT
  - DELETE
  - OPTIONS
  headers:
  - Accept
  - Authorization
  - Content-Type
  - X-Requested-With
  exposed_headers:
  - X-Auth-Token
  - X-Request-ID
  credentials: true
  max_age: 3600
  preflight_continue: false
```

### Bot Detection
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: bot-detection
plugin: bot-detection
config:
  blacklist:
  - "curl/*"
  - "python-requests/*"
  whitelist:
  - "GoogleBot"
  - "BingBot"
```

## 🚨 Troubleshooting

### Common Issues

#### Ingress Not Working
```bash
# Check ingress controller logs
kubectl logs -n kong deployment/kong

# Verify ingress class
kubectl get ingress -n kong -o yaml | grep "kubernetes.io/ingress.class"

# Check Kong configuration
kubectl exec -n kong deployment/kong -- kong config db_export
```

#### Plugin Not Applied
```bash
# Check plugin status
kubectl get kongplugin -n kong

# Verify plugin configuration
kubectl describe kongplugin rate-limiting-plugin -n kong

# Check Kong admin API
kubectl port-forward -n kong service/kong-admin 8001:8001
curl http://localhost:8001/plugins
```

#### Consumer Authentication Issues
```bash
# Check consumer creation
kubectl get kongconsumer -n kong

# Verify credentials
kubectl get secrets -n kong -l konghq.com/credential

# Test credential association
curl http://localhost:8001/consumers/mobile-app/key-auth
```

## 📈 Scaling and Performance

### Horizontal Pod Autoscaling
```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: kong-hpa
  namespace: kong
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: kong
  minReplicas: 2
  maxReplicas: 10
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 70
  - type: Resource
    resource:
      name: memory
      target:
        type: Utilization
        averageUtilization: 80
```

### Performance Tuning
```yaml
# In helm-values.yaml
env:
  nginx_worker_processes: "auto"
  nginx_worker_connections: "4096"
  mem_cache_size: "128m"
  
resources:
  limits:
    cpu: "2"
    memory: "2Gi"
  requests:
    cpu: "500m"
    memory: "1Gi"
```

## 🔄 GitOps Integration

### ArgoCD Application
```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: kong-ingress-controller
  namespace: argocd
spec:
  project: default
  source:
    repoURL: https://github.com/your-org/kong-k8s-config
    targetRevision: HEAD
    path: ingress-controller
  destination:
    server: https://kubernetes.default.svc
    namespace: kong
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
```

### Flux Configuration
```yaml
apiVersion: source.toolkit.fluxcd.io/v1beta1
kind: GitRepository
metadata:
  name: kong-config
  namespace: flux-system
spec:
  interval: 1m
  ref:
    branch: main
  url: https://github.com/your-org/kong-k8s-config
---
apiVersion: kustomize.toolkit.fluxcd.io/v1beta1
kind: Kustomization
metadata:
  name: kong-ingress
  namespace: flux-system
spec:
  interval: 10m
  path: "./ingress-controller"
  prune: true
  sourceRef:
    kind: GitRepository
    name: kong-config
```

## 🎯 Advanced Use Cases

### Multi-Environment Setup
```yaml
# staging-values.yaml
env:
  log_level: "debug"
resources:
  requests:
    cpu: "100m"
    memory: "256Mi"

# production-values.yaml  
env:
  log_level: "warn"
resources:
  requests:
    cpu: "500m"
    memory: "1Gi"
autoscaling:
  enabled: true
  minReplicas: 3
```

### Blue-Green Deployments
```yaml
# Blue environment
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: app-blue
  annotations:
    konghq.com/plugins: traffic-splitting
spec:
  rules:
  - http:
      paths:
      - path: /app
        backend:
          service:
            name: app-blue
            port:
              number: 80
---
# Traffic splitting plugin
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: traffic-splitting
plugin: request-termination
config:
  status_code: 200
  message: "Blue environment"
```