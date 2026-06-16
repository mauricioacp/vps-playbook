# VPS Runbook

## Safe Order

1. Generate your Mac key.
2. Copy `inventory/hosts.example.yml` to `inventory/hosts.yml`.
3. Run `bootstrap.yml` as root.
4. Test `ssh deploy@SERVER_IP`.
5. Add the server in Coolify Cloud using the `deploy` user and Coolify's key.
6. Run `harden.yml` as `deploy`.
7. Run `/usr/local/sbin/vps-health-check`.
8. Optional: install Hermes Agent with `docs/hermes-agent.md` after Docker is available.

## Emergency Access

If hardening fails before SSH reload, the current SSH session should stay alive. Fix `/etc/ssh/sshd_config`, then run:

```bash
sudo /usr/sbin/sshd -t
sudo systemctl reload ssh
```

The original config backup is:

```bash
/etc/ssh/sshd_config.original
```

## Adding Another SSH Key Later

Add the public key to `admin_authorized_keys`, then run:

```bash
ansible-playbook -i inventory/hosts.yml playbooks/harden.yml --become
```

The role uses `exclusive: false`, so it adds keys without deleting existing ones.

## Temporary Development Ports

Prefer Coolify-managed domains over random public ports. For a short-lived dev port:

```yaml
firewall_extra_tcp_ports:
  - { port: "3000", comment: "temporary dev app" }
```

Then re-run:

```bash
ansible-playbook -i inventory/hosts.yml playbooks/bootstrap.yml --become
```

Remove the port when you are done.
