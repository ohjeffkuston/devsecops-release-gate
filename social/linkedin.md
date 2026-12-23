Imagine the unit tests pass, the deployment starts, and only then does someone ask which image was scanned.

For a platform team, that gap makes a “green” release hard to audit. A source scan, an image scan, and an SBOM each answer a different question.

I built a DevSecOps release gate that keeps those checks together before a disposable Kubernetes deployment:

• Runs Go static analysis and unit tests.
• Scans the exact exported image for high and critical findings.
• Generates a CycloneDX SBOM from the same archive.
• Stops if the scanner finds a problem or can't complete.
• Verifies readiness in a temporary cluster, then removes it.

The useful change is that you can explain why a build was allowed to run and point to the evidence for that exact image. The local test passed; no production infrastructure was touched.

Where does your release process link its scan results to the artifact that actually deploys?

Project: https://github.com/ohjeffkuston/devsecops-release-gate
