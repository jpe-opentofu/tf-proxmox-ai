variable "hosts" {
  description = "Single private VM assignment keyed by its role."
  type = map(object({
    vm_id          = number
    node_name      = string
    image_id       = string
    datastore_id   = string
    bridge         = string
    vlan_id        = number
    mac_address    = string
    ipv4_address   = string
    ipv4_gateway   = string
    dns_server     = string
    ssh_user       = string
    ssh_public_key = string
    model_api_base = string
  }))

  validation {
    condition = length(var.hosts) == 1 && alltrue([for name, host in var.hosts :
      host.vm_id >= 100 && floor(host.vm_id) == host.vm_id &&
      can(regex("^[a-z]([a-z0-9-]*[a-z0-9])?$", name)) && length("${name}-${host.vm_id}") <= 63 &&
      trimspace(host.node_name) != "" && trimspace(host.image_id) != "" &&
      trimspace(host.datastore_id) != "" && trimspace(host.bridge) != "" &&
      host.vlan_id >= 1 && host.vlan_id <= 4094 && floor(host.vlan_id) == host.vlan_id &&
      can(regex("^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$", host.mac_address)) &&
      can(cidrnetmask(host.ipv4_address)) &&
      can(cidrnetmask("${host.ipv4_gateway}/32")) &&
      try(cidrcontains(host.ipv4_address, host.ipv4_gateway), false) &&
      can(cidrnetmask("${host.dns_server}/32")) &&
      can(regex("^https?://[^/[:space:]]+/v1$", host.model_api_base)) &&
      trimspace(host.ssh_user) != "" && can(regex("^(ssh-|ecdsa-|sk-)[^[:space:]]+ [A-Za-z0-9+/]+=*( [^\r\n]*)?$", trimspace(host.ssh_public_key)))
    ])
    error_message = "Supply exactly one valid VM assignment with a tagged interface, static IPv4 address, in-subnet gateway, DNS server, model API address, and one SSH public key."
  }
}

variable "ingress" {
  description = "Declared inbound rules for individual IPv4 sources."
  type        = list(object({ protocol = string, port = number, source_cidr = string }))
  validation {
    condition = alltrue([for rule in var.ingress :
      can(cidrnetmask(rule.source_cidr)) && endswith(rule.source_cidr, "/32") &&
      contains(["tcp", "udp"], rule.protocol) && rule.port >= 1 && rule.port <= 65535 && floor(rule.port) == rule.port
    ])
    error_message = "Each inbound rule requires an IPv4 /32 source, TCP or UDP, and one valid port."
  }
}

variable "private_egress" {
  description = "Declared outbound exceptions for individual private IPv4 destinations."
  type        = list(object({ protocol = string, port = number, dest_cidr = string }))
  validation {
    condition = alltrue([for rule in var.private_egress :
      can(cidrnetmask(rule.dest_cidr)) && endswith(rule.dest_cidr, "/32") &&
      try(anytrue([for subnet in local.rfc1918 : cidrcontains(subnet, cidrhost(rule.dest_cidr, 0))]), false) &&
      contains(["tcp", "udp"], rule.protocol) && rule.port >= 1 && rule.port <= 65535 && floor(rule.port) == rule.port
    ])
    error_message = "Each private rule requires an RFC 1918 IPv4 /32 destination, TCP or UDP, and one valid port."
  }
}

variable "public_egress" {
  description = "Declared public IPv4 protocol and port pairs."
  type        = list(object({ protocol = string, port = number }))
  validation {
    condition = alltrue([for rule in var.public_egress :
      contains(["tcp", "udp"], rule.protocol) && rule.port >= 1 && rule.port <= 65535 && floor(rule.port) == rule.port
    ])
    error_message = "Each public rule requires TCP or UDP and one valid port."
  }
}

variable "nodes" {
  description = "Existing parent-node metadata."
  type        = map(object({ role = string }))
}

variable "domain" {
  description = "Private DNS suffix for the guest."
  type        = string
}

variable "inventory_bucket" {
  description = "Existing private inventory bucket."
  type        = string
}

variable "inventory_key" {
  description = "Dedicated inventory object key."
  type        = string
}
