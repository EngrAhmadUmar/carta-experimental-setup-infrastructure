# CARTA Deployment Guide

This guide provides step-by-step instructions for deploying the CARTA infrastructure on ilifu OpenStack.

## Prerequisites

### 1. Infrastructure Setup
- Ubuntu 24.04 VM running on ilifu OpenStack
- k3s installed and running
- OpenStack volume (30GB) attached and mounted at `/data/carta-shared`
- Network security groups configured for HTTP/HTTPS access

### 2. Local Environment
- `kubectl` installed and configured with ilifu cluster access
- SSH access to ilifu VM (via bastion host)
- Access to the ilifu OpenStack dashboard

## Deployment Steps

### Step 1: Verify Cluster Access

```bash
# Export kubeconfig
export KUBECONFIG=/path/to/your/kubeconfig

# Verify cluster access
kubectl cluster-info
kubectl get nodes
```

### Step 2: Deploy Foundation Layer

The foundation layer includes:
- Namespaces for CARTA and carta-app
- OpenLDAP for user authentication
- MongoDB for application state

```bash
# Deploy foundation components
./k8s-manifests/scripts/deploy-carta-foundation.sh

# Verify deployment
kubectl -n carta get pods
kubectl -n carta get services
```

**Expected Output:**
- `ldap-deployment` pod running
- `ldap-service` service available
- `carta` namespace created

### Step 3: Deploy Application Layer

The application layer includes:
- CARTA controller deployment
- Storage PVCs and RBAC configuration
- Ingress for external access

```bash
# Deploy CARTA application
./k8s-manifests/scripts/deploy-carta-app.sh

# Verify deployment
kubectl -n carta-app get pods
kubectl -n carta-app get services
kubectl -n carta-app get ingress
```

**Expected Output:**
- `carta-controller` pod running
- `carta-controller-service` service available
- `carta-controller-ingress` ingress configured

### Step 4: Configure External Access

#### Option A: Port-Forwarding (Local Development)
For local development and testing, use port-forwarding to access CARTA directly:

```bash
# Start port-forwarding in a separate terminal
kubectl -n carta-app port-forward svc/carta-controller-service 3003:3003 3001:3001

# Add local host entry
echo "127.0.0.1 carta.local" | sudo tee -a /etc/hosts

# Access CARTA at http://carta.local/dashboard
```

**Port-Forwarding Details:**
- **Port 3003**: HTTP traffic (main application interface)
- **Port 3001**: WebSocket traffic (real-time updates and communication)
- Keep the port-forwarding session running while accessing CARTA
- Useful for development, debugging, and testing

#### Option B: Ingress Access (Production)
For production access via the ilifu VM's external IP:

```bash
# Add host entry pointing to the VM's external IP
echo "154.114.10.189 carta.local" | sudo tee -a /etc/hosts

# Access CARTA at http://carta.local
```

#### Option C: DNS Configuration (Production)
Configure your DNS provider to point `carta.yourdomain.com` to the ilifu VM's external IP.

### Step 5: Verify Deployment

#### Switching Between Access Methods
You can easily switch between port-forwarding and ingress access:

**From Port-Forwarding to Ingress:**
```bash
# Stop port-forwarding (Ctrl+C in the port-forward terminal)
# Update host entry to point to VM's external IP
sudo sed -i 's/127.0.0.1 carta.local/154.114.10.189 carta.local/' /etc/hosts

# Access CARTA at http://carta.local
```

**From Ingress to Port-Forwarding:**
```bash
# Start port-forwarding
kubectl -n carta-app port-forward svc/carta-controller-service 3003:3003 3001:3001

# Update host entry to point to localhost
sudo sed -i 's/154.114.10.189 carta.local/127.0.0.1 carta.local/' /etc/hosts

# Access CARTA at http://carta.local/dashboard
```

#### Check Pod Status
```bash
# Foundation pods
kubectl -n carta get pods -o wide

# Application pods
kubectl -n carta-app get pods -o wide

# Check for any failed pods
kubectl get pods --all-namespaces | grep -v Running
```

#### Verify Services
```bash
# Check service endpoints
kubectl -n carta get endpoints
kubectl -n carta-app get endpoints

# Verify service connectivity
kubectl -n carta-app exec -it $(kubectl -n carta-app get pods -l app=carta-controller -o jsonpath='{.items[0].metadata.name}') -- curl -s http://carta-mongo-service:27017
```

#### Test Authentication
```bash
# Check LDAP connectivity
kubectl -n carta logs -l app=ldap

# Verify MongoDB connection
kubectl -n carta-app logs -l app=mongodb
```

## Post-Deployment Verification

### 1. Access CARTA Application
- Navigate to `http://carta.local` (or your configured domain)
- Login with test user credentials
- Verify backend pod creation

### 2. Test File Access
```bash
# Check shared volume mounting
kubectl -n carta-app exec -it $(kubectl -n carta-app get pods -l app=carta-backend -o jsonpath='{.items[0].metadata.name}') -- ls -la /data

# Verify file visibility in CARTA UI
```

### 3. Monitor Backend Pod Creation
```bash
# Watch backend pod creation
kubectl -n carta-app get pods -w

# Check controller logs for authentication events
kubectl -n carta-app logs -l app=carta-controller -f
```

## Troubleshooting

### Common Issues and Solutions

#### 1. Pods Not Starting
```bash
# Check pod events
kubectl -n carta-app describe pod <pod-name>

# Check pod logs
kubectl -n carta-app logs <pod-name>

# Verify resource availability
kubectl describe node <node-name>
```

#### 2. Service Connectivity Issues
```bash
# Check service endpoints
kubectl -n carta-app get endpoints

# Test service connectivity from within cluster
kubectl -n carta-app run test-curl --rm -i --restart=Never --image=curlimages/curl -- curl -s http://carta-controller-service:3003
```

#### 3. Ingress Not Accessible
```bash
# Check ingress status
kubectl -n carta-app get ingress

# Verify Traefik is running
kubectl -n kube-system get pods -l app.kubernetes.io/name=traefik

# Check security group configuration
```

#### 4. Port-Forwarding Issues
```bash
# Verify the service exists and has endpoints
kubectl -n carta-app get svc carta-controller-service
kubectl -n carta-app get endpoints carta-controller-service

# Check if ports are already in use locally
lsof -i :3003
lsof -i :3001

# Restart port-forwarding if needed
# Kill existing port-forward process and restart
kubectl -n carta-app port-forward svc/carta-controller-service 3003:3003 3001:3001

# Verify local host entry
cat /etc/hosts | grep carta.local
```

#### 4. Volume Mounting Issues
```bash
# Verify PVC binding
kubectl -n carta-app get pvc

# Check PV status
kubectl get pv

# Verify host path exists
kubectl -n carta-app exec -it <pod-name> -- ls -la /data
```

### Debug Commands

```bash
# Get comprehensive cluster status
kubectl get all --all-namespaces

# Check events across all namespaces
kubectl get events --all-namespaces --sort-by='.lastTimestamp'

# Verify RBAC configuration
kubectl -n carta-app get serviceaccount
kubectl -n carta-app get clusterrolebinding

# Check storage classes
kubectl get storageclass
```

## Scaling and Maintenance

### Adding More Users
- Users are automatically created in LDAP on first login
- Backend pods are created dynamically per user
- No additional configuration required

### Updating Images
```bash
# Update controller image
kubectl -n carta-app set image deployment/carta-controller carta-controller=mrahmadumar/carta-controller:new-tag

# Update backend image
kubectl -n carta-app set image deployment/carta-backend carta-backend=mrahmadumar/carta-backend:new-tag
```

### Backup and Recovery
```bash
# Backup MongoDB data
kubectl -n carta-app exec -it $(kubectl -n carta-app get pods -l app=mongodb -o jsonpath='{.items[0].metadata.name}') -- mongodump --out /tmp/backup

# Backup shared data volume
# (Manual process: copy from /data/carta-shared on the VM)
```

## Security Considerations

### Current Setup (Development)
- LDAP passwords in plain text
- No TLS encryption
- HostPath volumes with broad permissions

### Production Recommendations
- Implement TLS certificates for ingress
- Use secrets for sensitive data
- Implement network policies
- Regular security updates and patches
- Backup and disaster recovery procedures

## Support and Maintenance

### Regular Health Checks
- Monitor pod status and resource usage
- Check service connectivity
- Verify volume mounting and data access
- Review application logs for errors

### Update Procedures
- Test updates in development environment
- Use rolling updates for zero-downtime deployments
- Maintain backup of working configurations
- Document all changes and configurations

For additional support or questions, refer to the main README.md or contact the development team.
