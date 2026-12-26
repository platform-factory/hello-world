# hello-world

A platform-owned .NET 10 smoke test in the `orders` namespace. This fixture has no domain data permissions and does not establish independent team approval. `GET /` returns `Hello, World!` as plain text. `GET /healthz` returns `Healthy` when the application is serving requests.

## Run locally

With the .NET 10 SDK, run `dotnet run --project src/Api.csproj -- --urls http://127.0.0.1:8080`. Check both endpoints from a second terminal.

```sh
curl -fsS http://127.0.0.1:8080/
curl -fsS http://127.0.0.1:8080/healthz
```

## Build

The [publication workflow](.github/workflows/publish.yml) builds this repository's [Dockerfile](Dockerfile) on every push to `main`, except changes under `k8s/`. [workload.yaml](workload.yaml) records the language and version.

## Verify the container

Run `bash tests/check.sh` with Docker, kubectl and curl installed. The check renders each overlay, builds a non-root Ubuntu chiseled image and exercises both endpoints locally. On main, the separate [publication workflow](.github/workflows/publish.yml) verifies and scans the container before using a short-lived credential to publish it to Artifact Registry. It then releases the image to dev.

## Prepare a release

The instrumented build adds an `X-Hello-Release` response header. Set `PF_TELEMETRY=enabled` in an approved overlay to send metrics, logs and greeting traces to the private OpenTelemetry Collector. Health probes are excluded from tracing. The default local configuration has no exporter. `enabled` retains the development-only cleartext diagnostic path. For the protected Collector, use `PF_TELEMETRY=mtls` with the approved workload-only `hello-world-otlp` mount at `/var/run/pf-otlp`. The client requires a short-lived certificate (`tls.crt`), its private key (`tls.key`) and the dedicated Collector issuer (`ca.crt`). Rotate the mount through the authorized secret path and restart before expiry. The client trusts that issuer and the fixed service hostname. Online revocation checks are disabled for these private short-lived certificates. Reissue and replace the affected trust chain immediately if compromised. No backend credential belongs in this repository.

The folders under `k8s/` are the only record of what runs where. Each environment's Argo CD (the tool that keeps a cluster matching Git) watches its own folder on `main`.

| Environment | How a release happens |
| --- | --- |
| [dev](k8s/dev/) | Merge to `main`. The publication workflow commits the new tag to `k8s/dev`. |
| [staging](k8s/staging/) | Run `bash release.sh staging` and open a pull request. It copies the tag in dev. |
| [production](k8s/prod/) | Run `bash release.sh prod` and open a pull request. It copies the tag in staging. A second person approves it, once [that rule](#approve-production-releases) is switched on. |

A tag such as `a1b2c3d4e5f6-20260101T090000Z` is the first 12 characters of the source commit and the UTC build time. To roll back, revert the commit that changed the tag, or pass the earlier tag: `bash release.sh staging TAG`. In dev, the next merge replaces it.

A change in [k8s/base](k8s/base/) reaches every active environment as soon as it merges, with no new image. Review it as a production change.

### Approve production releases

**This rule is switched off. Until it is on, anyone who can merge here can release to production alone.**

[production-approval.json](.github/rulesets/production-approval.json) is a GitHub ruleset. Once active, a pull request needs one approval from the `production-approvers` team if it changes any of these:

- `k8s/prod`, which chooses what production runs
- `k8s/base`, which reaches production without a new tag
- `.github` or `release.sh`, because the release workflow runs them with a key that can push to `main`

GitHub never counts an author's approval of their own pull request, so the team needs at least two people. Other changes merge as before.

An organization owner creates the team and the rule once. The team needs write access for its approvals to count. Creating a team needs one extra permission: `gh auth refresh -s admin:org`.

```sh
gh api orgs/platform-factory/teams -f name=production-approvers -f privacy=closed
gh api -X PUT orgs/platform-factory/teams/production-approvers/repos/platform-factory/hello-world -f permission=push
id=$(gh api orgs/platform-factory/teams/production-approvers --jq .id)
jq --argjson id "$id" '.rules[].parameters.required_reviewers[].reviewer.id = $id' \
  .github/rulesets/production-approval.json |
  gh api repos/platform-factory/hello-world/rulesets --input -
```

To switch it on, add the approvers to the team, then set `production-approval` to **Active** under **Settings > Rules > Rulesets**. An owner can still change the rule or the team, so this guards against mistakes, not against an owner.

### One-time setup for the release commit

`main` accepts pull requests only, so the workflow needs its own way in. An organization owner first enables deploy keys under **Settings > Member privileges**, because GitHub turns them off for new organizations. Then add a deploy key with write access to this repository, create a GitHub environment named `dev-release` that only the `main` branch can use, and save the private half there as the secret `DEV_RELEASE_KEY`. Do not keep a copy as a repository secret: any branch could read it. Last, add deploy keys to the bypass list of the `main-protection` ruleset. GitHub cannot limit that key to `k8s/dev`, so keep it in this environment only.

See [resource requests](resources/README.md) for data access. Public routing belongs in `edge-config`.

## Verify a published build

A successful main publication now requires a signed GitHub provenance bundle for the registry manifest. Follow the [digest verification steps](https://github.com/platform-factory/platform-workflows/blob/9842e5124f05420d8d11ca4f0c5fc29efbc767f4/README.md#verify-provenance-before-a-release) with the approved build commit and caller pin. Check that the scan evidence belongs to that same run.
