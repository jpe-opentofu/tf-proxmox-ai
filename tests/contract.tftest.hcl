mock_provider "proxmox" {}
mock_provider "aws" {}

variables {
  hosts = {
    a = {
      vm_id          = 101
      node_name      = "n"
      datastore_id   = "test"
      bridge         = "test"
      vlan_id        = 123
      mac_address    = "02:00:00:00:00:01"
      ipv4_address   = "192.0.2.10/24"
      ipv4_gateway   = "192.0.2.1"
      dns_server     = "192.0.2.53"
      ssh_user       = "fixture"
      ssh_public_key = "ssh-ed25519 Zml4dHVyZQ=="
      model_api_base = "http://192.0.2.30:8443/v1"
    }
  }
  ingress          = [{ protocol = "tcp", port = 49152, source_cidr = cidrsubnet("192.0.2.0/24", 8, 1) }]
  private_egress   = [{ protocol = "udp", port = 49153, dest_cidr = cidrsubnet("10.0.0.0/8", 24, 1) }]
  public_egress    = [{ protocol = "tcp", port = 49154 }]
  nodes            = { n = { role = "test" }, other = { role = "other" } }
  domain           = "invalid"
  inventory_bucket = "example-inventory"
  inventory_key    = "test.json"
}

run "default_deny_and_ordered_exceptions" {
  command = plan
  module { source = "./modules/llm-edge" }

  assert {
    condition = (
      length(proxmox_virtual_environment_vm.edge["a"].network_device) == 1 &&
      proxmox_virtual_environment_vm.edge["a"].network_device[0].firewall &&
      proxmox_virtual_environment_firewall_options.edge["a"].enabled &&
      proxmox_virtual_environment_firewall_options.edge["a"].input_policy == "DROP" &&
      proxmox_virtual_environment_firewall_options.edge["a"].output_policy == "DROP"
    )
    error_message = "The only interface and the VM must enforce a default-deny firewall."
  }

  assert {
    condition = (
      proxmox_virtual_environment_vm.edge["a"].initialization[0].ip_config[0].ipv4[0].address == var.hosts.a.ipv4_address &&
      proxmox_virtual_environment_vm.edge["a"].initialization[0].ip_config[0].ipv4[0].gateway == var.hosts.a.ipv4_gateway &&
      proxmox_virtual_environment_vm.edge["a"].initialization[0].dns[0].servers == tolist([var.hosts.a.dns_server]) &&
      !proxmox_virtual_environment_firewall_options.edge["a"].dhcp &&
      output.ansible_inventory.docker_vms["a-101"].ip == split("/", var.hosts.a.ipv4_address)[0]
    )
    error_message = "The VM and inventory must use the assigned static IPv4 address and DNS server without DHCP."
  }

  assert {
    condition = (
      alltrue([for cidr in ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"] : contains(local.nonpublic, cidr)]) &&
      [for rule in proxmox_virtual_environment_firewall_rules.edge["a"].rule : [
        rule.type, rule.action, rule.enabled, coalesce(rule.source, "-"), coalesce(rule.dest, "-"),
        coalesce(rule.proto, "-"), coalesce(rule.dport, "-")
        ]] == [
        ["in", "ACCEPT", true, var.ingress[0].source_cidr, "-", "tcp", "49152"],
        ["out", "ACCEPT", true, "-", var.private_egress[0].dest_cidr, "udp", "49153"],
        ["out", "DROP", true, "-", join(",", local.nonpublic), "-", "-"],
        ["out", "ACCEPT", true, "-", "0.0.0.0/0", "tcp", "49154"],
      ]
    )
    error_message = "Only declared inbound rules, private exceptions, the unrestricted private drop, and public exceptions may appear, in that order."
  }

  assert {
    condition = (
      proxmox_virtual_environment_vm.edge["a"].cpu[0].cores == 2 &&
      proxmox_virtual_environment_vm.edge["a"].memory[0].dedicated == 4096 &&
      proxmox_virtual_environment_vm.edge["a"].disk[0].size == 20 &&
      proxmox_virtual_environment_vm.edge["a"].disk[1].size == 20 &&
      proxmox_virtual_environment_vm.edge["a"].disk[1].serial == "edge-data" &&
      !proxmox_virtual_environment_vm.edge["a"].disk[1].backup &&
      proxmox_virtual_environment_vm.edge["a"].stop_on_destroy &&
      proxmox_virtual_environment_vm.edge["a"].disk[0].import_from == "local:import/debian-13-genericcloud-amd64-20261217-2695.qcow2" &&
      proxmox_download_file.debian["a"].node_name == var.hosts.a.node_name &&
      proxmox_virtual_environment_vm.edge["a"].initialization[0].user_account[0].keys[0] == var.hosts.a.ssh_public_key &&
      output.ansible_inventory.docker_vms["a-101"].ansible_user == var.hosts.a.ssh_user &&
      output.ansible_inventory.docker_vms["a-101"].model_api_base == var.hosts.a.model_api_base &&
      keys(output.ansible_inventory.nodes) == [var.hosts.a.node_name]
    )
    error_message = "The guest must use the assigned image and key, fixed capacity, and scoped SSH inventory."
  }

  assert {
    condition     = aws_s3_object.inventory.bucket == var.inventory_bucket && aws_s3_object.inventory.key == var.inventory_key
    error_message = "The inventory must be stored under the assigned bucket and key."
  }
}

run "reject_private_subnet" {
  command = plan
  module { source = "./modules/llm-edge" }
  variables {
    private_egress = [{ protocol = "udp", port = 49153, dest_cidr = "10.0.0.0/31" }]
  }
  expect_failures = [var.private_egress]
}

run "reject_inbound_subnet" {
  command = plan
  module { source = "./modules/llm-edge" }
  variables {
    ingress = [{ protocol = "tcp", port = 49152, source_cidr = "192.0.2.0/31" }]
  }
  expect_failures = [var.ingress]
}

run "reject_second_guest" {
  command = plan
  module { source = "./modules/llm-edge" }
  variables {
    hosts = { for name, id in { a = 101, b = 102 } : name => {
      vm_id          = id
      node_name      = "n"
      datastore_id   = "test"
      bridge         = "test"
      vlan_id        = 123
      mac_address    = "02:00:00:00:00:01"
      ipv4_address   = name == "a" ? "192.0.2.10/24" : "192.0.2.11/24"
      ipv4_gateway   = "192.0.2.1"
      dns_server     = "192.0.2.53"
      ssh_user       = "fixture"
      ssh_public_key = "ssh-ed25519 Zml4dHVyZQ=="
      model_api_base = "http://192.0.2.30:8443/v1"
    } }
  }
  expect_failures = [var.hosts]
}
