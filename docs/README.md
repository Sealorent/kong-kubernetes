# Kong on Kubernetes: Complete Guide

## Overview

This repository provides two different approaches to deploy Kong on Kubernetes, each serving different purposes and use cases.

## 🔄 Kong Gateway vs Kong Ingress Controller

### Kong Gateway (Traditional Approach)
**Purpose**: Direct API Gateway deployment with manual configuration via Admin API

**Key Features**:
- Direct Kong deployment with PostgreSQL
- Manual service/route configuration via REST API
- Full control over Kong configuration
- Suitable for existing Kong users migrating to K8s
- Requires external configuration management

**Use Cases**:
- Legacy applications migration
- Complex routing requirements
- Custom plugin development
- Multi-environment deployments with shared configuration

### Kong Ingress Controller (Kubernetes-Native)
**Purpose**: Kubernetes-native API Gateway using CRDs and Ingress resources

**Key Features**:
- Native Kubernetes integration
- Configuration via Kubernetes manifests
- Automatic service discovery
- GitOps-friendly declarative configuration
- Built-in Kubernetes RBAC integration

**Use Cases**:
- Cloud-native applications
- Kubernetes-first architecture
- GitOps workflows
- Teams familiar with Kubernetes patterns
- Simplified operations and maintenance

## 📊 Comparison Table

| Feature | Kong Gateway | Kong Ingress Controller |
|---------|--------------|------------------------|
| **Configuration** | REST API calls | Kubernetes manifests |
| **Service Discovery** | Manual registration | Automatic via K8s services |
| **Deployment** | Custom manifests | Helm charts |
| **Learning Curve** | Kong-specific | Kubernetes-native |
| **GitOps Support** | Limited | Full support |
| **Scalability** | Manual scaling | K8s native scaling |
| **Monitoring** | External setup | K8s native metrics |

## 🎯 Which One to Choose?

### Choose Kong Gateway if:
- Migrating from existing Kong deployment
- Need complex custom configurations
- Have Kong expertise in team
- Require specific Kong features not available in KIC

### Choose Kong Ingress Controller if:
- Building new Kubernetes-native applications
- Want GitOps workflows
- Prefer declarative configuration
- Need tight Kubernetes integration
- Want simplified operations

## 📁 Repository Structure

```
kong-k8s/
├── docs/                          # Documentation
│   ├── README.md                  # This file
│   ├── kong-gateway-guide.md      # Kong Gateway setup guide
│   └── kong-ingress-guide.md      # Kong Ingress Controller guide
├── manifests/                     # Kong Gateway manifests
│   ├── 01-namespace.yaml
│   ├── 02-postgres.yaml
│   ├── 03-kong-migration.yaml
│   └── 04-kong-deployment.yaml
├── ingress-controller/            # Kong Ingress Controller setup
│   ├── helm-values.yaml
│   ├── ingress-examples.yaml
│   └── plugins-examples.yaml
├── services/                      # Sample services
│   └── sample-services.yaml
└── scripts/                       # Configuration scripts
    ├── configure-kong.sh
    ├── deploy-gateway.sh
    └── deploy-ingress-controller.sh
```

## 🚀 Quick Start

### Option 1: Kong Gateway
```bash
# Deploy Kong Gateway
./scripts/deploy-gateway.sh

# Configure services and routes
./scripts/configure-kong.sh
```

### Option 2: Kong Ingress Controller
```bash
# Deploy Kong Ingress Controller
./scripts/deploy-ingress-controller.sh

# Apply ingress configurations
kubectl apply -f ingress-controller/ingress-examples.yaml
```

## 📖 Detailed Guides

- [Kong Gateway Setup Guide](kong-gateway-guide.md)
- [Kong Ingress Controller Setup Guide](kong-ingress-guide.md)

## 🔧 Features Implemented

### Authentication
- API Key authentication
- JWT authentication
- Basic authentication
- OAuth2 (Ingress Controller)

### Rate Limiting
- Per-minute/hour limits
- Consumer-based limiting
- Global rate limiting
- Redis-backed rate limiting (Ingress Controller)

### Traffic Management
- Load balancing
- Circuit breaker
- Request/response transformation
- CORS handling

### Security
- IP restriction
- Request size limiting
- Bot detection
- Security headers

### Observability
- Prometheus metrics
- Request logging
- Distributed tracing
- Health checks

## 🏗️ Architecture Diagrams

### Kong Gateway Architecture
```
Internet → LoadBalancer → Kong Gateway → Services
                ↓
            Admin API → PostgreSQL
```

### Kong Ingress Controller Architecture
```
Internet → LoadBalancer → Kong Proxy → Services
                ↓
        Ingress Controller → Kubernetes API
```

## 📝 Next Steps

1. Choose your deployment approach
2. Follow the respective setup guide
3. Configure your services
4. Set up monitoring and logging
5. Implement security policies
6. Test and validate your setup