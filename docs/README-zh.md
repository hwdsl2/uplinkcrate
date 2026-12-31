[English](../README.md) | [简体中文](README-zh.md) | [繁體中文](README-zh-Hant.md) | [Русский](README-ru.md)

# UplinkCrate

**开源、自托管的 MCP 网关。**

[![构建状态](https://github.com/hwdsl2/uplinkcrate/actions/workflows/main.yml/badge.svg)](https://github.com/hwdsl2/uplinkcrate/actions/workflows/main.yml) &nbsp;[![Docker Pulls](https://raw.githubusercontent.com/hwdsl2/badges/main/img/docker-pulls-mcp-gateway.svg)](https://hub.docker.com/r/hwdsl2/mcp-gateway) &nbsp;[![授权协议: MIT](images/license.svg)](https://opensource.org/licenses/MIT)

通过 UplinkCrate，为 AI 客户端提供经过身份验证的多个 [MCP](https://modelcontextprotocol.io/) 工具服务器访问。基于 [MCPHub](https://github.com/samanhappy/mcphub) 和 Caddy 身份验证代理，提供 Streamable HTTP 和 SSE 访问、服务器路由，以及自托管工具网关的仪表板。

> 本项目原名为 `docker-mcp-gateway`，由 [hwdsl2](https://github.com/hwdsl2) 维护。Docker 镜像名称仍为 `hwdsl2/mcp-gateway`。

**功能特性：**

- **默认安全：** MCP 强制认证支持引导密钥和在仪表板中创建的限定范围密钥；Caddy 仍要求使用引导密钥访问仪表板和管理路由。
- **多服务器网关：** 在单一 HTTP 端点后运行多个 MCP 工具服务器
- **路径路由：** 通过 `/mcp` 访问所有服务器，或通过 `/mcp/<名称>` 访问指定服务器
- **MCP 传输模式：** 支持 Streamable HTTP + SSE 两种 MCP 传输模式
- **内置 MCP 服务器：** filesystem、fetch、GitHub、Brave Search、Git、PostgreSQL、memory、sequential-thinking
- **仪表板：** 位于 `/` 的 Web UI，用于监控 MCP 服务器状态
- **环境文件配置：** 简单的 `mcp.env` 文件；无需编辑 JSON
- **LiteLLM 集成：** 与 LiteLLM（包括 [GatewayCrate](https://github.com/hwdsl2/gatewaycrate)）配合，为兼容的 LLM 提供 MCP 工具访问。
- **自动构建：** 通过 [GitHub Actions](https://github.com/hwdsl2/uplinkcrate/actions) 自动构建和发布

**另提供：** [GatewayCrate](https://github.com/hwdsl2/gatewaycrate/blob/main/docs/README-zh.md)（模型请求路由）、[InferCrate](https://github.com/hwdsl2/infercrate/blob/main/docs/README-zh.md)（在本地运行语言模型）和 [Self-Hosted AI Stack](https://github.com/hwdsl2/self-hosted-ai-stack/blob/main/docs/README-zh.md)（可调用工具的 AI 助手）。

> 📘 **The Self-Hosted AI Builder’s Guide** 介绍如何配置此服务，并将其与其他自托管 AI 工具集成。 **电子书现价 $0.99**（[Kindle](https://books2read.com/aiguide?store=amazon)、[Google Play](https://books2read.com/aiguide?store=google)） · [平装书](https://books2read.com/aiguide?store=amazon-paperback&format=PAPERBACK)

## 快速开始

**第一步。** 启动 UplinkCrate：

```bash
docker run \
    --name mcp \
    --restart=always \
    -v mcp-data:/var/lib/mcp \
    -p 3000:3000/tcp \
    -d hwdsl2/mcp-gateway
```

默认情况下，系统会在首次启动时自动生成引导 API 密钥并显示在容器日志中。该密钥仍可用于 MCP 集成和仪表板访问；在受支持的部署中，MCP 客户端也可使用在仪表板中创建且具有适当访问范围的密钥。

> [!NOTE]
> 对于面向互联网的部署，请使用[反向代理](#使用反向代理)添加 HTTPS。在这种情况下，还需将 `docker run` 命令中的 `-p 3000:3000/tcp` 替换为 `-p 127.0.0.1:3000:3000/tcp`，以防止直接访问未加密的端口。

**第二步。** 获取 API 密钥：

```bash
# 在容器日志中查看密钥
docker logs mcp

# 或获取密钥以在脚本中使用
uplink_api_key="$(docker exec mcp mcp_manage --getkey)"
```

API 密钥显示在标有 **UplinkCrate API key** 的方框中。随时可以通过以下命令重新显示：

```bash
docker exec mcp mcp_manage --showkey
```

**第三步。** 通过 API 测试：

```bash
uplink_api_key="$(docker exec mcp mcp_manage --getkey)"

# 测试 MCP 端点（默认启用 fetch 服务器）
curl http://localhost:3000/mcp \
  -H "Authorization: Bearer $uplink_api_key"

# 检查网关健康状态（无需认证）
curl http://localhost:3000/health
```

**注意：** `docker exec` 管理命令（`mcp_manage`）不需要 API 密钥。

要了解有关如何使用此镜像的更多信息，请阅读以下各节。

## 社区

- 📬 [获取项目更新和免费部署指南](https://selfhostedstack.beehiiv.com/subscribe?utm_campaign=ai-zh)（每月 1–2 封邮件；指南为英文 PDF）
- 💬 加入 [r/selfhostedstack](https://www.reddit.com/r/selfhostedstack/) 社区，参与讨论和项目展示
- ⭐ 如果你觉得本项目有用，请为仓库加星——这有助于让更多人发现它。

<details>
<summary>自托管 VPN 和网络项目</summary>

- [Setup IPsec VPN](https://github.com/hwdsl2/setup-ipsec-vpn/blob/master/README-zh.md)
- [Docker 上的 IPsec VPN](https://github.com/hwdsl2/docker-ipsec-vpn-server/blob/master/README-zh.md)
- [WireGuard](https://github.com/hwdsl2/docker-wireguard/blob/main/docs/README-zh.md)
- [OpenVPN](https://github.com/hwdsl2/docker-openvpn/blob/main/docs/README-zh.md)
- [Headscale](https://github.com/hwdsl2/docker-headscale/blob/main/docs/README-zh.md)

</details>

## 系统要求

- 已安装 Docker 的 Linux 服务器（本地或云端）
- 至少 512 MB 可用内存
- TCP 端口 3000（或您配置的端口）需可访问

## 下载

从 [Docker Hub 镜像仓库](https://hub.docker.com/r/hwdsl2/mcp-gateway/)获取可信构建版本：

```bash
docker pull hwdsl2/mcp-gateway
```

也可从 [Quay.io](https://quay.io/repository/hwdsl2/mcp-gateway) 下载：

```bash
docker pull quay.io/hwdsl2/mcp-gateway
docker image tag quay.io/hwdsl2/mcp-gateway hwdsl2/mcp-gateway
```

支持平台：`linux/amd64` 和 `linux/arm64`。

## 环境变量

所有变量均为可选。如果未设置，将自动使用安全默认值。

此 Docker 镜像使用以下变量，可在 `env` 文件中声明（参见[示例](../mcp.env.example)）：

| 变量 | 说明 | 默认值 |
|---|---|---|
| `MCP_API_KEY` | 用于 MCP 集成及仪表板/管理路由外层认证的引导密钥；为空或未设置时复用已保存的密钥，仅在不存在时自动生成 | 已保存或自动生成 |
| `MCP_PORT` | 网关的 TCP 端口（1–65535） | `3000` |
| `MCP_HOST` | 在启动信息和 `--showkey` 输出中显示的主机名或 IP | 自动检测 |
| `MCP_SERVERS` | 要启用的 MCP 服务器列表（逗号分隔） | `fetch` |
| `MCP_ADMIN_PASSWORD` | MCPHub 仪表板管理员账户密码（未设置时首次启动自动生成） | 自动生成 |
| `MCP_DISABLE_USAGE_COUNTS` | 设为 `1` 可禁用匿名聚合使用计数。 | *（未设置）* |

**注意：** 在 `env` 文件中，您可以将值用单引号括起来，例如 `VAR='value'`。不要在 `=` 两侧添加空格。如果您更改了 `MCP_PORT`，请相应地更新 `docker run` 命令中的 `-p` 标志。

使用 `env` 文件的示例：

```bash
cp mcp.env.example mcp.env
# 编辑 mcp.env 并设置您的值，然后：
docker run \
    --name mcp \
    --restart=always \
    -v mcp-data:/var/lib/mcp \
    -v ./mcp.env:/mcp.env:ro \
    -p 3000:3000/tcp \
    -d hwdsl2/mcp-gateway
```

### 可用的 MCP 服务器

在 `MCP_SERVERS` 中列出要启用的服务器（逗号分隔）：

| 服务器 | 所需配置 | 说明 |
|---|---|---|
| `fetch` | — | 获取 URL 并提取内容 |
| `filesystem` | `MCP_FILESYSTEM_DIRS` | 在允许的目录中读写文件 |
| `github` | `MCP_GITHUB_TOKEN` | GitHub API 访问（仓库、Issue、PR） |
| `brave-search` | `MCP_BRAVE_API_KEY` | 通过 Brave Search API 进行网页搜索 |
| `git` | `MCP_GIT_REPO` | Git 仓库工具（状态、diff、提交、日志） |
| `postgres` | `MCP_POSTGRES_URL` | 查询 PostgreSQL 数据库 |
| `memory` | — | 知识图谱/持久化记忆 |
| `sequential-thinking` | — | 结构化思考与推理 |

**示例：**

```bash
# 启用 filesystem、fetch 和 GitHub 服务器
MCP_SERVERS=filesystem,fetch,github
MCP_FILESYSTEM_DIRS=/data/docs,/data/projects
MCP_GITHUB_TOKEN=ghp_your_token_here
```

对于 `filesystem` 服务器，需将主机目录挂载到容器中：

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

对于 `git` 服务器，需将仓库挂载到容器中并设置 `MCP_GIT_REPO`：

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

<a id="secret-files"></a>

## 密钥文件

可通过 `MCP_API_KEY_FILE`、`MCP_ADMIN_PASSWORD_FILE`、`MCP_GITHUB_TOKEN_FILE`、`MCP_BRAVE_API_KEY_FILE`、`MCP_POSTGRES_URL_FILE` 从挂载文件读取 API 密钥、初始管理员密码及 MCP 服务器凭据。未设置这些输入时，现有配置保持不变。

请使用兼容镜像及可读、非空的文件。对应的直接变量必须完全不设置，包括容器配置或挂载 env 文件中的空赋值。请参阅[Compose 示例](examples/compose.secrets.yml)，并在更改凭据来源前展开下方的说明。

现有持久化和共享凭据副本仍会使用；请限制访问并将这些副本纳入备份。管理员密码文件只用于首次初始化。

<details>
<summary>设置、轮换与回滚</summary>

**设置**

挂载 env 文件保持原有优先级。若同时设置对应的直接变量和文件输入（即使直接变量为空），或指定空路径、无效文件，启动会在写入凭据或配置之前终止。

注：若对应直接变量来自 `-e` 或 Compose `environment`，请移除该赋值并重建容器。另一种做法是删除绑定挂载的 `mcp.env` 中的直接赋值，在对应 `_FILE` 变量的赋值前加入相应的 `unset` 命令（例如 `unset MCP_API_KEY`），确认容器能看到更新后的文件后重启。此命令适用于由 shell 读取执行的绑定挂载文件；Docker `--env-file` 和 Compose `env_file` 不会执行 shell 命令。容器配置中的旧凭据仍会保留，直到重建容器。

文件必须可读、非空且为普通文件；允许指向普通文件的符号链接，路径可含空格。仅移除末尾的 LF/CRLF 序列；拒绝内部换行、单独 CR、NUL 及其他控制字符。Bearer 令牌仅允许 ASCII 字母、数字及 `-._~+/`，末尾可带 `=` 填充。密码和 URL 保留空格、引号及标点。不会更改源文件权限或所有者。

使用[可选 Compose secret 覆盖文件](examples/compose.secrets.yml)，显式设置 `SECRET_FILE_IMAGE` 为兼容镜像、`SECRET_FILE_PATH` 为主机密钥路径，并移除直接密钥赋值。先合并现有 Compose 文件运行 `config`，检查后仅重建受影响的服务，保留项目名和数据卷。旧镜像可能忽略新输入；可选的本地 CPU 构建方法见[英文说明](../README.md#secret-files)。

**凭据存储**

主密钥仍会写入现有的持久化或共享密钥文件及生成配置。请限制访问并备份这些副本。文件输入不提供加密，也不保证密钥不会出现在进程环境、参数或上游状态中。

管理员密码仍只用于首次初始化，修改文件不会重置现有账户。GitHub、Brave 和 PostgreSQL 输入用于初始 MCP 配置。已有 `mcp_settings.json` 会保留；请通过面板或配置流程更新对应服务器凭据，不要删除用户或重新生成设置。已有 `.api_key` 仍严格拒绝末尾换行；新文件输入的换行规则不适用于它。

**轮换与回滚**

轮换在启动时生效。确认容器能看到新内容后重启，并更新相关客户端使用的凭据；容器环境配置或挂载变更需要重建容器。原子替换主机绑定文件可能保留旧 inode，此时需重建受影响的容器。降级前先配置旧镜像支持的直接或已保存凭据，并验证正确、错误和缺失凭据的受保护请求。保留数据卷和备份。

**兼容性**

CI 已对所测镜像变体完成镜像构建、认证及独立 Docker Compose 密钥挂载检查。未验证 Podman、rootless 模式（容器引擎以普通用户身份运行）、Podman Compose、Swarm、Kubernetes 或 GPU 加速。

</details>

## 管理 MCP 服务器

使用 `docker exec` 通过 `mcp_manage` 辅助脚本管理网关。

**列出已启用的服务器：**

```bash
docker exec mcp mcp_manage --list
```

**测试指定服务器：**

```bash
docker exec mcp mcp_manage --test fetch
docker exec mcp mcp_manage --test github
```

**显示网关状态：**

```bash
docker exec mcp mcp_manage --status
```

**显示 API 密钥：**

```bash
docker exec mcp mcp_manage --showkey
```

**获取 API 密钥**（机器可读，用于脚本）：

```bash
uplink_api_key="$(docker exec mcp mcp_manage --getkey)"
```

**在运行时添加或删除服务器：**

使用 MCPHub 仪表板（`http://<服务器>:3000/`）在不重启容器的情况下添加、配置或删除 MCP 服务器。更改将保存到持久卷并在重启后保留。

> [!NOTE]
> `MCP_SERVERS` 仅在**首次运行**创建 `mcp_settings.json` 时生效。此后，请通过仪表板管理服务器。以这种方式重置文件，会替换通过仪表板保存的所有服务器配置。要从头重新应用 `MCP_SERVERS`，请删除配置文件并重启：

```bash
docker exec mcp rm /var/lib/mcp/mcp_settings.json
docker restart mcp
```

## 使用 API

MCP 请求需要有效的 Bearer Token。引导密钥仍受支持，首先获取该密钥：

```bash
uplink_api_key="$(docker exec mcp mcp_manage --getkey)"
```

**MCP 端点（所有已启用服务器）：**

```bash
curl http://localhost:3000/mcp \
  -H "Authorization: Bearer $uplink_api_key"
```

**MCP 端点（指定服务器）：**

```bash
curl http://localhost:3000/mcp/fetch \
  -H "Authorization: Bearer $uplink_api_key"
```

**仪表板**（Web UI）：

在浏览器中打开 `http://localhost:3000/`，并添加 `Authorization: Bearer <key>` 请求头，或使用支持请求头注入的客户端。

**健康检查**（无需认证）：

```bash
curl http://localhost:3000/health
```

### 认证与仪表板密钥

使用 JSON 存储且部署在根 URL 的标准自托管实例支持在 MCPHub 仪表板中创建的密钥。请在创建时复制实际令牌，而非列表中掩码显示的值。使用其范围允许的路由，例如仅允许 `fetch` 的密钥应使用 `/mcp/fetch`；限定服务器、组或自定义范围的密钥无法初始化全局 `/mcp` 聚合。用户级密钥仍遵循其所有者的权限，排除范围密钥仍使用原生过滤规则。

默认使用 `Authorization: Bearer <token>`。若配置了其他原生 Bearer 请求头，仪表板 MCP 密钥应使用该请求头；引导密钥仍可使用标准 `Authorization`。不要在两个请求头中发送不同凭据。即使已保存的原生 Bearer 设置为 false，认证仍为强制要求，无法从仪表板关闭封装层的保护。

仪表板、静态资源和管理路由仍要求引导密钥。受保护的管理 API 还需要正常的仪表板登录/JWT；引导密钥并非管理员登录凭据，仪表板 MCP 密钥也不能替代外层认证。

会话绑定于单个凭据及其权限状态。重启网关或更改密钥范围、所有者权限后，请重新初始化会话。撤销、停用或删除密钥会拒绝后续请求，但已接受的工作或已打开的响应可能继续运行。单独的 GET 不构成完整 MCP 连接测试；请使用兼容客户端，或运行 `mcp_manage --test fetch`。该命令现在会执行经过认证的初始化和工具列表请求，并在失败时返回非零退出码。

数据库、托管模式、非根基础路径、显式 `skipAuth`、高级身份提供方及不受支持的请求头配置使用可观察的 `legacy` 引导密钥专用模式，或在无法安全启动时停止。此模式不保证支持仪表板创建的密钥。使用 `mcp_manage --status` 查看模式。轮换密钥或更改部署模式前，请阅读[认证、升级和回滚详情（英文）](authentication.md)。

### 连接 AI 客户端

**Cline（VS Code）** — 在 Cline 的 MCP 设置中：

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

**Claude Desktop** — 在 `claude_desktop_config.json` 中：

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

## 持久化数据

所有网关数据存储在 Docker 卷中（容器内的 `/var/lib/mcp`）：

```
/var/lib/mcp/
├── mcp_settings.json   # 生成的 MCPHub 配置
├── .api_key            # API 密钥（自动生成，或从 MCP_API_KEY 同步）
├── .initialized        # 首次运行标记
├── .port               # 保存的端口（供 mcp_manage 使用）
├── .servers            # 已启用服务器列表（供 mcp_manage 使用）
└── .Caddy.json         # 生成的 Caddy 配置（认证代理）
```

`mcp_settings.json` 仅在首次运行时根据 `MCP_SERVERS` 生成。后续重启将重用现有文件，保留通过仪表板所做的任何更改。

备份 Docker 卷以保留您的配置和 API 密钥。

MCPHub 1.2.2 会将已有仪表板 API 密钥的明文存储迁移为哈希，不改变实际令牌或访问范围。新令牌仅显示一次。请保留整个卷，包括个人凭据可能使用的 `mcp_settings.json.credentials.key` 文件。旧版上游软件无法识别这些哈希密钥。在 1.0.38 中，即使禁用了原生 Bearer 身份验证，已启用且仅存储哈希的密钥也可能导致 MCP 请求失败；降级前请阅读[回滚限制（英文）](authentication.md#upgrade-and-rollback)。

## 使用 docker-compose

```bash
cp mcp.env.example mcp.env
# 编辑 mcp.env 并设置您的值，然后：
docker compose up -d
docker logs mcp
```

`docker-compose.yml` 示例（已包含）：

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
      # 挂载主机目录用于 filesystem MCP 服务器（可选）：
      # - /path/to/docs:/data/docs:ro
      # - /path/to/code:/data/code:ro

volumes:
  mcp-data:
    name: mcp-data
```

> [!NOTE]
> 对于面向互联网的部署，请使用[反向代理](#使用反向代理)添加 HTTPS。在这种情况下，还需将 `docker-compose.yml` 中的 `"3000:3000/tcp"` 改为 `"127.0.0.1:3000:3000/tcp"`，以防止直接访问未加密的端口。

## 使用反向代理

如需面向公网部署，可在 UplinkCrate 前置反向代理处理 HTTPS 终止。在本地或可信网络中使用无需 HTTPS，但将 API 端点暴露在公网时建议启用 HTTPS。

从反向代理访问 UplinkCrate 容器时使用以下地址之一：

- **`mcp:3000`** — 如果反向代理作为容器运行在与 UplinkCrate **同一 Docker 网络**中（例如定义在同一 `docker-compose.yml` 中）。
- **`127.0.0.1:3000`** — 如果反向代理运行在**主机上**且端口 `3000` 已发布（默认 `docker-compose.yml` 会发布该端口）。

**注意：** `Authorization: Bearer` 头会自动通过反向代理传递，无需特殊配置。

**使用 [Caddy](https://caddyserver.com/docs/)（[Docker 镜像](https://hub.docker.com/_/caddy)）的示例**（自动 Let's Encrypt TLS，反向代理在同一 Docker 网络中）：

`Caddyfile`：
```
mcp.example.com {
  reverse_proxy mcp:3000
}
```

**使用 nginx 的示例**（反向代理运行在主机上）：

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
        proxy_http_version 1.1;       # SSE 和 WebSocket 所需
        proxy_read_timeout 300s;
        proxy_buffering    off;
        proxy_set_header   Upgrade $http_upgrade;
        proxy_set_header   Connection "upgrade";
    }
}
```

设置反向代理后，在 `env` 文件中设置 `MCP_HOST=mcp.example.com`，以便在启动日志和 `mcp_manage --showkey` 输出中显示正确的端点 URL。

## 更新 Docker 镜像

要更新 Docker 镜像和容器，请先[下载](#下载)最新版本：

```bash
docker pull hwdsl2/mcp-gateway
```

如果 Docker 镜像已是最新版本，您将看到：

```
Status: Image is up to date for hwdsl2/mcp-gateway:latest
```

否则，将下载最新版本。删除并重新创建容器：

```bash
docker rm -f mcp
# 然后使用相同的卷重新运行快速开始中的 docker run 命令。
```

您的配置和 API 密钥保存在 `mcp-data` 卷中。

## 与其他 AI 服务配合使用

UplinkCrate 可作为更广泛的自托管 AI 设置中的 MCP 工具网关。

如需完整和轻量级 Docker Compose 技术栈、手动 `docker run` 示例，以及结合 SpeakCrate、EmbedCrate、GatewayCrate、InferCrate、ParseCrate 和 UplinkCrate 的语音/RAG/MCP 流水线示例，请参阅 [Self-Hosted AI Stack](https://github.com/hwdsl2/self-hosted-ai-stack/blob/main/docs/README-zh.md)。

**相关 AI 服务：**

- **语音：** [ScribeCrate](https://github.com/hwdsl2/scribecrate/blob/main/docs/README-zh.md)、[SpeakCrate](https://github.com/hwdsl2/speakcrate/blob/main/docs/README-zh.md)
- **文档与检索：** [ParseCrate](https://github.com/hwdsl2/parsecrate/blob/main/docs/README-zh.md)、[EmbedCrate](https://github.com/hwdsl2/embedcrate/blob/main/docs/README-zh.md)
- **模型与网关：** [InferCrate](https://github.com/hwdsl2/infercrate/blob/main/docs/README-zh.md)、[GatewayCrate](https://github.com/hwdsl2/gatewaycrate/blob/main/docs/README-zh.md)

**将 UplinkCrate 连接到 GatewayCrate：**

对于 GatewayCrate 或其他兼容的 LiteLLM 部署，请将 UplinkCrate 添加为 MCP 工具来源：

```yaml
# 在 LiteLLM 配置中，将 MCP 网关添加为工具来源：
mcp_servers:
  - url: http://mcp:3000/mcp
    transport: http
    headers:
      Authorization: "Bearer <uplink_api_key>"
```

## 使用计数

此镜像使用公开的 GitHub Release 资源下载次数进行匿名聚合使用计数。计数是近似值，不代表唯一用户或活跃安装。镜像不会发送遥测负载，也不会使用私有收集器。仅当网关成功启动且挂载了 `/var/lib/mcp` 卷后，才会以尽力而为方式计数；当该持久化安装首次运行不同镜像构建时，也会再次计数。要退出，请设置 `MCP_DISABLE_USAGE_COUNTS=1`。

## 技术细节

- 基础镜像：`samanhappy/mcphub`（Python 3.13 + Node.js 22）
- 认证：[Caddy](https://caddyserver.com) 与进程内强制 MCP 策略；legacy 模式保留仅接受引导密钥的代理
- 网关：[MCPHub](https://github.com/samanhappy/mcphub)（多服务器 MCP 集线器）
- MCPHub 内部端口：`3001`（绑定到 IPv4 回环地址；Caddy 从 `MCP_PORT` 代理）
- 数据目录：`/var/lib/mcp`（Docker 卷）
- 网关 API：`http://localhost:3000`（或您配置的端口）
- MCP 端点：`http://localhost:3000/mcp`
- 多架构：`linux/amd64`、`linux/arm64`

## 许可协议

**注意：** 预构建镜像中的软件组件（如 MCPHub、Caddy 及其依赖项）遵循其各自版权持有者选择的许可证。与任何预构建镜像的使用一样，镜像用户有责任确保对此镜像的任何使用均符合其中包含的所有软件的相关许可证。

版权所有 (C) 2026 Lin Song   
本作品基于 [MIT 许可证](https://opensource.org/licenses/MIT)授权。

**MCPHub** 版权所有 (C) 2025 samanhappy，基于 [Apache 许可证 2.0](https://github.com/samanhappy/mcphub/blob/main/LICENSE) 分发。

**Caddy** 版权所有 (C) 2015 Matthew Holt 和 Caddy 作者，基于 [Apache 许可证 2.0](https://github.com/caddyserver/caddy/blob/master/LICENSE) 分发。

本项目是 MCPHub 的独立 Docker 配置，与 MCPHub 没有任何关联、背书或赞助关系。
