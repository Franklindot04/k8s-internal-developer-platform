# Kubernetes Internal Developer Platform

This is a local-first Kubernetes Internal Developer Platform reference implementation for demonstrating practical platform engineering. The completed core makes local platform validation, GitOps delivery, reusable workload packaging, self-service artifact generation, CI governance, and trusted image publication reviewable and repeatable.

The core platform can be demonstrated on a workstation without mandatory cloud infrastructure. Kind provides the local Kubernetes cluster, Argo CD reconciles platform bootstrap state and the golden-path demo workload from Git, Helm defines the reusable application packaging contract, and GitHub Actions validates repository changes before merge.

## Stage Status

Stages 1 through 6D form the completed local-first reference-platform core. Later stages describe useful platform growth, but they are not completion blockers for reviewing the current repository.

| Stage | Scope | Status |
| --- | --- | --- |
| 1 | Recovery and Engineering Baseline | Complete |
| 2 | Reproducible Local Kubernetes Platform | Complete |
| 3 | GitOps Control Plane | Complete |
| 4 | Production-Quality Golden-Path Helm Chart | Complete |
| 5 | Functional Developer Self-Service Generator | Complete |
| 6A to 6D | Supply-chain architecture, representative build fixture, untrusted PR verification, and trusted OCI publication with immutable digest | Complete; Stage 6D is live-proven for the representative fixture |
| 6E | Provenance / Attestation | Not started |
| 7 to 12 | Kubernetes security and policy enforcement, observability, environment promotion, end-to-end golden path, SRE maturity, and release hardening | Optional future expansion |

See the [implementation roadmap](roadmap/implementation-roadmap.md) for the full stage history and definitions of done.

## How It Fits Together

A developer describes a service as `PlatformService` intent. `platformctl` validates that intent and generates deterministic golden-path Helm values and an Argo CD Application. Argo CD reconciles the golden-path chart into the local Kind cluster. The image reference in `PlatformService` is a repository plus an immutable digest, which comes from the trusted publication path rather than a tag.

```mermaid
flowchart LR
    intent["Developer intent<br/>services/&lt;service&gt;/service.yaml"] --> ps["PlatformService contract"]
    ps --> ctl["platformctl validate / generate"]
    ctl --> values["generated/values.yaml"]
    ctl --> app["generated/application.yaml<br/>Argo CD Application"]
    values --> argocd["Argo CD"]
    app --> argocd
    chart["Golden-path Helm chart"] --> argocd
    argocd --> kind["Kind cluster"]

    pr["Pull request<br/>build, test, SBOM, vulnerability evidence"] --> trusted["Trusted publication on protected main"]
    trusted --> digest["Authoritative image digest"]
    digest --> ps
```

Generated Applications are GitOps-ready artifacts. Registering them with Argo CD is not automatic; see the [self-service contract](self-service-contract.md) for the current boundary.

## Delivery Evidence

Trusted publication is live-proven by the successful protected-main [workflow run 32476158117](https://github.com/Franklindot04/k8s-internal-developer-platform/actions/runs/32476158117), attempt `1`. The candidate, post-push scan, and authoritative digests are equal, and the Stage 5 handoff reference is:

```text
ghcr.io/franklindot04/k8s-internal-developer-platform/supply-chain-fixture@sha256:11b7fc3a664eec61aa5833389deeba0e3f99f7ecbdeaa4aa817199bfc50f2b4a
```

The [software supply-chain architecture](supply-chain-architecture.md) and the [trusted publication runbook](runbooks/trusted-publication.md) record the full evidence.

## Where To Start

- [Platform walkthrough](runbooks/platform-walkthrough.md): a compact reviewer path through the implemented core using existing repository commands.
- [Platform architecture overview](architecture/platform-overview.md): target architecture and current repository state.
- [Source repository](https://github.com/Franklindot04/k8s-internal-developer-platform)
