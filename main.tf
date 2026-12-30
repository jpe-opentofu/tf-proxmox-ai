terraform {
  required_version = ">= 1.11"
  cloud {
    workspaces {}
  }
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.127.0"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "6.75.0"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "5.14.0"
    }
  }
}

provider "vault" {
  skip_child_token = true
}

ephemeral "vault_kv_secret_v2" "proxmox" {
  mount = var.proxmox_kv_mount
  name  = var.proxmox_secret_path

  lifecycle {
    postcondition {
      condition     = can(regex("^https://[a-zA-Z0-9.-]+(:[0-9]+)?/?$", self.data.PROXMOX_VE_ENDPOINT))
      error_message = "The Proxmox API endpoint must be an HTTPS base address without a path, query, or embedded credentials."
    }
  }
}

ephemeral "vault_kv_secret_v2" "object_storage" {
  mount = var.object_storage_kv_mount
  name  = var.object_storage_secret_path

  lifecycle {
    postcondition {
      condition     = can(regex("^https://[a-zA-Z0-9.-]+(:[0-9]+)?/?$", self.data.S3_ENDPOINT))
      error_message = "The object-storage endpoint must be an HTTPS base address without a path, query, or embedded credentials."
    }
  }
}

provider "proxmox" {
  endpoint  = ephemeral.vault_kv_secret_v2.proxmox.data.PROXMOX_VE_ENDPOINT
  api_token = ephemeral.vault_kv_secret_v2.proxmox.data.PROXMOX_VE_API_TOKEN
  insecure  = lower(try(ephemeral.vault_kv_secret_v2.proxmox.data.PROXMOX_VE_INSECURE, "false")) == "true"
}

provider "aws" {
  region                      = ephemeral.vault_kv_secret_v2.object_storage.data.S3_REGION
  access_key                  = ephemeral.vault_kv_secret_v2.object_storage.data.S3_ACCESS_KEY_ID
  secret_key                  = ephemeral.vault_kv_secret_v2.object_storage.data.S3_SECRET_ACCESS_KEY
  s3_use_path_style           = true
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_region_validation      = true
  skip_requesting_account_id  = true
  endpoints {
    s3 = ephemeral.vault_kv_secret_v2.object_storage.data.S3_ENDPOINT
  }
}

data "vault_kv_secret_v2" "deployment" {
  mount = var.deployment_kv_mount
  name  = var.deployment_kv_path

  lifecycle {
    postcondition {
      condition = (
        can(jsondecode(self.data["json"])[var.deployment_section].hosts) &&
        can(jsondecode(self.data["json"]).isolated_networks[var.network_key].vlan) &&
        can(jsondecode(self.data["json"]).domain) && can(jsondecode(self.data["json"]).nodes)
      )
      error_message = "The desired-state object must provide hosts, a network VLAN, a DNS domain, and parent-node metadata."
    }
  }
}

locals {
  # The document is non-secret configuration, so the KV read is unmarked.
  deployment = jsondecode(nonsensitive(data.vault_kv_secret_v2.deployment.data["json"]))
  section    = local.deployment[var.deployment_section]
}

module "llm_edge" {
  source = "./modules/llm-edge"

  hosts = { for name, host in local.section.hosts : name => merge(host, {
    vlan_id = local.deployment.isolated_networks[var.network_key].vlan
  }) }
  ingress          = local.section.ingress
  private_egress   = local.section.private_egress
  public_egress    = local.section.public_egress
  nodes            = local.deployment.nodes
  domain           = local.deployment.domain
  inventory_bucket = var.inventory_bucket
  inventory_key    = var.inventory_key
}

output "ansible_inventory" {
  description = "Private Ansible inventory for the assigned virtual machine."
  value       = module.llm_edge.ansible_inventory
  sensitive   = true
}
