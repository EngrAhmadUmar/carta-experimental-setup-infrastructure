# your Kubernetes cluster name here
cluster_name = "carta-research-cluster-v2"

# list of availability zones available in your OpenStack cluster
#az_list = ["nova"]

# SSH key to use for access to nodes
public_key_path = "~/.ssh/id_rsa.pub"
import_keypair = true
ssh_key_name = "ilifu-k8s-key"

# image to use for bastion, masters, standalone etcd instances, and nodes
image = "20250728-noble"

# user on the node (ex. core on Container Linux, ubuntu on Ubuntu, etc.)
ssh_user = "ubuntu"

# 0|1 bastion nodes
number_of_bastions = 1

flavor_bastion = "035a4242-ffe3-4c4c-b2fa-eddf1c57f2bc" # ilifu-A

# standalone etcds
number_of_etcd = 0

# masters
number_of_k8s_masters = 1

number_of_k8s_masters_no_etcd = 0

number_of_k8s_masters_no_floating_ip = 0

number_of_k8s_masters_no_floating_ip_no_etcd = 0

flavor_k8s_master = "afa3b301-4a91-4016-ba1b-19169d13ad8e" # ilifu-D (4 vCPU, 32GB RAM)

k8s_masters = {
  # "master-1" = {
  #   "az"          = "nova"
  #   "flavor"      = "<UUID>"
  #   "floating_ip" = true
  #   "etcd" = true
  # },
  # "master-2" = {
  #   "az"          = "nova"
  #   "flavor"      = "<UUID>"
  #   "floating_ip" = false
  #   "etcd" = true
  # },
  # "master-3" = {
  #   "az"          = "nova"
  #   "flavor"      = "<UUID>"
  #   "floating_ip" = true
  #   "etcd" = true
  # },
}


# nodes
number_of_k8s_nodes = 2

number_of_k8s_nodes_no_floating_ip = 0

flavor_k8s_node = "59f32424-b187-496e-bfc9-6597e146704b" # ilifu-E (8 vCPU, 64GB RAM)

# GlusterFS
# either 0 or more than one
#number_of_gfs_nodes_no_floating_ip = 0
#gfs_volume_size_in_gb = 500
# Container Linux does not support GlusterFS
#image_gfs = "<image name>"
# May be different from other nodes
#ssh_user_gfs = "ubuntu"
#flavor_gfs_node = "<UUID>"

# networking
network_name = "carta-research-cluster-v2-internal"

# Use a existing network with the name of network_name. Set to false to create a network with name of network_name.
use_existing_network = false

external_net = "f99ab9af-902c-494b-abfc-32ccd5716234"

subnet_cidr = "10.0.0.0/24"

floatingip_pool = "Ext_Floating_IP"

# Prefer persistent boot volumes for reproducibility and stability.
master_root_volume_size_in_gb = 100
node_root_volume_size_in_gb = 100
bastion_root_volume_size_in_gb = 40
master_volume_type = "__DEFAULT__"
node_volume_type = "__DEFAULT__"

bastion_allowed_remote_ips = ["0.0.0.0/0"]

# Allow direct ingress testing on the master floating IP:
# - 80/443 for Traefik and HTTP(S) routes
# - NodePort range for ingress-nginx NodePort service (e.g. 32076)
master_allowed_ports = [
  {
    "protocol"       = "tcp"
    "port_range_min" = 80
    "port_range_max" = 80
    "remote_ip_prefix" = "0.0.0.0/0"
  },
  {
    "protocol"       = "tcp"
    "port_range_min" = 443
    "port_range_max" = 443
    "remote_ip_prefix" = "0.0.0.0/0"
  },
  {
    "protocol"       = "tcp"
    "port_range_min" = 30000
    "port_range_max" = 32767
    "remote_ip_prefix" = "0.0.0.0/0"
  }
]

# Force port security to be null. Some cloud providers do not allow to set port security.
# force_null_port_security = false
