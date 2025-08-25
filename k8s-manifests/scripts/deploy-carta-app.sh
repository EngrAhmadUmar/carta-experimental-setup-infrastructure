#!/bin/bash

# CARTA Application Deployment Script for K3s
# This script deploys the complete CARTA application stack

set -e

echo "🚀 Deploying CARTA Application Stack to K3s Cluster..."

# Check if kubectl is available
if ! command -v kubectl &> /dev/null; then
    echo "❌ kubectl is not installed or not in PATH"
    exit 1
fi

# Check if kubeconfig exists
if [ ! -f "../k3s-config.yaml" ]; then
    echo "❌ k3s-config.yaml not found. Please ensure you have the kubeconfig file."
    exit 1
fi

echo "📋 Applying manifests in order..."

# 1. Create namespace and resource quota
echo "📁 Creating carta-app namespace..."
kubectl --kubeconfig=../k3s-config.yaml apply -f ../carta-app/01-namespace.yaml

# 2. Create storage PVCs
echo "💾 Creating storage PVCs..."
kubectl --kubeconfig=../k3s-config.yaml apply -f ../carta-app/02-storage-pvcs.yaml

# 3. Create RBAC resources
echo "🔐 Creating RBAC resources..."
kubectl --kubeconfig=../k3s-config.yaml apply -f ../carta-app/04-rbac.yaml

# 4. Deploy MongoDB stack
echo "🗄️  Deploying MongoDB stack..."
kubectl --kubeconfig=../k3s-config.yaml apply -f ../carta-app/05-mongodb-stack.yaml

# 5. Deploy CARTA controller stack
echo "🎮 Deploying CARTA controller stack..."
kubectl --kubeconfig=../k3s-config.yaml apply -f ../carta-app/06-carta-controller-stack.yaml

# 6. Deploy Ingress
echo "🌐 Deploying Ingress configuration..."
kubectl --kubeconfig=../k3s-config.yaml apply -f ../carta-app/07-carta-ingress.yaml

echo "⏳ Waiting for all pods to be ready..."
kubectl --kubeconfig=../k3s-config.yaml -n carta-app wait --for=condition=ready pod -l app=carta-controller --timeout=600s
kubectl --kubeconfig=../k3s-config.yaml -n carta-app wait --for=condition=ready pod -l app=mongodb --timeout=300s

echo "✅ CARTA Application deployment completed!"
echo ""
echo "📊 Current status:"
kubectl --kubeconfig=../k3s-config.yaml -n carta-app get all
echo ""
echo "🔑 Credentials:"
echo "  MongoDB:"
echo "    - Username: admin"
echo "    - Password: mongopass"
echo "    - Database: carta"
echo "  LDAP:"
echo "    - Admin DN: cn=admin,dc=carta,dc=local"
echo "    - Password: adminpass"
echo ""
echo "🌐 Access Information:"
echo "  - Add this entry to your /etc/hosts file:"
echo "    154.114.10.189 carta.k3s.ilifu.local"
echo "  - Access URL: https://carta.k3s.ilifu.local"
echo ""
echo "📝 Next Steps:"
echo "  1. Add the hosts entry to access the application"
echo "  2. Create JWT private key secret if needed:"
echo "     kubectl create secret generic carta-jwt-key --from-file=private.pem=/path/to/private.pem --namespace=carta-app"
echo "  3. Monitor the application:"
echo "     kubectl --kubeconfig=../k3s-config.yaml -n carta-app logs -f deployment/carta-controller"
echo ""
echo "🔍 Troubleshooting:"
echo "  - Check pod status: kubectl --kubeconfig=../k3s-config.yaml -n carta-app get pods"
echo "  - Check service status: kubectl --kubeconfig=../k3s-config.yaml -n carta-app get svc"
echo "  - Check ingress status: kubectl --kubeconfig=../k3s-config.yaml -n carta-app get ingress" 