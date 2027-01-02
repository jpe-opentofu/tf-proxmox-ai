output "ansible_inventory" {
  description = "Private Ansible inventory for the assigned virtual machine."
  value       = local.inventory
  sensitive   = true
}
