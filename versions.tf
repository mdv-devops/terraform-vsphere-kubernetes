terraform {
  required_version = ">= 1.16.0"

  required_providers {
    vsphere = {
      source  = "hashicorp/vsphere"
      version = "~> 2.0"
    }

    talos = {
      source  = "siderolabs/talos"
      version = "~> 0.12.0"
    }

    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }

    external = {
      source  = "hashicorp/external"
      version = "~> 2.0"
    }
  }
}
