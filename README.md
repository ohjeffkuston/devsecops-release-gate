# DevSecOps Release Gate for an Isolated Kubernetes Sandbox

A build passing its unit tests is not enough to authorize deployment. This pipeline checks source code, scans the exact runtime image, and creates a software bill of materials (SBOM) before automatically deploying that image to a disposable Kubernetes cluster. It needs no cloud credentials, shared cluster, or registry write access.

![Go source passes static analysis and unit tests. Trivy scans the exact image and creates an SBOM before a disposable Kubernetes deployment runs a readiness check and is removed.](docs/architecture.png)

```mermaid
flowchart LR
  S[Go source] --> A[gosec]
  A --> B[Unit tests and build]
  B --> C[Trivy scan of local image archive]
  C --> D[CycloneDX and image evidence]
  D --> K[Disposable kind cluster]
  K --> R[Rollout and HTTP readiness checks]
  R --> X[Remove the cluster]
```

## Run it

Use Docker with a local daemon, Python 3, Go 1.26.12 and Bash. The installer supports Linux x86-64 and Apple Silicon macOS; on macOS also install kind 0.32.0 separately. Expect downloads for scanners, images, the Kubernetes client and Trivy's vulnerability database.

```sh
bash scripts/install.sh
bash tests/policy.sh
bash scripts/gate.sh
```

Do not run concurrent gates from the same checkout (they share the `evidence/` directory). Rerun from a clean checkout if a local tool or cache is suspect. GitHub Actions runs the same scripts on a disposable hosted runner and keeps JSON reports for seven days. It has read-only repository permissions and no cloud or deploy credentials. Workflow and base-image references are pinned; refresh these pins deliberately.

## What counts as a pass

- gosec accepts the source; a negative test checks that it rejects a fixture with an HTTP server missing timeouts. Docker then runs the service's unit tests during the build.
- Trivy reports no HIGH/CRITICAL image findings and includes a Go-binary result. The scanner sees the exported local image, not a registry tag. The policy test simulates a finding and a scanner failure; both must prevent the downstream sandbox script from running.
- A nonempty CycloneDX inventory is generated from the same archive. The evidence manifest ties the SAST report, scan report and SBOM to the image configuration ID using SHA-256. It is not a signed attestation or a registry manifest digest.
- The deployment becomes available and a localhost request returns `ready`. Only then does `evidence/smoke.json` record a pass; an evidence manifest alone is not a deployment result.

The demo uses a scratch runtime and a non-root user. Its Kubernetes manifest disables service-account token mounting, drops Linux capabilities and mounts the root filesystem read-only. The Service is internal. The sandbox uses an isolated temporary kubeconfig and is removed on normal exit or handled failure. If interrupted or cleanup fails, use `kind get clusters` to identify the exact generated cluster name printed in the run and remove that cluster only.

## Operational trade-offs

Vulnerability feeds evolve. A new HIGH/CRITICAL finding or a database outage can stop releases without a code change. Do not bypass the gate: review the JSON, remediate the affected component or restore scanner health and rerun. The gate checks known vulnerabilities and selected static rules, not exploitability, all runtime configuration, or overall application safety. The runtime image scan does not cover the builder image. Real promotion would add signed provenance, registry digest verification, and a human approval gate; this project implements none of those production changes.

**Measure:** count blocked regressions, false blocks (classified after triage), image-to-report mismatches and time from build start to a ready sandbox. Initial acceptance: both simulated scan failures block deployment, a clean candidate produces all reports, and one application replica passes smoke. No production performance or savings are claimed.

**Interview angle:** Explain why a passing SAST run and an SBOM are different signals; how you ensure the tested image is the one deployed; and what you do when scanner availability competes with release speed. This project focuses on the build-to-deploy gate, distinct from the earlier AI model supply-chain and Terraform policy projects.

References: [gosec](https://github.com/securego/gosec), [Trivy Image CLI](https://trivy.dev/docs/latest/references/configuration/cli/trivy_image/), [kind quick start](https://kind.sigs.k8s.io/docs/user/quick-start/), and [GitHub Actions security hardening](https://docs.github.com/en/actions/security-for-github-actions/security-guides/security-hardening-for-github-actions).
