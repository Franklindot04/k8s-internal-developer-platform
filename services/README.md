# Services

Each service is described by a developer-owned `PlatformService` file at `services/<service>/service.yaml`, where `<service>` matches `metadata.name`.

`platformctl service generate services/<service>/service.yaml` writes exactly two platform-owned artifacts:

```text
services/<service>/generated/values.yaml
services/<service>/generated/application.yaml
```

Generated files carry a platform ownership banner and must not be edited by hand. Change `service.yaml` and run `platformctl service generate` again, then use `platformctl service verify` to confirm the generated pair is current. Run both commands from the repository root.

See the [self-service contract](../docs/self-service-contract.md) for the full `PlatformService` contract, generation rules, and verification behavior.
