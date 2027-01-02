output "ansible_inventory" {
  description = "Private Ansible inventory for the assigned virtual machine."
  value       = module.llm_edge.ansible_inventory
  sensitive   = true
}
