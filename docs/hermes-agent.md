# Hermes Agent On A VPS

This guide adds Hermes Agent to a VPS prepared by this playbook. It uses Docker, keeps Hermes state in one persistent directory, and avoids exposing the dashboard or API server to the public internet by default.

Hermes stores its configuration, sessions, skills, memory, and secrets under `~/.hermes` on the server. The setup wizard may create `~/.hermes/.env`; do not commit, sync, or paste that file anywhere public.

## Before You Start

Finish the base VPS setup first:

1. Run `playbooks/bootstrap.yml`.
2. Confirm `ssh deploy@YOUR_SERVER_IP` works.
3. Run `playbooks/harden.yml`.
4. Confirm `sudo /usr/local/sbin/vps-health-check` passes.

Hermes needs Docker if you follow this guide. This repo prepares Docker's apt repository by default, but does not install Docker Engine unless you opt in.

If Coolify Cloud is managing Docker on this server, let Coolify finish its Docker installation and skip the next subsection. If this VPS is not using Coolify to install Docker, add this override to your inventory or group vars:

```yaml
docker_install_engine: true
```

Then run:

```bash
ansible-playbook -i inventory/hosts.yml playbooks/bootstrap.yml --become
```

Log out and back in so the `deploy` user's Docker group membership is active, then verify:

```bash
ssh deploy@YOUR_SERVER_IP
docker version
docker compose version
```

## Install And Configure Hermes

SSH into the VPS as the non-root admin user:

```bash
ssh deploy@YOUR_SERVER_IP
```

Create the persistent data directory:

```bash
mkdir -p ~/.hermes
chmod 700 ~/.hermes
```

Pull the image and run the one-time setup wizard:

```bash
docker pull nousresearch/hermes-agent:latest

docker run -it --rm \
  --shm-size=1g \
  -v "$HOME/.hermes:/opt/data" \
  nousresearch/hermes-agent:latest setup
```

During setup:

- Choose your model provider, for example Nous Portal, OpenRouter, OpenAI, Anthropic, Ollama, or a custom OpenAI-compatible endpoint.
- Paste only the API keys you intend Hermes to use.
- Configure a messaging platform only if you already know which one you want. Otherwise skip it and test the CLI first.
- Keep command approval enabled. Avoid `--yolo` on a VPS unless Hermes is inside a disposable sandbox.

Run a quick interactive smoke test:

```bash
docker run -it --rm \
  --shm-size=1g \
  -v "$HOME/.hermes:/opt/data" \
  nousresearch/hermes-agent:latest
```

Ask a simple question, then exit with:

```text
/exit
```

## Run Hermes In The Background

For a messaging gateway that does not expose any public ports:

```bash
docker run -d \
  --name hermes \
  --restart unless-stopped \
  --shm-size=1g \
  -v "$HOME/.hermes:/opt/data" \
  nousresearch/hermes-agent:latest gateway run
```

Check it:

```bash
docker ps --filter name=hermes
docker logs --tail 100 hermes
```

Follow logs while testing a Telegram, Discord, Slack, or other gateway integration:

```bash
docker logs -f hermes
```

If you need to restart:

```bash
docker restart hermes
```

## Optional Dashboard Over SSH Tunnel

Do not publish the dashboard directly to the internet. Keep ports bound to localhost on the VPS and reach them from your Mac through SSH.

Replace the background container with dashboard support:

```bash
docker rm -f hermes

docker run -d \
  --name hermes \
  --restart unless-stopped \
  --shm-size=1g \
  -v "$HOME/.hermes:/opt/data" \
  -p 127.0.0.1:8642:8642 \
  -p 127.0.0.1:9119:9119 \
  -e HERMES_DASHBOARD=1 \
  nousresearch/hermes-agent:latest gateway run
```

From your Mac, open the tunnel:

```bash
ssh -L 9119:127.0.0.1:9119 -L 8642:127.0.0.1:8642 deploy@YOUR_SERVER_IP
```

Then open:

```bash
http://127.0.0.1:9119
```

The playbook defaults to opening only SSH, HTTP, and HTTPS. Keep ports `8642` and `9119` out of `firewall_extra_tcp_ports` unless you are deliberately putting Hermes behind HTTPS, authentication, and a tight allowlist.

## Optional Docker Compose Service

If you prefer `docker compose`, create a project directory on the VPS:

```bash
mkdir -p ~/apps/hermes
cd ~/apps/hermes
```

Create `compose.yml`:

```yaml
services:
  hermes:
    image: nousresearch/hermes-agent:latest
    container_name: hermes
    restart: unless-stopped
    command: gateway run
    shm_size: "1gb"
    volumes:
      - ${HOME}/.hermes:/opt/data
```

For dashboard access through an SSH tunnel, add:

```yaml
    ports:
      - "127.0.0.1:8642:8642"
      - "127.0.0.1:9119:9119"
    environment:
      - HERMES_DASHBOARD=1
```

Start it:

```bash
docker compose up -d
docker compose logs -f
```

## Gateway Security Checklist

Before leaving Hermes running unattended:

- Configure per-platform allowed users for any messaging gateway.
- Keep `GATEWAY_ALLOW_ALL_USERS` disabled unless this is intentionally public.
- Keep command approvals on `manual` or `smart`.
- Do not mount `/var/run/docker.sock` into the Hermes container unless you intentionally want Hermes to control host Docker.
- Do not mount broad host paths like `/`, `/etc`, or your whole home directory into the container.
- Use separate bot tokens/API keys for Hermes, with the smallest permissions that still work.

## Update Hermes

The state directory is mounted from the host, so updating the image should not erase config or memory.

With `docker run`:

```bash
docker pull nousresearch/hermes-agent:latest
docker rm -f hermes

docker run -d \
  --name hermes \
  --restart unless-stopped \
  --shm-size=1g \
  -v "$HOME/.hermes:/opt/data" \
  nousresearch/hermes-agent:latest gateway run
```

With Compose:

```bash
cd ~/apps/hermes
docker compose pull
docker compose up -d
```

## Back Up Hermes State

Back up `~/.hermes` because it contains the useful parts of the agent: config, memory, sessions, skills, cron jobs, and secrets.

```bash
mkdir -p ~/backups
tar -czf ~/backups/hermes-$(date +%F).tgz -C "$HOME" .hermes
chmod 600 ~/backups/hermes-$(date +%F).tgz
```

Treat these archives like secrets because they include `~/.hermes/.env`.

## Troubleshooting

`docker: permission denied`

Log out and back in after Docker group changes, or run `newgrp docker` for the current shell.

`docker logs hermes` says setup or API keys are missing

Run the setup wizard again:

```bash
docker run -it --rm \
  --shm-size=1g \
  -v "$HOME/.hermes:/opt/data" \
  nousresearch/hermes-agent:latest setup
```

Browser tools fail or Chromium crashes

Keep `--shm-size=1g` on the container. If the VPS has only 1 GB RAM, upgrade or disable browser-heavy workflows.

Dashboard does not load through the tunnel

Confirm the container publishes localhost ports:

```bash
docker port hermes
docker logs --tail 100 hermes
```

## Sources

- Official Hermes installation docs: <https://hermes-agent.nousresearch.com/docs/getting-started/installation>
- Official Hermes Docker docs: <https://hermes-agent.nousresearch.com/docs/user-guide/docker>
- Official Hermes security docs: <https://hermes-agent.nousresearch.com/docs/user-guide/security>
