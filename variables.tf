variable "proxmox_kv_mount" {
  description = "OpenBao KV v2 mount holding the Proxmox API credentials."
  type        = string
  validation {
    condition     = trimspace(var.proxmox_kv_mount) != ""
    error_message = "proxmox_kv_mount is required."
  }
}

variable "proxmox_secret_path" {
  description = "OpenBao path of the Proxmox API record."
  type        = string
  validation {
    condition     = trimspace(var.proxmox_secret_path) != ""
    error_message = "proxmox_secret_path is required."
  }
}

variable "object_storage_kv_mount" {
  description = "OpenBao KV v2 mount holding the S3-compatible object-storage credentials."
  type        = string
  validation {
    condition     = trimspace(var.object_storage_kv_mount) != ""
    error_message = "object_storage_kv_mount is required."
  }
}

variable "object_storage_secret_path" {
  description = "OpenBao path of the S3-compatible object-storage record."
  type        = string
  validation {
    condition     = trimspace(var.object_storage_secret_path) != ""
    error_message = "object_storage_secret_path is required."
  }
}

variable "inventory_bucket" {
  description = "Existing private inventory bucket."
  type        = string
  validation {
    condition     = trimspace(var.inventory_bucket) != ""
    error_message = "An existing inventory bucket is required."
  }
}

variable "inventory_key" {
  description = "Dedicated private inventory object key for this guest."
  type        = string
  validation {
    condition     = can(regex("^ansible_inventory/[a-zA-Z0-9_/-]+\\.json$", var.inventory_key))
    error_message = "Inventory must use a dedicated JSON object key under ansible_inventory/."
  }
}

variable "deployment_kv_mount" {
  description = "OpenBao KV v2 mount holding the desired-state document."
  type        = string
  default     = "config"
}

variable "deployment_kv_path" {
  description = "Path of the desired-state document within the KV mount; the document is the json field."
  type        = string
  default     = "iac/deployment"
}

variable "deployment_section" {
  description = "Top-level desired-state object key holding hosts for this deployment."
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9_]*$", var.deployment_section))
    error_message = "The deployment section must be a lowercase identifier."
  }
}

variable "network_key" {
  description = "Key in the desired-state isolated_networks map naming the network for this guest."
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9_]*$", var.network_key))
    error_message = "The network key must be a lowercase identifier."
  }
}
