locals {
  inventory = {
    docker_vms = {
      for name, host in var.hosts : local.guest_names[name] => {
        hostname           = local.guest_names[name]
        fqdn               = "${local.guest_names[name]}.${var.domain}"
        ip                 = split("/", host.ipv4_address)[0]
        mac                = host.mac_address
        vmid               = proxmox_virtual_environment_vm.edge[name].vm_id
        node               = host.node_name
        tags               = [name]
        ansible_connection = "ssh"
        ansible_user       = host.ssh_user
        model_api_base     = host.model_api_base
      }
    }
    nodes = {
      for name, node in var.nodes : name => node
      if contains([for host in values(var.hosts) : host.node_name], name)
    }
    domain     = var.domain
    containers = {}
    constants  = {}
    vms        = {}
    ingress    = []
  }
}

resource "aws_s3_object" "inventory" {
  bucket       = var.inventory_bucket
  key          = var.inventory_key
  content      = jsonencode(local.inventory)
  content_type = "application/json"

  depends_on = [proxmox_virtual_environment_firewall_rules.edge]
}

output "ansible_inventory" {
  description = "Private Ansible inventory for the assigned virtual machine."
  value       = local.inventory
  sensitive   = true
}
