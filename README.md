# Proxmox AI tier

This OpenTofu root owns the guest resources assigned to the `ai` tier and
their per-guest firewall settings. Shared infrastructure is managed by its
own state unit.

## Installation

Set `TF_CLOUD_ORGANIZATION`, `TF_CLOUD_HOSTNAME`, and `TF_WORKSPACE=tf-proxmox-ai` in the
execution environment; credentials do not belong in repository files.
[CONTRACT.md](CONTRACT.md) lists the records and values that the root reads.

```sh
tofu init
```

## Usage

Review a speculative plan:

```sh
tofu plan
```

The tests need no login:

```sh
tofu init -backend=false
tofu test
```
