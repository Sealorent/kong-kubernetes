#!/bin/bash

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Get script directory and project root
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

echo -e "${GREEN}🚀 Deploying Kong Gateway on Kubernetes${NC}"

# Check if kubectl is installed
if ! command -v kubectl &> /dev/null; then
    echo -e "${RED}❌ kubectl is not installed. Please install kubectl first.${NC}"
    exit 1
fi

echo -e "${BLUE}🏗️ Creating namespace and PostgreSQL...${NC}"
kubectl apply -f "$PROJECT_ROOT/manifests/01-namespace.yaml"
kubectl apply -f "$PROJECT_ROOT/manifests/02-postgres.yaml"

echo -e "${BLUE}⏳ Waiting for PostgreSQL to be ready...${NC}"
kubectl wait --for=condition=ready pod -l app=postgres -n kong --timeout=300s

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✅ PostgreSQL is ready!${NC}"
else
    echo -e "${RED}❌ PostgreSQL failed to start${NC}"
    exit 1
fi

echo -e "${BLUE}🔄 Running Kong database migration...${NC}"
kubectl apply -f "$PROJECT_ROOT/manifests/03-kong-migration.yaml"
kubectl wait --for=condition=complete job/kong-migration -n kong --timeout=300s

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✅ Database migration completed!${NC}"
else
    echo -e "${RED}❌ Database migration failed${NC}"
    kubectl logs -n kong job/kong-migration
    exit 1
fi

echo -e "${BLUE}🦍 Deploying Kong Gateway...${NC}"
kubectl apply -f "$PROJECT_ROOT/manifests/04-kong-deployment.yaml"

echo -e "${BLUE}⏳ Waiting for Kong to be ready...${NC}"
kubectl wait --for=condition=ready pod -l app=kong -n kong --timeout=300s

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✅ Kong Gateway is ready!${NC}"
else
    echo -e "${RED}❌ Kong Gateway failed to start${NC}"
    kubectl logs -n kong deployment/kong
    exit 1
fi

echo -e "${BLUE}📋 Deploying sample services...${NC}"
kubectl apply -f "$PROJECT_ROOT/services/sample-services.yaml"

echo -e "${GREEN}🎉 Kong Gateway deployment completed successfully!${NC}"
echo ""
echo -e "${YELLOW}📊 Checking deployment status:${NC}"
kubectl get pods -n kong
echo ""
kubectl get services -n kong

echo ""
echo -e "${YELLOW}🔗 Access Information:${NC}"
KONG_PROXY_IP=$(kubectl get service kong-proxy -n kong -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null)
if [ -z "$KONG_PROXY_IP" ]; then
    KONG_PROXY_IP=$(kubectl get service kong-proxy -n kong -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null)
fi

if [ -z "$KONG_PROXY_IP" ]; then
    echo "Kong Proxy: kubectl port-forward -n kong service/kong-proxy 8080:80"
    echo "Kong Admin: kubectl port-forward -n kong service/kong-admin 8001:8001"
else
    echo "Kong Proxy: http://$KONG_PROXY_IP"
    echo "Kong Admin: kubectl port-forward -n kong service/kong-admin 8001:8001"
fi

echo ""
echo -e "${YELLOW}⚙️ Next Steps:${NC}"
echo "1. Set up port forwarding for Kong Admin API:"
echo "   kubectl port-forward -n kong service/kong-admin 8001:8001"
echo ""
echo "2. Configure Kong services and routes:"
echo "   ./scripts/configure-kong.sh"
echo ""
echo "3. Test the setup:"
echo "   curl http://localhost:8001/status"

echo ""
echo -e "${YELLOW}📖 Documentation:${NC}"
echo "- Kong Gateway Guide: docs/kong-gateway-guide.md"
echo "- Authentication Guide: docs/authentication-guide.md"
echo "- Rate Limiting Guide: docs/rate-limiting-guide.md"