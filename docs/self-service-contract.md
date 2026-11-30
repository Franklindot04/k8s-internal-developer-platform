# Developer Self-Service Contract

Stage 5 introduces a developer-owned service intent contract for the Kubernetes Internal Developer Platform. The contract is now validated and can be compiled into deterministic Stage 4-compatible Helm values and a deterministic Argo CD Application. Stage 5D adds controlled repository generation and read-only drift verification for those artifacts. GitOps registration and any future portal or API remain later work.

## Purpose

The self-service flow is:

```text
developer intent
-> strict versioned validation
-> deterministic generated configuration
-> Stage 4 golden-path Helm chart
-> GitOps-ready desired state
-> Argo CD lifecycle
```

Stage 5A implemented the versioned contract and validation foundation. Stage 5B added deterministic read-only planning from `PlatformService` intent to golden-path Helm values. Stage 5C added deterministic read-only planning for the matching GitOps Application. Stage 5D adds safe local writes for the generated values/Application pair and a read-only verifier. It does not stage Git changes, commit, push, open pull requests, register Applications with Argo CD, create Kubernetes workloads, add application source code, or implement app-of-apps/ApplicationSet discovery.

## Developer Persona

The normal developer is onboarding an ordinary HTTP service. They should provide service identity, ownership, image digest, runtime port, health path, resource intent, availability intent, non-secret configuration, and existing Secret references when needed.

They should not need to understand Deployment selectors, PodDisruptionBudget syntax, security contexts, Argo CD internals, Helm templates, or Kubernetes API versions.

## Source Of Truth

The handwritten source of truth is a service specification file using:

```yaml
apiVersion: idp/v1alpha1
kind: PlatformService
```

Generated files are derived from this contract. Helm values and Argo CD Application files must not become competing sources of truth.

## Contract Identity

`apiVersion: idp/v1alpha1` identifies a repository-owned file contract. It is not a Kubernetes CRD API group.

`kind: PlatformService` intentionally avoids `kind: Service` because this file is not a Kubernetes core Service object.

## Required Shape

```yaml
apiVersion: idp/v1alpha1
kind: PlatformService
metadata:
  name: inventory-api
  owner: platform-team
spec:
  image:
    repository: registry.test/platform/inventory-api
    digest: sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
  runtime:
    port: 8080
    healthPath: /healthz
  resources:
    profile: small
  availability:
    profile: single
```

Unknown fields are rejected. This keeps v1alpha1 explicit and prevents accidental raw Kubernetes, Helm, or GitOps passthrough.

## Metadata

Required fields:

- `metadata.name`: lowercase DNS-safe service slug, maximum 48 characters.
- `metadata.owner`: team or owner slug.

Optional field:

- `metadata.description`: short service description.

Names of platform-owned Argo CD Applications in the `argocd` namespace are reserved: `platform-bootstrap` and `golden-path-demo`. Validation rejects a `metadata.name` that matches either, because the generated Application uses `metadata.name` and would collide with the platform-owned Application. A unit test keeps the reserved list equal to the `metadata.name` values in `infra/gitops/argocd/application.yaml` and `infra/gitops/golden-path/application.yaml`.

The contract does not require personal email addresses, cost centers, service-catalog IDs, or speculative enterprise metadata.

## Image

Required fields:

- `spec.image.repository`
- `spec.image.digest`

The digest is mandatory and must be a lowercase SHA-256 digest:

```text
sha256:<64 lowercase hexadecimal characters>
```

The repository field identifies only the image repository. It must not include a URL scheme, embedded digest, embedded tag, whitespace, empty path segment, or trailing slash. Registry hosts may include a port.

Tag-only images are not accepted in v1alpha1. `latest` is not accepted. Stage 6 may later automate image production and digest updates, but Stage 5A keeps the service contract immutable.

## Runtime

Required fields:

- `spec.runtime.port`: application container port from `1024` through `65535`.
- `spec.runtime.healthPath`: absolute HTTP path beginning with `/`.

The health path must be a path only, not a URL, host, command, or probe script.

## Resources

Required field:

- `spec.resources.profile`

Allowed profiles:

- `small`
- `medium`
- `large`

Concrete CPU and memory mappings are platform-owned profile policy, not developer-authored raw resources.

Current demo/default operating profiles:

| Profile | CPU request | Memory request | CPU limit | Memory limit |
| --- | ---: | ---: | ---: | ---: |
| `small` | `50m` | `64Mi` | `250m` | `128Mi` |
| `medium` | `100m` | `128Mi` | `500m` | `256Mi` |
| `large` | `250m` | `256Mi` | `1000m` | `512Mi` |

These values are intentionally realistic for local Kind validation and ordinary demo workloads. They are not universal production sizing recommendations. Later contract versions may evolve profile semantics through controlled compatibility changes.

## Availability

Required field:

- `spec.availability.profile`

Allowed profiles:

- `single`
- `standard`

`single` maps to one replica, PDB disabled, and HPA disabled.

`standard` maps to two replicas, PDB enabled with `minAvailable: 1`, and HPA disabled.

Autoscaling is not exposed in v1alpha1 because the current platform does not install Metrics Server and does not prove HPA operation end to end.

## Configuration

Optional field:

```yaml
spec:
  config:
    LOG_LEVEL: info
```

Configuration is for non-secret string values only. Keys must be uppercase environment-style identifiers. The `PLATFORM_` prefix is reserved for platform-owned configuration.

Nested YAML, arbitrary templates, and executable expressions are not supported.

## Secret References

Optional field:

```yaml
spec:
  secrets:
    envFrom:
      - application-runtime
```

v1alpha1 exposes only references to existing Kubernetes Secrets through the narrow `envFrom` model supported by the Stage 4 chart. Raw secret values are forbidden. The contract must never contain credential values, generated Secret objects, secret-bearing `.env` files, or Secret templates.

The declared `envFrom` order is preserved exactly in the generated values and the rendered container. Kubernetes gives later `envFrom` sources precedence when two Secrets define the same key, so the order is part of the service intent. Duplicate Secret references are rejected. Configuration keys are still emitted in sorted order because ConfigMap data order carries no precedence.

## Deliberately Unsupported In V1Alpha1

The following are not developer-facing fields in v1alpha1:

- external exposure
- Ingress
- raw NetworkPolicy
- autoscaling
- raw HPA settings
- raw PDB settings
- node selectors
- affinity
- tolerations
- topology spread
- ServiceAccount annotations
- imagePullSecrets
- extra volumes
- raw Helm values
- raw Kubernetes objects
- arbitrary annotations
- arbitrary labels
- arbitrary commands or args

Some of these are technically supported by the Stage 4 chart. They are not part of normal Stage 5 self-service because the platform contract should reduce cognitive load.

## YAML Safety

Validation uses safe YAML loading and rejects duplicate mapping keys, multiple YAML documents, aliases, merge keys, and unsupported custom tags. v1alpha1 avoids YAML features that make developer intent ambiguous.

## Stage 4 Relationship

Stage 4 remains the Kubernetes implementation layer. Stage 5 maps `PlatformService` intent to the existing golden-path chart values and a GitOps Application that consumes that chart. Developers do not author Deployment, Service, PodDisruptionBudget, securityContext, Helm template details, or Argo CD Application internals.

Mapped fields:

- `metadata.name` -> Stage 4 `fullnameOverride`
- `spec.image.repository` and `spec.image.digest` -> Stage 4 structured image fields
- `spec.runtime.port` -> Stage 4 `containerPort.port`
- `spec.runtime.healthPath` -> Stage 4 startup, readiness, and liveness HTTP paths
- `spec.resources.profile` -> platform-owned resource profile policy
- `spec.availability.profile` -> platform-owned replica/PDB/HPA policy
- `spec.config` -> Stage 4 non-secret ConfigMap data when present
- `spec.secrets.envFrom` -> Stage 4 existing Secret `envFrom` references

Intentionally unmapped fields:

- `metadata.owner`
- `metadata.description`

Stage 4 does not currently expose a narrow, platform-controlled metadata label interface for these fields. They remain useful source intent for later GitOps, catalog, and operational workflows.

The lower bound aligns developer intent with the current hardened golden-path runtime contract. This is a platform contract decision, not a statement that Kubernetes universally forbids lower container ports.

## Read-Only Planning

Preview deterministic values and GitOps Application output:

```bash
platformctl service plan services/<service>/service.yaml
```

`plan` validates the contract, normalizes intent, resolves platform profiles, renders deterministic Helm values, renders a deterministic Argo CD Application, and prints the future output paths:

```text
services/<service>/generated/values.yaml
services/<service>/generated/application.yaml
```

The command is read-only. It does not create `services/`, service directories, `generated/`, values files, Application files, metadata files, temporary repository files, Kubernetes resources, AppProjects, or GitOps registrations.

## Safe Repository Generation

Write the deterministic generated pair:

```bash
platformctl service generate services/<service>/service.yaml
```

The write-capable command is stricter than `plan`. The source must be a regular non-symlink file named `service.yaml`, located directly at `services/<service>/service.yaml`, and `<service>` must match `metadata.name`. The source and output paths must resolve inside the repository. Developers cannot select arbitrary output directories or filenames.

Run `platformctl service generate` and `platformctl service verify` from the repository root. Both commands treat the current working directory as the repository root: the `service.yaml` argument must resolve to `services/<service>/service.yaml` beneath it, and the generated files are written beneath it. Running them from another directory fails because the source does not resolve to that layout.

For `services/payments-api/service.yaml`, generation writes exactly:

```text
services/payments-api/generated/values.yaml
services/payments-api/generated/application.yaml
```

No third persistent generation state file is created. Stage 5D does not add `metadata.yaml`, manifests, generated READMEs, lock metadata, or generation databases.

Both generated files carry the deterministic platform ownership banner:

```text
# Generated from ../service.yaml by the platform self-service generator.
# Do not edit directly; update the PlatformService specification instead.
```

Before overwriting either artifact, the generator validates the complete pair. Existing generated artifacts must be regular files with the exact ownership marker. Unmanaged files, symlinks, directories, special files, and unexpected persistent entries under `generated/` are refused before mutation. There is no `--force` option in Stage 5D.

Repository static validation accepts both source-only services and canonical platform-owned generated pairs. It rejects partial pairs, missing source files, unowned generated artifacts, symlink or special-file hazards, and unexpected persistent entries. Static validation does not compare generated bytes with compiler output; `platformctl service verify` owns deterministic drift detection.

Generation computes both artifacts in memory before writing. It stages temporary files beside the final outputs, flushes them, replaces each artifact atomically at the file level, attempts rollback to the previous exact bytes after ordinary replacement failures, cleans temporary files, and verifies final bytes before reporting success. This protects ordinary execution failures, but it is not a single crash-atomic POSIX transaction across two independent files. If a process or host terminates between replacements, `verify` detects the resulting state.

Generation also uses a POSIX advisory lock on the service directory so simultaneous generators for the same service do not interleave writes. The lock does not create committed repository metadata.

Repeated generation is idempotent. Current owned artifacts are reported as unchanged. Owned generated drift is repaired by replacing the drifted artifact with deterministic compiler output.

Generation does not run `git add`, commit, push, open pull requests, call GitHub, call Kubernetes, call Argo CD, create AppProjects, register Applications, or trigger ApplicationSet/app-of-apps behavior.

## Drift Verification

Verify generated state without writing:

```bash
platformctl service verify services/<service>/service.yaml
```

`verify` uses the compiler output as authority, not source-file byte equality. A `PlatformService` edit that does not affect generated output does not create artificial drift. The verifier exits successfully only when both generated files are owned and byte-exact. Other states, including `missing`, `drifted`, `unowned`, and `unexpected-entry`, fail without modifying artifact bytes, directory contents, source files, ownership markers, or repository state.

## GitOps Relationship

Stage 5C derives an Argo CD Application artifact from the handwritten service contract. Stage 5D writes it locally with the matching values artifact:

```text
services/<service>/generated/values.yaml
services/<service>/generated/application.yaml
```

from the handwritten service contract.

The generated Application is a GitOps-ready artifact, not automatically discovered by an app-of-apps mechanism. Stage 5D does not register that Application with Argo CD, modify the Stage 3 bootstrap Application, create an ApplicationSet, or add app-of-apps discovery.

The generated Application uses the platform-owned `self-service` AppProject, not the Argo CD `default` project. It points to the in-repository Stage 4 chart at `platform/helm-charts/golden-path`, uses `targetRevision: main`, sets Helm `releaseName` to the service name, and references exactly one relative values file:

```text
../../../services/<service>/generated/values.yaml
```

The destination server is the in-cluster Kubernetes API and the namespace convention is `svc-<service-name>`. The CLI validates the derived namespace length against the Kubernetes 63-character object-name limit.

The `self-service` AppProject permits only the platform repository, the in-cluster destination server, and `svc-*` destination namespaces. It restricts cluster-scoped Namespace creation to names matching `svc-*`. It allows only the namespaced resource kinds rendered by the current representative Stage 5 values output and does not grant raw Secret, Ingress, HPA, NetworkPolicy, wildcard repository, wildcard cluster, `argocd`, or `kube-system` access.

Generated Argo CD Application resources are expected to reside in the Argo CD control-plane namespace because that matches the current declarative Stage 3 and Stage 4 architecture. This is an Application object location, not a workload destination. The AppProject is a workload destination and resource policy boundary; it does not make arbitrary write access to the Argo CD namespace safe. Developers are not granted direct Kubernetes writes to the Argo CD namespace, automatic Application registration, arbitrary project selection, or arbitrary namespace selection. `PlatformService` does not expose `project`, and generated Applications always reference `self-service`.

## Argo CD Value File Constraint

Application generation uses the Stage 4 chart in the same repository and a service-specific generated values file. Value file paths are validated against the Stage 4 chart and repository model, generated paths stay inside the repository, and rendered Applications use relative value-file references suitable for Argo CD.

Stage 5C distinguishes three proof levels:

- Stage 5B compiler golden-output proof for the selected `PlatformService` values fixture
- Stage 5C deterministic Application, path, and AppProject policy proof for production output shape
- Stage 5C live Argo CD reconciliation proof, through the non-required `Service GitOps` workflow, that Argo CD can resolve an existing compiler-backed Stage 5B golden values file outside the chart directory, generate manifests, complete synchronization, and apply expected desired-state resources under the `self-service` AppProject

The runtime proof uses `tools/platformctl/tests/fixtures/values/minimal-single/expected-values.yaml`, which is already byte-exactly checked against the Stage 5B values compiler from the matching `PlatformService` fixture. This keeps the live Argo proof connected to the real compiler instead of creating a separate runtime values authority.

The `Service GitOps` workflow treats Argo CD Application health as diagnostic for this slice. The acceptance gate is repository/chart/values resolution, successful sync operation, deterministic namespace creation, expected resource application, and representative live fields matching compiler-derived values. Runtime workload health remains owned by the Stage 4 workload contract and later complete developer-path proof.

The Service GitOps runtime requires the Argo CD control plane to be installed and ready, but it does not bootstrap the Stage 3 `platform-bootstrap` Application. Stage 3 bootstrap reconciliation remains its own lifecycle proof; Stage 5C keeps the self-service Application test isolated from unrelated platform desired state.

## Future Portal Compatibility

A future CLI, API, portal, or service catalog can use the same `PlatformService` contract. User interfaces should sit above the contract rather than redefining it.

## Historical Generator Relationship

The historical `feature/service-template-generator` branch informed the redesign, but it is forensic evidence only. Stage 5 does not merge, cherry-pick, copy wholesale, rewrite, or delete that branch.
