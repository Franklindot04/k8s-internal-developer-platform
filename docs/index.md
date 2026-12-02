---
template: landing.html
hide:
  - toc
---

# Kubernetes Internal Developer Platform

A local-first Kubernetes Internal Developer Platform reference implementation for demonstrating practical platform engineering. Kind provides the local Kubernetes cluster, Argo CD reconciles platform bootstrap state and the golden-path demo workload from Git, Helm defines the reusable application packaging contract, `platformctl` validates `PlatformService` intent and generates deterministic Helm values and an Argo CD Application, and GitHub Actions validates repository changes before merge.

Stages 1 through 6D form the completed local-first reference-platform core, including live-proven trusted publication of the representative fixture by immutable digest. Stage 6E, provenance and attestation, is not started. Stages 7 to 12 are optional future expansion. Registering generated Applications with Argo CD is not automatic.

Start with the [platform walkthrough](runbooks/platform-walkthrough.md), the [platform architecture overview](architecture/platform-overview.md) or the [implementation roadmap](roadmap/implementation-roadmap.md).
