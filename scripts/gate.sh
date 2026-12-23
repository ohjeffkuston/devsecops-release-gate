#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$PWD/.tools:$PATH"
mkdir -p evidence
rm -f evidence/{sbom.cdx.json,release.json,vulnerabilities.json,gosec.json,smoke.json}
image="release-gate:$(python3 -c 'import secrets; print(secrets.token_hex(8))')"
tmp=$(mktemp -d)
trap 'docker image rm "$image" >/dev/null 2>&1 || true; rm -rf "$tmp"' EXIT

gosec -fmt=json -out=evidence/gosec.json ./...
docker build -t "$image" .
id=$(docker image inspect --format '{{.Id}}' "$image")
[[ "$id" =~ ^sha256:[a-f0-9]{64}$ ]]
docker save "$image" -o "$tmp/image.tar"
trivy image --input "$tmp/image.tar" --scanners vuln --severity HIGH,CRITICAL \
  --exit-code 1 --format json --output evidence/vulnerabilities.json --timeout 5m --no-progress
trivy image --input "$tmp/image.tar" --format cyclonedx --output evidence/sbom.cdx.json --timeout 5m --no-progress
python3 -E - "$id" <<'PY'
import hashlib, json, pathlib, sys
def digest(path):
    return hashlib.sha256(pathlib.Path(path).read_bytes()).hexdigest()
scan = json.loads(pathlib.Path("evidence/vulnerabilities.json").read_text())
assert any(r.get("Type") == "gobinary" for r in scan["Results"]), "missing Go binary scan"
sbom = json.loads(pathlib.Path("evidence/sbom.cdx.json").read_text())
assert sbom["bomFormat"] == "CycloneDX" and sbom["components"], "empty or invalid SBOM"
pathlib.Path("evidence/release.json").write_text(json.dumps({
    "image_config_id": sys.argv[1],
    "sast_sha256": digest("evidence/gosec.json"),
    "scan_sha256": digest("evidence/vulnerabilities.json"),
    "sbom_sha256": digest("evidence/sbom.cdx.json"),
}, indent=2) + "\n")
PY
# Verify the random local tag still points to the exact scanned image before import.
[[ "$(docker image inspect --format '{{.Id}}' "$image")" == "$id" ]]
bash scripts/sandbox.sh "$image"
printf '{"sandbox_smoke":"passed"}\n' > evidence/smoke.json
