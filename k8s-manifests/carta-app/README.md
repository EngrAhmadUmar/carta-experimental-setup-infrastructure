# 🚀 CARTA Application Stack for K3s

This directory contains the complete Kubernetes manifests for deploying the CARTA application on your K3s cluster.

## 📋 **Architecture Overview**

The CARTA application stack consists of:

- **CARTA Controller**: Main application with dual containers (OpenLDAP + CARTA Controller)
- **MongoDB**: Database for session and configuration data
- **Traefik Ingress**: External access with WebSocket support
- **Persistent Storage**: Local-path storage for data persistence
- **RBAC**: Service account with cluster-wide permissions for backend pod management

## 🗂️ **File Structure**

```
carta-app/
├── 01-namespace.yaml          # Namespace and resource quotas
├── 02-storage-pvcs.yaml       # All PersistentVolumeClaims
├── 03-config-and-secrets.yaml # ConfigMaps and Secrets
├── 04-rbac.yaml              # ServiceAccount, ClusterRole, ClusterRoleBinding
├── 05-mongodb-stack.yaml     # MongoDB StatefulSet and Service
├── 06-carta-controller-stack.yaml # Main CARTA Deployment and Service
├── 07-carta-ingress.yaml     # Traefik Ingress configuration
├── deploy-carta-app.sh       # Automated deployment script
└── README.md                 # This file
```

## 🚀 **Quick Deployment**

### **Prerequisites**
- K3s cluster running (your foundation should be deployed)
- `kubectl` installed locally
- `k3s-config.yaml` in the parent directory

### **Deploy the Application**

```bash
cd carta-app
./deploy-carta-app.sh
```

## 🔧 **Configuration Details**

### **Storage Configuration**
- All PVCs use `local-path` StorageClass (K3s default)
- Access mode changed to `ReadWriteOnce` (RWO) for K3s compatibility
- Total storage: ~11GB across all components

### **Network Configuration**
- **Internal Services**: ClusterIP for secure internal communication
- **External Access**: Traefik Ingress with WebSocket support
- **Host**: `carta.k3s.ilifu.local` (add to `/etc/hosts`)

### **Security Configuration**
- **JWT Secret**: Configurable via Kubernetes Secret
- **LDAP Integration**: Uses existing foundation LDAP
- **RBAC**: Service account with cluster-wide permissions

## 🌐 **Access Configuration**

### **1. Add Host Entry**
Add this line to your `/etc/hosts` file:
```
154.114.10.189 carta.k3s.ilifu.local
```

### **2. Access URLs**
- **Main Application**: https://carta.k3s.ilifu.local
- **Health Check**: https://carta.k3s.ilifu.local/health
- **WebSocket**: wss://carta.k3s.ilifu.local/ws

## 🔑 **Credentials**

### **MongoDB**
- **Username**: `admin`
- **Password**: `mongopass`
- **Database**: `carta`

### **LDAP**
- **Admin DN**: `cn=admin,dc=carta,dc=local`
- **Password**: `adminpass`

## 📊 **Resource Requirements**

### **Memory**
- CARTA Controller: 1-2GB
- MongoDB: 512MB-1GB
- OpenLDAP: 256-512MB
- **Total**: ~2-4GB

### **CPU**
- CARTA Controller: 500m-1000m
- MongoDB: 250-500m
- OpenLDAP: 100-300m
- **Total**: ~850m-1800m

### **Storage**
- Application Data: 5GB
- Logs: 2GB
- Sessions: 1GB
- Cache: 1GB
- MongoDB: 2GB
- **Total**: ~11GB

## 🔍 **Monitoring and Troubleshooting**

### **Check Application Status**
```bash
kubectl --kubeconfig=../k3s-config.yaml -n carta-app get all
```

### **View Application Logs**
```bash
kubectl --kubeconfig=../k3s-config.yaml -n carta-app logs -f deployment/carta-controller
```

### **Check Ingress Status**
```bash
kubectl --kubeconfig=../k3s-config.yaml -n carta-app get ingress
```

### **Test Database Connectivity**
```bash
kubectl --kubeconfig=../k3s-config.yaml -n carta-app exec -it deployment/carta-controller -- mongosh "mongodb://admin:mongopass@carta-mongo-service:27017/carta?authSource=admin"
```

## 🔐 **Security Considerations**

### **Production Deployment**
1. **Change Default Passwords**: Update all secrets in `03-config-and-secrets.yaml`
2. **JWT Private Key**: Create proper JWT private key secret
3. **TLS Certificate**: Configure proper SSL certificate for Traefik
4. **Network Policies**: Implement network policies for pod-to-pod communication
5. **Resource Limits**: Adjust resource limits based on actual usage

### **JWT Private Key Setup**
```bash
# Generate private key
openssl genrsa -out private.pem 2048

# Create Kubernetes secret
kubectl create secret generic carta-jwt-key \
  --from-file=private.pem=./private.pem \
  --namespace=carta-app
```

## 🧹 **Cleanup**

To remove the entire CARTA application stack:
```bash
kubectl --kubeconfig=../k3s-config.yaml delete namespace carta-app
```

## 📝 **Notes**

- The application uses your existing foundation services (LDAP and MongoDB from the `carta` namespace)
- WebSocket support is configured for real-time communication
- Sticky sessions are enabled for better user experience
- All storage is persistent and survives pod restarts
- The deployment includes comprehensive health checks and monitoring

## 🆘 **Support**

For issues or questions:
1. Check the application logs
2. Verify all services are running
3. Ensure network connectivity
4. Review resource usage and limits 