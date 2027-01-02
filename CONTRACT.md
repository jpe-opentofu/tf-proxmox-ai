# Edge VM inputs

Set `TF_CLOUD_HOSTNAME`, `TF_CLOUD_ORGANIZATION`, and `TF_WORKSPACE` privately.

- `proxmox_kv_mount` and `proxmox_secret_path` select the KV v2 record with
  `PROXMOX_VE_ENDPOINT`, `PROXMOX_VE_API_TOKEN`, and optional `PROXMOX_VE_INSECURE`.
- `object_storage_kv_mount` and `object_storage_secret_path` select the KV v2
  record with `S3_ENDPOINT`, `S3_REGION`, `S3_ACCESS_KEY_ID`, and `S3_SECRET_ACCESS_KEY`.
- `deployment_kv_mount` and `deployment_kv_path` select the KV v2 record whose `json` field is the private
  desired-state document; the defaults match the other roots.
- `inventory_bucket` is the bucket of the published base inventory, and `inventory_key` has the form
  `ansible_inventory/<path>.json`: the shared Ansible loader merges `docker_vms` from there. Ansible logs in
  to the guest as `debian`, so `ssh_user` is `debian`.

The document requires `domain`, `nodes.<node_name>.role`, and
`isolated_networks.<network_key>.vlan`. Set `network_key` and `deployment_section`
as workspace variables. The selected section requires these fields.

- `hosts`: exactly one role key with `vm_id`, `node_name`, `datastore_id`,
  `bridge`, `mac_address`, `ssh_user`, `ssh_public_key`, and:
  - `ipv4_address`: one IPv4 address with a prefix length.
  - `ipv4_gateway`: an address inside that subnet.
  - `dns_server`: one IPv4 address.
  - `model_api_base`: address of the model server ending in `/v1`; Ansible reads it from the inventory.
- `ingress`: list of `protocol`, `port`, and IPv4 `source_cidr` (/32). Include the
  configuration runner explicitly.
- `private_egress`: list of `protocol`, `port`, and RFC 1918 `dest_cidr` (/32).
- `public_egress`: list of `protocol` and `port`.

The VM has a system disk and a separate data disk, both on `datastore_id`. The guest finds the
data disk by its serial number `edge-data`.

Use `tcp` or `udp` and one integer port per rule. Use `[]` for an empty list.
