# Mac SSH Key And Keychain Setup

The private key lives on disk in `~/.ssh`. macOS Keychain stores the key's passphrase so you do not type it every time.

## 1. Create A Dedicated Key

```bash
mkdir -p ~/.ssh
chmod 700 ~/.ssh

ssh-keygen -t ed25519 -a 100 -C "hostinger-vps" -f ~/.ssh/id_ed25519_hostinger
chmod 600 ~/.ssh/id_ed25519_hostinger
chmod 644 ~/.ssh/id_ed25519_hostinger.pub
```

Use a strong passphrase for your personal key.

## 2. Store The Passphrase In Keychain

```bash
ssh-add --apple-use-keychain ~/.ssh/id_ed25519_hostinger
```

If your macOS is older and does not support `--apple-use-keychain`, try:

```bash
ssh-add -K ~/.ssh/id_ed25519_hostinger
```

## 3. Add An SSH Config Entry

Edit `~/.ssh/config`:

```sshconfig
Host hostinger-vps
  HostName YOUR_SERVER_IP
  User deploy
  IdentityFile ~/.ssh/id_ed25519_hostinger
  AddKeysToAgent yes
  UseKeychain yes
  IdentitiesOnly yes
```

Secure the config file:

```bash
chmod 600 ~/.ssh/config
```

## 4. Copy Your Public Key

```bash
pbcopy < ~/.ssh/id_ed25519_hostinger.pub
```

The playbook reads this same public key by default through `group_vars/all.yml`.

## 5. Test Access

First trust the server host key. Compare the fingerprint with your provider console if available:

```bash
ssh root@YOUR_SERVER_IP exit
```

Before hardening:

```bash
ssh root@YOUR_SERVER_IP
```

After bootstrap:

```bash
ssh hostinger-vps
```

Keep your original root SSH session open until the `deploy` login works.

## Coolify Key Reminder

Your personal Mac key can have a passphrase and live in Keychain. Coolify's server automation key should be separate, and its public key should also be added to `admin_authorized_keys` for the `deploy` user.
