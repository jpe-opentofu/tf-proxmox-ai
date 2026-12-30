locals {
  guest_names = { for name, host in var.hosts : name => "${name}-${host.vm_id}" }
  rfc1918     = ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]
  nonpublic = concat(local.rfc1918, [
    "0.0.0.0/8", "100.64.0.0/10", "127.0.0.0/8", "169.254.0.0/16",
    "192.0.0.0/24", "192.0.2.0/24", "198.18.0.0/15", "198.51.100.0/24",
    "203.0.113.0/24", "224.0.0.0/4", "240.0.0.0/4",
  ])
}

resource "proxmox_download_file" "debian" {
  for_each = var.hosts

  content_type       = "import"
  datastore_id       = "local"
  node_name          = each.value.node_name
  file_name          = "debian-13-genericcloud-amd64-20261217-2695.qcow2"
  url                = "https://cloud.debian.org/images/cloud/trixie/20261217-2695/debian-13-genericcloud-amd64-20261217-2695.qcow2"
  checksum           = "95353a3ba8480eb3560ccbb6cff82738d9d0fb066cc30fff9ce8d6978468f8cb82d5b935b8f150d3f481f33dba62be6b2236e7a79111e33569762269867a2e42"
  checksum_algorithm = "sha512"
  # Debian removes old builds from its server; an existing file needs no second look there.
  overwrite = false
}

resource "proxmox_virtual_environment_vm" "edge" {
  for_each = var.hosts

  name            = local.guest_names[each.key]
  node_name       = each.value.node_name
  vm_id           = each.value.vm_id
  tags            = [each.key]
  started         = true
  stop_on_destroy = true
  on_boot         = true

  cpu {
    cores = 2
  }
  memory {
    dedicated = 4096
  }
  operating_system {
    type = "l26"
  }
  disk {
    datastore_id = each.value.datastore_id
    import_from  = "local:import/${proxmox_download_file.debian[each.key].file_name}"
    interface    = "scsi0"
    size         = 20
  }
  # Holds only the database, which the configuration can build again, so it stays out of backups.
  disk {
    datastore_id = each.value.datastore_id
    interface    = "scsi1"
    size         = 20
    serial       = "edge-data"
    backup       = false
  }
  initialization {
    datastore_id = each.value.datastore_id
    dns {
      domain  = var.domain
      servers = [each.value.dns_server]
    }
    ip_config {
      ipv4 {
        address = each.value.ipv4_address
        gateway = each.value.ipv4_gateway
      }
    }
    user_account {
      username = each.value.ssh_user
      keys     = [trimspace(each.value.ssh_public_key)]
    }
  }
  network_device {
    bridge      = each.value.bridge
    vlan_id     = each.value.vlan_id
    mac_address = each.value.mac_address
    firewall    = true
  }

  lifecycle {
    precondition {
      condition     = contains(keys(var.nodes), each.value.node_name)
      error_message = "The guest must reference a supplied parent node."
    }
  }
}

resource "proxmox_virtual_environment_firewall_options" "edge" {
  for_each = var.hosts

  node_name     = proxmox_virtual_environment_vm.edge[each.key].node_name
  vm_id         = proxmox_virtual_environment_vm.edge[each.key].vm_id
  enabled       = true
  dhcp          = false
  radv          = false
  input_policy  = "DROP"
  output_policy = "DROP"
}

resource "proxmox_virtual_environment_firewall_rules" "edge" {
  for_each = proxmox_virtual_environment_firewall_options.edge

  node_name = each.value.node_name
  vm_id     = each.value.vm_id

  dynamic "rule" {
    for_each = var.ingress
    content {
      type    = "in"
      action  = "ACCEPT"
      enabled = true
      source  = rule.value.source_cidr
      proto   = rule.value.protocol
      dport   = tostring(rule.value.port)
    }
  }

  dynamic "rule" {
    for_each = var.private_egress
    content {
      type    = "out"
      action  = "ACCEPT"
      enabled = true
      dest    = rule.value.dest_cidr
      proto   = rule.value.protocol
      dport   = tostring(rule.value.port)
    }
  }

  rule {
    type    = "out"
    action  = "DROP"
    enabled = true
    dest    = join(",", local.nonpublic)
  }

  dynamic "rule" {
    for_each = var.public_egress
    content {
      type    = "out"
      action  = "ACCEPT"
      enabled = true
      dest    = "0.0.0.0/0"
      proto   = rule.value.protocol
      dport   = tostring(rule.value.port)
    }
  }
}
