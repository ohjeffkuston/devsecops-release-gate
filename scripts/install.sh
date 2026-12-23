#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .tools
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fetch() {
  local url=$1 sha=$2 path=$3
  curl --fail --silent --show-error --location --retry 2 --max-time 120 "$url" -o "$path"
  printf '%s  %s\n' "$sha" "$path" | shasum -a 256 -c -
}
case "$(uname -s)/$(uname -m)" in
  Linux/x86_64)
    trivy_asset=Linux-64bit
    trivy_sha=c9504e6ff8184b91e8e7266c84ad8538f76347f1e5488e07cb083855883cd9a6
    gosec_asset=linux_amd64
    kubectl_platform=linux/amd64
    kubectl_sha=629d3f410e09bf49b64ae7079f7f0bda1191efed311f7d37fdbab0ad5b0ec2b7
    gosec_sha=3fcce2c4e802ff4169217874602a7df355e9a37bcb6ffaa34b08f3d5f336cdfb
    fetch https://kind.sigs.k8s.io/dl/v0.32.0/kind-linux-amd64 50030de23cf40a18505f20426f6a8506bedf13c6e509244bd1fa9463721b0f54 .tools/kind
    chmod +x .tools/kind
    ;;
  Darwin/arm64)
    trivy_asset=macOS-ARM64
    trivy_sha=83a0ed9b360e31c07b9bdfed3dadea01136f83fbe3b7f6f57112b2aa033783c5
    gosec_asset=darwin_arm64
    kubectl_platform=darwin/arm64
    kubectl_sha=9092778abaef3079449da4cd70ded0e4be112480c93efcdeace3155968d1d133
    gosec_sha=cac8c480673fc179798402b6d86efc12b6bcf11c18bcf377fda02cc55846dd97
    ;;
  *) echo 'Unsupported tools platform' >&2; exit 1 ;;
esac
fetch "https://dl.k8s.io/release/v1.36.1/bin/$kubectl_platform/kubectl" "$kubectl_sha" .tools/kubectl
chmod +x .tools/kubectl
fetch "https://github.com/aquasecurity/trivy/releases/download/v0.77.0/trivy_0.77.0_${trivy_asset}.tar.gz" "$trivy_sha" "$tmp/trivy.tgz"
tar -xzf "$tmp/trivy.tgz" -C .tools trivy
fetch "https://github.com/securego/gosec/releases/download/v2.30.0/gosec_2.30.0_${gosec_asset}.tar.gz" "$gosec_sha" "$tmp/gosec.tgz"
tar -xzf "$tmp/gosec.tgz" -C .tools gosec
