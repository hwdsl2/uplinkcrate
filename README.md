[English](README.md) | [简体中文](docs/README-zh.md) | [繁體中文](docs/README-zh-Hant.md) | [Русский](docs/README-ru.md)

# UplinkCrate

**Open-source, self-hosted MCP gateway.**

[![Build Status](https://github.com/hwdsl2/uplinkcrate/actions/workflows/main.yml/badge.svg)](https://github.com/hwdsl2/uplinkcrate/actions/workflows/main.yml) &nbsp;[![Docker Pulls](https://raw.githubusercontent.com/hwdsl2/badges/main/img/docker-pulls-mcp-gateway.svg)](https://hub.docker.com/r/hwdsl2/mcp-gateway) &nbsp;[![License: MIT](docs/images/license.svg)](https://opensource.org/licenses/MIT)

Give AI clients authenticated access to multiple [MCP](https://modelcontextprotocol.io/) tool servers through UplinkCrate. Powered by [MCPHub](https://github.com/samanhappy/mcphub) and a Caddy authentication proxy, it provides Streamable HTTP and SSE access, server routing, and a dashboard for your self-hosted tool gateway.

> Previously known as `docker-mcp-gateway`, maintained by [hwdsl2](https://github.com/hwdsl2). The Docker image name remains `hwdsl2/mcp-gateway`.

**Features:**

- **Secure by default:** mandatory MCP authentication supports the bootstrap key and scoped dashboard-created keys; Caddy keeps the dashboard and management routes behind the bootstrap key.
- **Multi-server gateway:** run multiple MCP tool servers behind a single HTTP endpoint.
- **Path-based routing:** access all servers at `/mcp` or individual servers at `/mcp/<name>`.
- **MCP transports:** supports Streamable HTTP and SSE.
- **Built-in MCP servers:** filesystem, fetch, GitHub, Brave Search, Git, PostgreSQL, memory, sequential-thinking.
- **Dashboard:** web UI at `/` for monitoring MCP server status.
- **Env-file configuration:** simple `mcp.env` file; no JSON editing.
- **LiteLLM integration:** connect LiteLLM, including [GatewayCrate](https://github.com/hwdsl2/gatewaycrate), to give compatible LLMs access to MCP tools.
- **Automated builds:** images are automatically built and published through [GitHub Actions](https://github.com/hwdsl2/uplinkcrate/actions).

**Also available:** [GatewayCrate](https://github.com/hwdsl2/gatewaycrate) for model routing, [InferCrate](https://github.com/hwdsl2/infercrate) for local language models, and [Self-Hosted AI Stack](https://github.com/hwdsl2/self-hosted-ai-stack) for AI assistants with tool access.

> 📘 **The Self-Hosted AI Builder’s Guide** shows how to configure this service and connect it to other self-hosted AI tools. **Ebook now $0.99** on [Kindle](https://books2read.com/aiguide?store=amazon) and [Google Play](https://books2read.com/aiguide?store=google) · [Paperback](https://books2read.com/aiguide?store=amazon-paperback&format=PAPERBACK)

## Quick start

**Step 1.** Start UplinkCrate:

```bash
docker run \
    --name mcp \
    --restart=always \
    -v mcp-data:/var/lib/mcp \
    -p 3000:3000/tcp \
    -d hwdsl2/mcp-gateway
```

By default, a bootstrap API key is auto-generated on first start and displayed in the container logs. It continues to work for MCP integrations and dashboard access; MCP clients can also use appropriately scoped dashboard-created keys in supported deployments.

> [!NOTE]
> For internet-facing deployments, use a [reverse proxy](#using-a-reverse-proxy) to add HTTPS. Also replace `-p 3000:3000/tcp` with `-p 127.0.0.1:3000:3000/tcp` in the `docker run` command above, to prevent direct access to the unencrypted port.

**Step 2.** Get the API key:

```bash
# View the key in the container logs
docker logs mcp

# Or retrieve it for use in scripts
uplink_api_key="$(docker exec mcp mcp_manage --getkey)"
```

The API key is displayed in a box labeled **UplinkCrate API key**. To display it again at any time:

```bash
docker exec mcp mcp_manage --showkey
```

**Step 3.** Test with the API:

```bash
uplink_api_key="$(docker exec mcp mcp_manage --getkey)"

# Test the MCP endpoint (fetch server is enabled by default)
curl http://localhost:3000/mcp \
  -H "Authorization: Bearer $uplink_api_key"

# Check gateway health (no auth required)
curl http://localhost:3000/health
```

**Note:** The `docker exec` management commands (`mcp_manage`) do not require the API key.

To learn more about how to use this image, read the sections below.

## Community

- 📬 [Get project updates and free deployment guides](https://selfhostedstack.beehiiv.com/subscribe?utm_campaign=ai) (1–2 emails/month)
- 💬 Join the [r/selfhostedstack](https://www.reddit.com/r/selfhostedstack/) community for discussions and showcases
- ⭐ Star the repository if you find it useful — it helps others discover it

<details>
<summary>Self-hosted VPN & networking projects</summary>

- [Setup IPsec VPN](https://github.com/hwdsl2/setup-ipsec-vpn)
- [IPsec VPN on Docker](https://github.com/hwdsl2/docker-ipsec-vpn-server)
- [WireGuard](https://github.com/hwdsl2/docker-wireguard)
- [OpenVPN](https://github.com/hwdsl2/docker-openvpn)
- [Headscale](https://github.com/hwdsl2/docker-headscale)

</details>

## Requirements

- A Linux server (local or cloud) with Docker installed
- At least 512 MB of available RAM
- TCP port 3000 (or your configured port) accessible

## Download

Get the trusted build from the [Docker Hub registry](https://hub.docker.com/r/hwdsl2/mcp-gateway/):

```bash
docker pull hwdsl2/mcp-gateway
```

Alternatively, you may download from [Quay.io](https://quay.io/repository/hwdsl2/mcp-gateway):

```bash
docker pull quay.io/hwdsl2/mcp-gateway
docker image tag quay.io/hwdsl2/mcp-gateway hwdsl2/mcp-gateway
```

Supported platforms: `linux/amd64` and `linux/arm64`.

## Environment variables

All variables are optional. If not set, secure defaults are used automatically.

This Docker image uses the following variables, that can be declared in an `env` file (see [example](mcp.env.example)):

| Variable | Description | Default |
|---|---|---|
| `MCP_API_KEY` | Bootstrap key for MCP integrations and the outer dashboard/management gate; empty/unset reuses the stored key, generating one only when absent | Persisted or auto-generated |
| `MCP_PORT` | TCP port for the gateway (1–65535) | `3000` |
| `MCP_HOST` | Hostname or IP shown in startup info and `--showkey` output | Auto-detected |
| `MCP_SERVERS` | Comma-separated list of MCP servers to enable | `fetch` |
| `MCP_ADMIN_PASSWORD` | Password for the MCPHub dashboard admin account (auto-generated on first start if not set) | Auto-generated |
| `MCP_DISABLE_USAGE_COUNTS` | Set to `1` to disable anonymous aggregate usage counts. | *(not set)* |

**Note:** In your `env` file, you may enclose values in single quotes, e.g. `VAR='value'`. Do not add spaces around `=`. If you change `MCP_PORT`, update the `-p` flag in the `docker run` command accordingly.

Example using an `env` file:

```bash
cp mcp.env.example mcp.env
# Edit mcp.env and set your values, then:
docker run \
    --name mcp \
    --restart=always \
    -v mcp-data:/var/lib/mcp \
    -v ./mcp.env:/mcp.env:ro \
    -p 3000:3000/tcp \
    -d hwdsl2/mcp-gateway
```

### Available MCP servers

Enable servers by listing them in `MCP_SERVERS` (comma-separated):

| Server | Required config | Description |
|---|---|---|
| `fetch` | — | Fetch URLs and extract content |
| `filesystem` | `MCP_FILESYSTEM_DIRS` | Read/write files in allowed directories |
| `github` | `MCP_GITHUB_TOKEN` | GitHub API access (repos, issues, PRs) |
| `brave-search` | `MCP_BRAVE_API_KEY` | Web search via Brave Search API |
| `git` | `MCP_GIT_REPO` | Git repository tools (status, diff, commit, log) |
| `postgres` | `MCP_POSTGRES_URL` | Query PostgreSQL databases |
| `memory` | — | Knowledge graph / persistent memory |
| `sequential-thinking` | — | Structured thinking and reasoning |

**Example:**

```bash
# Enable filesystem, fetch, and GitHub servers
MCP_SERVERS=filesystem,fetch,github
MCP_FILESYSTEM_DIRS=/data/docs,/data/projects
MCP_GITHUB_TOKEN=ghp_your_token_here
```

For the `filesystem` server, bind-mount host directories into the container:

```bash
docker run \
    --name mcp \
    --restart=always \
    -v mcp-data:/var/lib/mcp \
    -v ./mcp.env:/mcp.env:ro \
    -v /home/user/documents:/data/docs:ro \
    -v /home/user/projects:/data/projects \
    -p 3000:3000/tcp \
    -d hwdsl2/mcp-gateway
```

For the `git` server, bind-mount the repository into the container and set `MCP_GIT_REPO`:

```bash
MCP_SERVERS=git
MCP_GIT_REPO=/repo
```

```bash
docker run \
    --name mcp \
    --restart=always \
    -v mcp-data:/var/lib/mcp \
    -v ./mcp.env:/mcp.env:ro \
    -v /home/user/myrepo:/repo \
    -p 3000:3000/tcp \
    -d hwdsl2/mcp-gateway
```

## Secret files

`MCP_API_KEY_FILE`, `MCP_ADMIN_PASSWORD_FILE`, `MCP_GITHUB_TOKEN_FILE`, `MCP_BRAVE_API_KEY_FILE` and `MCP_POSTGRES_URL_FILE` optionally load the API key, initial admin password and MCP server credentials from mounted files. Existing configuration works as before when file inputs are unset.

Use a compatible image and a readable, nonempty file. Leave each matching direct variable unset, including empty assignments in container settings or the mounted env file. See the [Compose example](docs/examples/compose.secrets.yml) and expand the instructions below before changing credential sources.

Existing saved/shared credential copies remain in use; restrict access and include them in your backups. An admin-password file applies only during first-run setup.

<details>
<summary>Setup, rotation and rollback</summary>

**Setup**

The mounted env file keeps its existing precedence. Conflicting sources, an empty file path or an invalid file stop startup before credential/configuration writes.

**Note:** If the matching direct variable is inherited from `-e` or Compose `environment`, remove its assignment and recreate the container. Alternatively, remove any direct assignment from the bind-mounted `mcp.env`, add the matching `unset` command (for example, `unset MCP_API_KEY`) before the `_FILE` assignment, and restart once the updated file is visible. This command works in the shell-sourced bind-mounted file; Docker `--env-file` and Compose `env_file` do not execute shell commands. The workaround leaves the old credential in the container configuration until recreation.

Use a readable, nonempty regular file (a symlink to one is accepted). Paths may contain spaces. Only terminal LF/CRLF sequences are removed; embedded line breaks, lone CR, NUL and other controls are rejected. Bearer tokens may contain ASCII letters, digits and `-._~+/`, with optional trailing `=` padding. Password/URL inputs retain spaces, quotes and punctuation. External permissions and ownership are unchanged.

Choose a compatible published image, or optionally build a local CPU image from this checkout. For a local build, merge the existing configuration with the [Compose override](docs/examples/compose.secrets.yml):

```bash
docker build -t uplinkcrate:secret-files-candidate .
SECRET_FILE_IMAGE=uplinkcrate:secret-files-candidate SECRET_FILE_PATH=/absolute/path/to/api-key \
  docker compose -f docker-compose.yml -f docs/examples/compose.secrets.yml config
```

Review the merged configuration before starting only the affected service with the same project, volumes and file arguments. Remove its direct-key assignment first. Older published images may ignore these inputs; select an image containing this implementation.

**Credential storage**

Primary keys still reach existing persisted/shared key files and generated configuration. Back up and restrict those copies. File input does not provide encryption or remove secrets from process environments, arguments or upstream state.

The admin password remains a first-run input; changing its file does not reset an existing account. GitHub/Brave/PostgreSQL file inputs feed initial MCP settings. Existing administrator-maintained `mcp_settings.json` is preserved; update those server credentials through the dashboard/settings procedure instead of deleting users or regenerating settings. The strict saved `.api_key` reader still rejects trailing newlines; terminal-newline acceptance applies only to new external inputs.

**Rotation and rollback**

Rotation is startup-based. After making new contents visible, restart the affected container and refresh credential consumers. Changing the container's environment configuration or mounts requires recreation. Atomic replacement of a bind-mounted host file can leave the old inode mounted; verify visibility and recreate the affected container if needed. Keep persistent volumes and backups. Before downgrading, configure a direct/saved credential supported by the older image and verify protected requests with correct, wrong and missing credentials.

**Compatibility**

CI covers image builds, authentication and standalone Docker Compose secret mounts for the tested variants. Podman, rootless operation, Podman Compose, Swarm, Kubernetes and GPU acceleration were not tested.

</details>

## Managing MCP servers

Use `docker exec` to manage the gateway with the `mcp_manage` helper script.

**List enabled servers:**

```bash
docker exec mcp mcp_manage --list
```

**Test a specific server:**

```bash
docker exec mcp mcp_manage --test fetch
docker exec mcp mcp_manage --test github
```

**Show gateway status:**

```bash
docker exec mcp mcp_manage --status
```

**Show the API key:**

```bash
docker exec mcp mcp_manage --showkey
```

**Get the API key** (machine-readable, for use in scripts):

```bash
uplink_api_key="$(docker exec mcp mcp_manage --getkey)"
```

**Add or remove servers at runtime:**

Use the MCPHub dashboard at `http://<server>:3000/` to add, configure, or remove MCP servers without restarting the container. Changes are saved to the persistent volume and survive restarts.

> [!NOTE]
> `MCP_SERVERS` only applies on the **first run** when `mcp_settings.json` is created. After that, the dashboard is the way to manage servers. Resetting the file this way replaces any server configuration saved through the dashboard. To re-apply `MCP_SERVERS` from scratch, remove the config file and restart:

```bash
docker exec mcp rm /var/lib/mcp/mcp_settings.json
docker restart mcp
```

## Using the API

MCP requests require a valid Bearer token. The bootstrap key remains supported; retrieve it first:

```bash
uplink_api_key="$(docker exec mcp mcp_manage --getkey)"
```

**MCP endpoint (all enabled servers):**

```bash
curl http://localhost:3000/mcp \
  -H "Authorization: Bearer $uplink_api_key"
```

**MCP endpoint (specific server):**

```bash
curl http://localhost:3000/mcp/fetch \
  -H "Authorization: Bearer $uplink_api_key"
```

**Dashboard** (web UI):

Open `http://localhost:3000/` in a browser with `Authorization: Bearer <key>`, or use a client that supports header injection.

**Health check** (no auth required):

```bash
curl http://localhost:3000/health
```

### Authentication and dashboard keys

Standard self-hosted, JSON-backed deployments at the root URL support keys created in the MCPHub dashboard. Copy the actual token when it is created, not its masked listing. Use a route allowed by its scope, such as `/mcp/fetch` for a key limited to `fetch`; server-, group- and custom-limited keys cannot initialize the global `/mcp` aggregate. User-level keys retain their owner's permissions, and exclusion-scoped keys retain native filtering.

By default, use `Authorization: Bearer <token>`. If you configure a different native bearer header, use that header for dashboard-created MCP keys; the bootstrap key still works through standard `Authorization`. Do not send conflicting credentials in both headers. Authentication remains mandatory even if the stored native bearer setting is false; the dashboard cannot disable the wrapper's protection.

Dashboard/static and management routes still require the bootstrap key. Protected management APIs additionally require the normal dashboard login/JWT; the bootstrap key is not an administrator login. Dashboard-created MCP keys do not replace that outer gate.

Sessions belong to one credential and permission state. Reinitialize after restarting the gateway or changing a key's scopes or owner permissions. Revoked/disabled/deleted keys fail on later requests, but already accepted work or an open response may continue. A bare GET is not a complete MCP connection test; use a compatible client or `mcp_manage --test fetch`, which now performs an authenticated initialize and tools listing and exits nonzero on failure.

Database, hosted, nonroot base-path, intentional `skipAuth`, advanced identity-provider and unsupported header configurations use observable `legacy` bootstrap-only mode, or stop if startup is unsafe. Dashboard-created key support is not claimed in that mode. Check `mcp_manage --status`. See [authentication, upgrade and rollback details](docs/authentication.md) before rotating keys or changing deployment mode.

### Connecting AI clients

**Cline (VS Code)** — in Cline's MCP settings:

```json
{
  "mcpServers": {
    "gateway": {
      "url": "http://localhost:3000/mcp",
      "transport": "streamable-http",
      "headers": {
        "Authorization": "Bearer <api_key>"
      }
    }
  }
}
```

**Claude Desktop** — in `claude_desktop_config.json`:

```json
{
  "mcpServers": {
    "gateway": {
      "url": "http://localhost:3000/mcp",
      "transport": "streamable-http",
      "headers": {
        "Authorization": "Bearer <api_key>"
      }
    }
  }
}
```

## Persistent data

All gateway data is stored in the Docker volume (`/var/lib/mcp` inside the container):

```
/var/lib/mcp/
├── mcp_settings.json   # Generated MCPHub configuration
├── .api_key            # API key (auto-generated, or synced from MCP_API_KEY)
├── .initialized        # First-run marker
├── .port               # Saved port (used by mcp_manage)
├── .servers            # Enabled servers list (used by mcp_manage)
└── .Caddy.json         # Generated Caddy config (auth proxy)
```

`mcp_settings.json` is generated from `MCP_SERVERS` on first run only. Subsequent restarts reuse the existing file, preserving any changes made via the dashboard.

Back up the Docker volume to preserve your configuration and API key.

MCPHub 1.2.2 hashes existing raw dashboard API keys without changing their tokens or scopes. New tokens are shown only once. Preserve the entire volume, including any `mcp_settings.json.credentials.key` file used for personal credentials. Older upstream versions cannot interpret hashed keys. Enabled hash-only keys can also break MCP requests in 1.0.38 even with native Bearer authentication disabled; read the [rollback limits](docs/authentication.md#upgrade-and-rollback) before downgrading.

## Using docker-compose

```bash
cp mcp.env.example mcp.env
# Edit mcp.env and set your values, then:
docker compose up -d
docker logs mcp
```

Example `docker-compose.yml` (already included):

```yaml
services:
  mcp:
    image: hwdsl2/mcp-gateway
    container_name: mcp
    restart: always
    ports:
      - "3000:3000/tcp"  # For a host-based reverse proxy, change to "127.0.0.1:3000:3000/tcp"
    volumes:
      - mcp-data:/var/lib/mcp
      - ./mcp.env:/mcp.env:ro
      # Mount host directories for the filesystem MCP server (optional):
      # - /path/to/docs:/data/docs:ro
      # - /path/to/code:/data/code:ro

volumes:
  mcp-data:
    name: mcp-data
```

> [!NOTE]
> For internet-facing deployments, use a [reverse proxy](#using-a-reverse-proxy) to add HTTPS. Also change `"3000:3000/tcp"` to `"127.0.0.1:3000:3000/tcp"` in `docker-compose.yml`, to prevent direct access to the unencrypted port.

## Using a reverse proxy

For internet-facing deployments, place a reverse proxy in front of UplinkCrate to handle HTTPS termination. The server works without HTTPS on a local or trusted network, but HTTPS is recommended when the API endpoint is exposed to the internet.

Use one of the following addresses to reach the UplinkCrate container from your reverse proxy:

- **`mcp:3000`** — if your reverse proxy runs as a container in the **same Docker network** as UplinkCrate (e.g. defined in the same `docker-compose.yml`).
- **`127.0.0.1:3000`** — if your reverse proxy runs **on the host** and port `3000` is published (the default `docker-compose.yml` publishes it).

**Note:** The `Authorization: Bearer` header passes through reverse proxies automatically — no special configuration needed.

**Example with [Caddy](https://caddyserver.com/docs/) ([Docker image](https://hub.docker.com/_/caddy))** (automatic TLS via Let's Encrypt, reverse proxy in the same Docker network):

`Caddyfile`:
```
mcp.example.com {
  reverse_proxy mcp:3000
}
```

**Example with nginx** (reverse proxy on the host):

```nginx
server {
    listen 443 ssl;
    server_name mcp.example.com;

    ssl_certificate     /path/to/cert.pem;
    ssl_certificate_key /path/to/key.pem;

    location / {
        proxy_pass         http://127.0.0.1:3000;
        proxy_set_header   Host $host;
        proxy_set_header   X-Real-IP $remote_addr;
        proxy_set_header   X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header   X-Forwarded-Proto $scheme;
        proxy_http_version 1.1;       # required for SSE and WebSocket
        proxy_read_timeout 300s;
        proxy_buffering    off;
        proxy_set_header   Upgrade $http_upgrade;
        proxy_set_header   Connection "upgrade";
    }
}
```

After setting up a reverse proxy, set `MCP_HOST=mcp.example.com` in your `env` file so that the correct endpoint URL is shown in the startup logs and `mcp_manage --showkey` output.

## Update Docker image

To update the Docker image and container, first [download](#download) the latest version:

```bash
docker pull hwdsl2/mcp-gateway
```

If the Docker image is already up to date, you should see:

```
Status: Image is up to date for hwdsl2/mcp-gateway:latest
```

Otherwise, it will download the latest version. Remove and re-create the container:

```bash
docker rm -f mcp
# Then re-run the docker run command from Quick start with the same volume.
```

Your configuration and API key are preserved in the `mcp-data` volume.

## Using with other AI services

UplinkCrate can be used as the MCP tool gateway in a broader self-hosted AI setup.

For full and lightweight Docker Compose stacks, manual `docker run` examples, and voice/RAG/MCP pipeline examples with SpeakCrate, EmbedCrate, GatewayCrate, InferCrate, ParseCrate, and UplinkCrate, see [Self-Hosted AI Stack](https://github.com/hwdsl2/self-hosted-ai-stack).

**Related AI services:**

- **Voice:** [ScribeCrate](https://github.com/hwdsl2/scribecrate), [SpeakCrate](https://github.com/hwdsl2/speakcrate)
- **Documents & search:** [ParseCrate](https://github.com/hwdsl2/parsecrate), [EmbedCrate](https://github.com/hwdsl2/embedcrate)
- **Models & gateways:** [InferCrate](https://github.com/hwdsl2/infercrate), [GatewayCrate](https://github.com/hwdsl2/gatewaycrate)

**Connect UplinkCrate to GatewayCrate:**

For GatewayCrate or another compatible LiteLLM deployment, add UplinkCrate as an MCP tool source:

```yaml
# In your LiteLLM config, add the MCP gateway as a tool source:
mcp_servers:
  - url: http://mcp:3000/mcp
    transport: http
    headers:
      Authorization: "Bearer <uplink_api_key>"
```

## Usage counts

This image uses public GitHub release asset download counts for anonymous, aggregate usage counts. Counts are approximate and are not unique users or active installs. The image does not send a telemetry payload or use a private collector. It only attempts the best-effort count after the gateway starts successfully with a mounted `/var/lib/mcp` volume, and again when that persistent install first runs a different image build. To opt out, set `MCP_DISABLE_USAGE_COUNTS=1`.

## Technical details

- Base image: `samanhappy/mcphub` (Python 3.13 + Node.js 22)
- Authentication: [Caddy](https://caddyserver.com) plus an in-process mandatory MCP policy; legacy mode retains the bootstrap-only proxy
- Gateway: [MCPHub](https://github.com/samanhappy/mcphub) (multi-server MCP hub)
- MCPHub internal port: `3001` (bound to IPv4 loopback; Caddy proxies from `MCP_PORT`)
- Data directory: `/var/lib/mcp` (Docker volume)
- Gateway API: `http://localhost:3000` (or your configured port)
- MCP endpoint: `http://localhost:3000/mcp`
- Multi-arch: `linux/amd64`, `linux/arm64`

## License

**Note:** The software components inside the pre-built image (such as MCPHub, Caddy, and their dependencies) are under the respective licenses chosen by their respective copyright holders. As for any pre-built image usage, it is the image user's responsibility to ensure that any use of this image complies with any relevant licenses for all software contained within.

Copyright (C) 2026 Lin Song   
This work is licensed under the [MIT License](https://opensource.org/licenses/MIT).

**MCPHub** is Copyright (C) 2025 samanhappy, and is distributed under the [Apache License 2.0](https://github.com/samanhappy/mcphub/blob/main/LICENSE).

**Caddy** is Copyright (C) 2015 Matthew Holt and The Caddy Authors, and is distributed under the [Apache License 2.0](https://github.com/caddyserver/caddy/blob/master/LICENSE).

This project is an independent Docker setup for MCPHub and is not affiliated with, endorsed by, or sponsored by MCPHub.
