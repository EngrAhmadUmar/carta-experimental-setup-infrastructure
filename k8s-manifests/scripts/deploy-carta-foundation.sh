#!/bin/bash

# CARTA Foundation Deployment Script
# This script deploys the foundational dependencies for the CARTA application

set -e

echo "🚀 Deploying CARTA Foundation to K3s Cluster..."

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
echo "📁 Creating carta namespace..."
kubectl --kubeconfig=../k3s-config.yaml apply -f ../carta-foundation/01-namespace.yaml

# 2. Deploy OpenLDAP
echo "🔐 Deploying OpenLDAP server..."
kubectl --kubeconfig=../k3s-config.yaml apply -f ../carta-foundation/02-ldap-manifests.yaml

# 3. Deploy MongoDB
echo "🗄️  Deploying MongoDB database..."
kubectl --kubeconfig=../k3s-config.yaml apply -f ../carta-foundation/03-mongodb-manifests.yaml

echo "⏳ Waiting for all pods to be ready..."
kubectl --kubeconfig=../k3s-config.yaml -n carta wait --for=condition=ready pod -l app=ldap-server --timeout=300s
kubectl --kubeconfig=../k3s-config.yaml -n carta wait --for=condition=ready pod -l app=mongodb --timeout=300s

echo "✅ CARTA Foundation deployment completed!"
echo ""
echo "📊 Current status:"
kubectl --kubeconfig=../k3s-config.yaml -n carta get all
echo ""
echo "🔑 Credentials:"
echo "  OpenLDAP:"
echo "    - Admin DN: cn=admin,dc=carta,dc=local"
echo "    - Password: adminpass"
echo "  MongoDB:"
echo "    - Username: admin"
echo "    - Password: mongopass"
echo "    - Database: carta"
echo ""
echo "🌐 Services:"
echo "  - LDAP: ldap-service.carta.svc.cluster.local:389"
echo "  - MongoDB: mongo-service.carta.svc.cluster.local:27017" 