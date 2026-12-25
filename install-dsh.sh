#!/usr/bin/env bash
# WSL2 / Linux x86-64. Usage: bash install-dsh.sh [--zotero] [--no-start]
# Parse the entire installer before performing any installation steps.
install_dsh_lab() {
set -euo pipefail
umask 077
zotero=0; start=1
for arg in "$@"; do
  case "$arg" in
    --zotero) zotero=1 ;;
    --no-start) start=0 ;;
    *) echo "Unknown argument $arg" >&2; exit 2 ;;
  esac
done
[[ "$(uname -sm)" == 'Linux x86_64' && $EUID != 0 ]] || { echo '请用普通用户在 Linux x86-64 中运行'; exit 1; }
for tool in node npm git python3; do command -v "$tool" >/dev/null || { echo "缺少 $tool"; exit 1; }; done
cfg="$HOME/.config/dsh-lab"
launcher="$HOME/.local/bin/start-dsh-lab"
mkdir -p "$cfg" "$HOME/.local/bin" "$HOME/work/dsh-smoke"
if [[ ! -e "$cfg/paths.sh" ]]; then
cat > "$cfg/paths.sh" <<'EOF'
export DSH_VERSION=0.3.0-rc.5
export DSH_PREFIX="$HOME/.local/opt/dsh-$DSH_VERSION"
export DSH_HOME="$HOME/.local/share/dsh-$DSH_VERSION"
export CODEX_HOME="$HOME/.local/share/codex-for-dsh-$DSH_VERSION"
export PATH="$DSH_PREFIX/bin:$PATH"
EOF
fi
source "$cfg/paths.sh"
[[ "$DSH_VERSION" == 0.3.0-rc.5 && "$DSH_HOME" == "$HOME/.local/share/dsh-$DSH_VERSION" && "$CODEX_HOME" == "$HOME/.local/share/codex-for-dsh-$DSH_VERSION" && "$DSH_PREFIX" == "$HOME/.local/opt/dsh-$DSH_VERSION" ]] || { echo '已有配置路径与教程不一致，请检查 paths.sh'; exit 1; }
mkdir -p "$DSH_PREFIX" "$DSH_HOME" "$CODEX_HOME"
cd "$HOME/work/dsh-smoke"
if ! node -e 'const [a,b,c]=process.versions.node.split(".").map(Number);process.exit((a===24&&b*1000+c>=22003)||a>26||(a===26&&b*1000+c>=13001)?0:1)'; then
  npm install -g --prefix "$DSH_PREFIX" node@24.22.3 --no-audit --no-fund
  hash -r
fi
node -v
if [[ ! -x "$DSH_PREFIX/bin/dsh" || ! -x "$DSH_PREFIX/bin/pnpm" ]]; then
  npm install -g --prefix "$DSH_PREFIX" "@deepseek-ai/dsh@$DSH_VERSION" pnpm@11.25.0 --no-fund --no-audit
  hash -r
fi
dsh --profile web --dump-config >/dev/null
dsh plugin --profile web add -E "@deepseek-ai/dsh-subagent-codex@$DSH_VERSION" dsh-better-sidebar@0.36.0 dsh-agent-persona@0.3.0
if ((zotero)); then
  dsh plugin --profile web add 'github:hudsonhou/dsh-zotero-workspace#v0.1.1' || echo 'Zotero 安装失败，请检查 GitHub 连通性和插件安装日志。' >&2
fi
if [[ ! -e "$cfg/codex.patch.yml" ]]; then
cat >"$cfg/codex.patch.yml" <<'EOF'
- id: subagent-codex
  config:
    providerName: codex
    permissionMode: never
    env:
      CODEX_HOME: !!js process.env.CODEX_HOME
      MAGPIE_CODEX_API_KEY: !!js process.env.MAGPIE_CODEX_API_KEY
EOF
fi
if [[ ! -e "$launcher" ]]; then
cat >"$launcher" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
umask 077
cfg="$HOME/.config/dsh-lab"
source "$cfg/paths.sh"
cd "$HOME/work/dsh-smoke"
if [[ ! -e "$CODEX_HOME/config.toml" ]]; then
  read -rp 'Codex 模型 ID（直接回车仅启动 Web）: ' model
  if [[ -n "$model" ]]; then
    read -rp 'Responses 网关 Base URL [http://127.0.0.1:11001/v1]: ' url
    python3 - "$model" "${url:-http://127.0.0.1:11001/v1}" <<'PY'
from pathlib import Path
from urllib.parse import urlsplit
import json,sys,os
model,url=sys.argv[1:]
u=urlsplit(url)
if not u.hostname or u.username or u.password or u.query or u.fragment or not (u.scheme=='https' or (u.scheme=='http' and u.hostname in ('127.0.0.1','localhost','::1'))):
    sys.exit('请使用 HTTPS 或本机回环地址，并单独输入认证信息。')
with (Path(os.environ['CODEX_HOME'])/'config.toml').open('x') as f:
    print(f"""model_provider = "magpie"
model = {json.dumps(model)}
sandbox_mode = "workspace-write"

[model_providers.magpie]
name = "Magpie Responses"
base_url = {json.dumps(url.rstrip('/'))}
env_key = "MAGPIE_CODEX_API_KEY"
wire_api = "responses"
""",file=f)
PY
  fi
fi
if [[ -f "$cfg/secret.sh" ]]; then source "$cfg/secret.sh"; fi
if [[ -f "$CODEX_HOME/config.toml" ]] && grep -q MAGPIE_CODEX_API_KEY "$CODEX_HOME/config.toml" && [[ -z "${MAGPIE_CODEX_API_KEY:-}" ]]; then
  read -rsp 'Codex 专用 API Key（隐藏输入，本次有效）: ' MAGPIE_CODEX_API_KEY
  echo
  export MAGPIE_CODEX_API_KEY
fi
exec "$DSH_PREFIX/bin/dsh" --profile web --patch "$cfg/codex.patch.yml" --host 127.0.0.1 --port 3080 --no-open "$@"
EOF
chmod 700 "$launcher"
fi
dsh --profile web --patch "$cfg/codex.patch.yml" --dump-config >/dev/null
echo "启动命令：$launcher"
if ((start)); then
  if ( : </dev/tty ) 2>/dev/null; then
    exec "$launcher" </dev/tty
  else
    echo '未检测到交互终端，请在 WSL 终端中执行上面的启动命令。'
  fi
fi
}

install_dsh_lab "$@" </dev/null
