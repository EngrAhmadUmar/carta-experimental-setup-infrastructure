terraform {
  required_providers {
    openstack = {
      source  = "terraform-provider-openstack/openstack"
      version = "~> 1.17"
    }
  }
  required_version = ">= 1.3.0"
}

provider "openstack" {
  # Use environment variables for authentication
  # These are set by sourcing the openrc file
} 