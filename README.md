# hello-world

A platform-owned .NET 10 smoke test in the `orders` namespace. This fixture has no domain data permissions and does not establish independent team approval. `GET /` returns `Hello, World!` as plain text. `GET /healthz` returns `Healthy` when the application is serving requests.

## Run locally

With the .NET 10 SDK, run `dotnet run --project src/Api.csproj -- --urls http://127.0.0.1:8080`. Check both endpoints from a second terminal.

```sh
curl -fsS http://127.0.0.1:8080/
curl -fsS http://127.0.0.1:8080/healthz
```

## Managed build

The root [workload.yaml](workload.yaml) selects the central .NET "10" HTTP recipe.
Keep local Docker builds for testing. Managed releases require the approved, pinned
central workflow, its own Dockerfile and signed evidence for the exact source and image.
The preview publisher remains in place during migration. Its earlier deployments have
no retroactive approval.

For the private Team candidate use the [managed caller example](docs/publish-managed.yml.example).
Supply the reviewed owner and full workflow commit. The platform operator selects
the signing provider and pins its verification key. The existing live preview
uses a separate native attestation workflow.

## Verify the container

Run `bash tests/check.sh` with Docker, kubectl and curl installed. The check renders each overlay, builds a non-root Ubuntu chiseled image and exercises both endpoints locally. On main, the separate [publication workflow](.github/workflows/publish.yml) verifies and scans the container before using a short-lived credential to publish it to Artifact Registry. The release overlay and cluster approval remain separate changes.

## Prepare a release

The instrumented build adds an `X-Hello-Release` response header. Set `PF_TELEMETRY=enabled` in an approved overlay to send metrics, logs and greeting traces to the private OpenTelemetry Collector. Health probes are excluded from tracing. The default local configuration has no exporter. `enabled` retains the development-only cleartext diagnostic path. For the protected Collector, use `PF_TELEMETRY=mtls` with the approved workload-only `hello-world-otlp` mount at `/var/run/pf-otlp`. The client requires a short-lived certificate (`tls.crt`), its private key (`tls.key`) and the dedicated Collector issuer (`ca.crt`). Rotate the mount through the authorized secret path and restart before expiry. The client trusts that issuer and the fixed service hostname. Online revocation checks are disabled for these private short-lived certificates. Reissue and replace the affected trust chain immediately if compromised. No backend credential belongs in this repository.

The starter uses zero replicas. This repository already has candidate overlays for [development](k8s/dev/) and [staging](k8s/staging/). The [production overlay](k8s/prod/) remains inactive. A commit to an overlay does not by itself deploy the image.

1. Find the target environment in [the fleet release list](https://github.com/platform-factory/platform-config/tree/main/fleet). Read its `revision` and `image` fields.
2. At that revision, run `kubectl kustomize k8s/dev` or `kubectl kustomize k8s/staging`. Compare the full digest with the release list. Review shared base changes along with the overlay.
3. To promote, use the same digest in the destination overlay. Its Git revision can differ. Update that environment’s selection in a separate change. Confirm the running image ID as well as both HTTP responses.

The [development rollback](https://github.com/platform-factory/platform-config/pull/66) restored the earlier revision and digest together. The greeting lost its release header. A [later release](https://github.com/platform-factory/platform-config/pull/67) selected the instrumented build again. The [release walkthrough](https://github.com/platform-factory/platform-factory/blob/main/docs/design/workload-delivery.md) shows how to compare the two environments.

See [resource requests](resources/README.md) for data access. Public routing belongs in `edge-config`.

## Verify a published build

A successful main publication now requires a signed GitHub provenance bundle for the registry manifest. Follow the [digest verification steps](https://github.com/platform-factory/platform-workflows/blob/56ae51986b7e42a4d40db70bdabcb07be4a19f5f/README.md#verify-provenance-before-a-release) with the approved build commit and caller pin. Check that the scan evidence belongs to that same run. Keep release decisions separate. Existing images are unchanged.

For a managed migration, use the [inactive caller example](docs/publish-managed.yml.example).
Replace the synthetic pin with the reviewed workflow commit and verify its matching
federation condition before opening publication. Freeze publication during cutover.
The existing preview caller stays selected until that separate approval.
