#!/bin/bash

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${GREEN}🚀 Deploying Kong Ingress Controller with Helm${NC}"

# Check if helm is installed
if ! command -v helm &> /dev/null; then
    echo -e "${RED}❌ Helm is not installed. Please install Helm first.${NC}"
    echo "Visit: https://helm.sh/docs/intro/install/"
    exit 1
fi

# Check if kubectl is installed
if ! command -v kubectl &> /dev/null; then
    echo -e "${RED}❌ kubectl is not installed. Please install kubectl first.${NC}"
    exit 1
fi

echo -e "${BLUE}📦 Adding Kong Helm repository...${NC}"
helm repo add kong https://charts.konghq.com
helm repo update

echo -e "${BLUE}🏗️ Creating namespace...${NC}"
kubectl create namespace kong --dry-run=client -o yaml | kubectl apply -f -

echo -e "${BLUE}⚙️ Installing Kong Ingress Controller...${NC}"
helm upgrade --install kong kong/kong \
    --namespace kong \
    --values ../ingress-controller/helm-values.yaml \
    --wait \
    --timeout=600s

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✅ Kong Ingress Controller installed successfully!${NC}"
else
    echo -e "${RED}❌ Failed to install Kong Ingress Controller${NC}"
    exit 1
fi

echo -e "${BLUE}🔄 Waiting for Kong to be ready...${NC}"
kubectl wait --namespace kong \
    --for=condition=ready pod \
    --selector=app.kubernetes.io/name=kong \
    --timeout=300s

echo -e "${BLUE}📋 Deploying sample services...${NC}"
kubectl apply -f ../services/sample-services.yaml

echo -e "${BLUE}🔌 Applying Kong plugins and ingress configurations...${NC}"
kubectl apply -f ../ingress-controller/ingress-examples.yaml

echo -e "${GREEN}🎉 Deployment completed successfully!${NC}"
echo ""
echo -e "${YELLOW}📊 Checking deployment status:${NC}"
kubectl get pods -n kong
echo ""
kubectl get services -n kong
echo ""
kubectl get ingress -n kong

echo ""
echo -e "${YELLOW}🔗 Access Information:${NC}"
KONG_PROXY_IP=$(kubectl get service kong-proxy -n kong -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null)
if [ -z "$KONG_PROXY_IP" ]; then
    KONG_PROXY_IP=$(kubectl get service kong-proxy -n kong -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null)
fi

if [ -z "$KONG_PROXY_IP" ]; then
    echo "Kong Proxy: kubectl port-forward -n kong service/kong-proxy 8080:80"
    echo "Kong Admin: kubectl port-forward -n kong service/kong-admin 8001:8001"
    echo "Kong Manager: kubectl port-forward -n kong service/kong-manager 8002:8002"
else
    echo "Kong Proxy: http://$KONG_PROXY_IP"
    echo "Kong Admin: kubectl port-forward -n kong service/kong-admin 8001:8001"
    echo "Kong Manager: kubectl port-forward -n kong service/kong-manager 8002:8002"
fi

echo ""
echo -e "${YELLOW}🧪 Test API endpoints:${NC}"
echo "# Test with API key"
echo "curl -H 'apikey: mobile-app-key-123' http://localhost:8080/users"
echo "curl -H 'apikey: web-app-key-456' http://localhost:8080/orders"
echo ""
echo "# Test JWT (for payments)"
echo "# First generate JWT token, then:"
echo "curl -H 'Authorization: Bearer <JWT_TOKEN>' http://localhost:8080/payments"

echo ""
echo -e "${YELLOW}📖 Next steps:${NC}"
echo "1. Set up port forwarding if using local cluster"
echo "2. Configure DNS if using cloud LoadBalancer"
echo "3. Set up SSL certificates"
echo "4. Configure monitoring and logging"
echo "5. Review security policies"