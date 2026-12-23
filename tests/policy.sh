#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$PWD/.tools:$PATH"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/scripts" "$tmp/bin" "$tmp/fixture"
cp scripts/gate.sh "$tmp/scripts/"
printf 'module example.test/policy\ngo 1.26\n' > "$tmp/fixture/go.mod"
printf 'package main\nimport "net/http"\nfunc main(){_ = http.ListenAndServe(":8080",nil)}\n' > "$tmp/fixture/main.go"
if (cd "$tmp/fixture" && gosec -include=G114 -fmt=json -out="$tmp/sast.json" ./...); then
  echo 'SAST unexpectedly passed the missing-timeout fixture' >&2; exit 1
fi
python3 -c 'import json,sys; assert any(i["rule_id"]=="G114" for i in json.load(open(sys.argv[1]))["Issues"])' "$tmp/sast.json"
printf '#!/usr/bin/env bash\nexit 0\n' > "$tmp/bin/gosec"
printf '#!/usr/bin/env bash\nif [[ "$1 $2" == "image inspect" ]]; then printf "sha256:%%064d\\n" 0; fi\n' > "$tmp/bin/docker"
printf '#!/usr/bin/env bash\nexit "${SCAN_STATUS}"\n' > "$tmp/bin/trivy"
printf '#!/usr/bin/env bash\ntouch sandbox-was-called\n' > "$tmp/scripts/sandbox.sh"
chmod +x "$tmp"/bin/*
for status in 1 2; do
  if (cd "$tmp" && SCAN_STATUS="$status" PATH="$tmp/bin:$PATH" bash scripts/gate.sh); then
    echo 'Pipeline unexpectedly passed a scanner failure' >&2; exit 1
  fi
  [[ ! -e "$tmp/sandbox-was-called" && ! -e "$tmp/evidence/smoke.json" ]]
done
echo 'Policy tests passed: real SAST finding; scanner finding and outage both block deployment.'
