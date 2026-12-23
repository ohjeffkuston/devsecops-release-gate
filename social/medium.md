# A Fail-Closed DevSecOps Release Gate for Kubernetes

![Go source passes static analysis and unit tests. Trivy scans the exact image and creates an SBOM before a disposable Kubernetes deployment runs a readiness check and is removed.](../docs/architecture.png)

A passing test suite tells you the code behaved as expected. It doesn't tell you which components are in the image, whether they have known vulnerabilities, or whether the image in the deployment is the one you reviewed.

## Separate the checks

I built a release gate for a small Go service. gosec examines the source, the image build runs the unit tests, and Trivy scans the exported runtime image for high and critical vulnerabilities. A second Trivy command generates the CycloneDX inventory from the same image archive. A clean scan and a valid SBOM answer different questions, so the pipeline preserves both reports.

The evidence manifest records the local image configuration ID and checksums of the reports. The pipeline checks the local image ID again before importing it into Kubernetes. This links the reports to a local build; it is not a registry digest or a signed attestation.

## Deploy and prove readiness

A passing candidate goes into a new kind cluster with an isolated kubeconfig. The container runs as non-root with a read-only filesystem and no mounted service-account token. The workflow waits for the rollout, checks the readiness endpoint over loopback, and deletes the temporary cluster. It does not need AWS credentials or production access.

In the local trial, gosec found no issues in the candidate and caught a fixture whose HTTP server lacked timeouts. Simulated image findings and a scanner outage both stopped deployment. Trivy detected the Go binary and reported no high or critical findings. The SBOM listed three components. With warm caches, the full gated run took about 34 seconds. That is one lab run, not a production performance claim.

## What I'd add before promotion

A scanner outage can block a legitimate release, and databases can change between identical builds. I'd track false blocks and time to a ready sandbox, keep a visible triage path, and require signed provenance and a reviewed registry digest before promoting to a shared environment. I would also scan the builder separately. A successful scan isn't proof that the application is secure.

In an interview, I'd use this project to explain why a vulnerable build and an unavailable scanner both stop promotion, and how to show exactly which artifact a report covers.

[Public GitHub repository](https://github.com/ohjeffkuston/devsecops-release-gate)
