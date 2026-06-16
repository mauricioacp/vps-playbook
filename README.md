# VPS Playbook

Idempotent Ansible setup for a Hostinger Ubuntu/Debian VPS that will be managed by Coolify Cloud, while still allowing direct terminal access from your Mac and optional Tailscale access.

This playbook intentionally does **not** connect to databases and does **not** read or write `.env` files.

## What This Does

- Creates a non-root admin user, default `deploy`.
- Adds your SSH public key to that user.
- Grants passwordless sudo, which Coolify Cloud expects for non-root server management.
- Installs baseline packages, `ufw`, `fail2ban`, and `unattended-upgrades`.
- Keeps SSH on port `22` for Coolify Cloud compatibility.
- Disables root SSH login and password SSH login in a separate hardening phase.
- Prepares the official Docker apt repository without installing Docker by default.
- Optionally installs and joins Tailscale.
- Installs `/usr/local/sbin/vps-health-check` on the server.

## Why This Is Split Into Two Phases

Do not disable root/password SSH until you have proven the new key-based user works.

1. `bootstrap.yml` creates `deploy`, installs your key, configures packages/firewall/security basics, and leaves the original emergency login path alone.
2. You test `ssh deploy@SERVER_IP`.
3. `harden.yml` disables root login and password login.

## First-Time Setup

Install Ansible collections:

```bash
ansible-galaxy collection install -r requirements.yml
```

Create your Mac SSH key and Keychain setup:

```bash
open docs/mac-ssh-keychain.md
```

Create a real inventory:

```bash
cp inventory/hosts.example.yml inventory/hosts.yml
```

Edit `inventory/hosts.yml`:

```yaml
all:
  children:
    vps:
      hosts:
        hostinger-vps:
          ansible_host: YOUR_SERVER_IP
          ansible_user: root
          ansible_python_interpreter: /usr/bin/python3
```

Trust the server host key before Ansible connects. Ideally compare the fingerprint with Hostinger's console before accepting it:

```bash
ssh root@YOUR_SERVER_IP exit
```

Run bootstrap with Hostinger's initial root password:

```bash
ansible-playbook -i inventory/hosts.yml playbooks/bootstrap.yml -u root --ask-pass
```

Test the new user before hardening:

```bash
ssh deploy@YOUR_SERVER_IP
```

Then update `inventory/hosts.yml` to use the new user:

```yaml
ansible_user: deploy
ansible_ssh_private_key_file: ~/.ssh/id_ed25519_hostinger
```

Apply hardening:

```bash
ansible-playbook -i inventory/hosts.yml playbooks/harden.yml --become
```

Run the health check:

```bash
ssh deploy@YOUR_SERVER_IP sudo /usr/local/sbin/vps-health-check
```

## Coolify Cloud Notes

Coolify Cloud connects to your server over SSH and then validates/installs Docker Engine. This repo prepares the server for that, but `docker_install_engine` defaults to `false` so Coolify can do its own install.

Use `deploy` as the Coolify server user, port `22`, and add Coolify's public key to `admin_authorized_keys`. Your personal Mac key can and should have a passphrase. Coolify's automation key generally should not have a passphrase because Coolify needs unattended SSH access.

Example with both your Mac key and a Coolify public key:

```yaml
admin_authorized_keys:
  - "{{ lookup('file', lookup('env', 'HOME') + '/.ssh/id_ed25519_hostinger.pub', errors='ignore') | trim }}"
  - "ssh-ed25519 AAAA... coolify-cloud"
```

By default this playbook opens only SSH, HTTP, and HTTPS. Port `8000` is not opened because that is only needed for self-hosted Coolify UI, not for a Coolify Cloud remote server.

## Hermes Agent Notes

After the VPS is bootstrapped, hardened, and Docker is available, follow the Hermes Agent guide:

```bash
open docs/hermes-agent.md
```

The guide uses Docker with a persistent `~/.hermes` data directory and keeps Hermes dashboard/API ports private unless you deliberately expose them behind HTTPS and authentication.

## Tailscale Notes

To install Tailscale and join the server to your tailnet:

```yaml
tailscale_enabled: true
```

Then run with an auth key from your shell environment:

```bash
TAILSCALE_AUTHKEY=tskey-auth-... ansible-playbook -i inventory/hosts.yml playbooks/bootstrap.yml
```

Keep `firewall_ssh_sources: []` if Coolify Cloud needs to reach SSH over the public internet. If you later route Coolify through a supported tunnel, you can restrict SSH to Tailscale:

```yaml
firewall_ssh_sources:
  - "100.64.0.0/10"
firewall_reset: true
```

Be careful with `firewall_reset: true` after Coolify is managing apps, because Docker and Coolify may have added runtime networking rules.

## Useful Overrides

```yaml
timezone: Europe/Madrid
apt_upgrade: true
firewall_extra_tcp_ports:
  - { port: "3000", comment: "temporary dev app" }
docker_install_engine: false
auditd_enabled: true
```

## Reusing For Another VPS

For a new server, copy `inventory/hosts.yml`, change `ansible_host`, then repeat:

```bash
ansible-playbook -i inventory/hosts.yml playbooks/bootstrap.yml -u root --ask-pass
ssh deploy@YOUR_NEW_SERVER_IP
ansible-playbook -i inventory/hosts.yml playbooks/harden.yml --become
```
