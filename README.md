# hello-world

This repository holds a platform-owned Python smoke test that runs in the `orders` namespace. The fixture has no domain data permissions and doesn't establish independent team approval.

The service has two endpoints:

- `GET /` returns `Hello, World!` as plain text.
- `GET /healthz` returns `Healthy` when the application is serving requests.

For data access, see [Optional resource requests](resources/README.md). Public routing belongs in `edge-config`.

## Run the service locally

To run the service, you need Python 3.12. Do the following:

1. Install the libraries:

   ```bash
   python3.12 -m venv .venv
   .venv/bin/pip install --require-hashes -r requirements.txt
   ```

2. Start the service:

   ```bash
   .venv/bin/python -m uvicorn main:app --app-dir src --port 8080
   ```

3. In a second terminal, check both endpoints:

   ```bash
   curl -fsS http://127.0.0.1:8080/
   curl -fsS http://127.0.0.1:8080/healthz
   ```

## Image builds

The [publication workflow](.github/workflows/publish.yml) builds this repository's [`Dockerfile`](Dockerfile) on every push to `main`, except for changes under `k8s/`. The [`workload.yaml`](workload.yaml) file records the language and version.

The [image access files in `platform-access`](https://github.com/platform-factory/platform-access/tree/main/images) list which commit of the shared publish workflow can upload these images, and which clusters can download them.

## Update the libraries

The [`requirements.in`](requirements.in) file names the two libraries that the service uses. The [`requirements.txt`](requirements.txt) file lists the exact version and checksum of those two and of everything they need. To move to newer versions, run the following command with Python 3.12, and then open a pull request:

```bash
.venv/bin/pip install pip-tools
.venv/bin/pip-compile --generate-hashes --strip-extras --upgrade requirements.in
```

## Verify the container

With Docker, Helm, and curl installed, run the check:

```bash
bash tests/check.sh
```

The check does the following:

- Renders each environment.
- Lists the settings that differ between environments.
- Builds an image on Ubuntu's slim Python image, which runs without root permissions.
- Exercises both endpoints locally.

On `main`, the separate publication workflow verifies and scans the container before it uses a short-lived credential to publish the container to Artifact Registry. The workflow then releases the image to dev.

## Prepare a release

The [service's file in `platform-apps`](https://github.com/platform-factory/platform-apps/blob/main/orders/hello-world.yaml) lists the service's workloads and the path that its releases take, such as dev, then staging, then production. This service has one workload, `hello-world`. Each environment has a folder under `k8s/`, and that folder has one folder for each workload. Argo CD is the tool that keeps a cluster matching Git. Each environment's Argo CD watches its own folders on `main`.

Every environment uses the `workload` chart from [`platform-blueprints`](https://github.com/platform-factory/platform-blueprints). A chart is a versioned template that turns a short list of settings into Kubernetes YAML. Each workload's folder holds two files:

- `values.yaml` has every setting that the environment runs with, including the image's tag and digest.
- `Chart.yaml` names the chart version.

The folders share nothing, so a change to one environment can't reach another. On each pull request, the check lists what differs between dev and staging, and between staging and production.

The following table describes how a release reaches each environment:

| Environment | How a release happens |
| --- | --- |
| [dev](k8s/dev/hello-world/) | Merge to `main`. The publication workflow commits the new tag and digest to `k8s/dev/hello-world/values.yaml`. |
| [staging](k8s/staging/hello-world/) | Copy the `tag:` and `digest:` lines from the dev `values.yaml` file to the staging one, and open a pull request. |
| [production](k8s/prod/hello-world/) | Copy the `tag:` and `digest:` lines from the staging `values.yaml` file to the production one, and open a pull request. After the [production approval rule](#approve-production-releases) is turned on, a second person approves the pull request. |

A tag such as `a1b2c3d4e5f6-20260101T090000Z` is the first 12 characters of the source commit and the UTC build time. The digest is `sha256:` and 64 characters, and it identifies one exact image. The check refuses anything else.

The cluster pulls the image by its digest, so a different image behind the same tag can't start. The tag tells people which release is running. Nothing checks that the two lines name the same image, so always copy them together.

To roll back, open a pull request that reverts the commit that changed the two lines, or that puts the earlier tag and digest back. In dev, the next merge replaces both again.

### Move to a newer chart

A chart change that alters the pod restarts the service, with no new image. To move to a newer chart, do the following:

1. In `k8s/dev/hello-world/Chart.yaml`, change both version numbers.
2. After dev runs well, make the same change in staging.
3. Make the same change in production.

### Approve production releases

> **Warning:** This rule is turned off. Until it's on, anyone who can merge in this repository can release to production alone.

The [`production-approval.json`](.github/rulesets/production-approval.json) file is a GitHub ruleset. When the ruleset is active, a pull request needs one approval from the `production-approvers` team if it changes either of the following:

- `k8s/prod`, which chooses what production runs
- `.github`, because the release workflow runs with a key that can push to `main`

GitHub never counts an author's approval of their own pull request, so the team needs at least two people. Other changes merge as before.

An organization owner creates the team and the rule once:

1. Get the extra permission that you need to create a team:

   ```bash
   gh auth refresh -s admin:org
   ```

2. Create the team, give it write access, and create the rule. Without write access, the team's approvals don't count.

   ```bash
   gh api orgs/platform-factory/teams -f name=production-approvers -f privacy=closed
   gh api -X PUT orgs/platform-factory/teams/production-approvers/repos/platform-factory/hello-world -f permission=push
   id=$(gh api orgs/platform-factory/teams/production-approvers --jq .id)
   jq --argjson id "$id" '.rules[].parameters.required_reviewers[].reviewer.id = $id' \
     .github/rulesets/production-approval.json |
     gh api repos/platform-factory/hello-world/rulesets --input -
   ```

To turn on the rule, do the following:

1. Add the approvers to the team.
2. Under **Settings > Rules > Rulesets**, set `production-approval` to **Active**.

An owner can still change the rule or the team, so this rule guards against mistakes, not against an owner.

### Set up the release key

`main` accepts only pull requests, so the workflow needs its own way to commit a release. GitHub turns off deploy keys for new organizations, so an organization owner must turn them on first. Do this setup once:

1. As an organization owner, go to **Settings > Member privileges**, and then turn on deploy keys.
2. Add a deploy key with write access to this repository.
3. Create a GitHub environment named `dev-release` that only the `main` branch can use.
4. Save the private half of the key in that environment as the secret `DEV_RELEASE_KEY`.

   > **Warning:** Don't keep a copy of the key as a repository secret, because any branch could read it. GitHub can't limit the key to `k8s/dev`, so keep it only in the `dev-release` environment.

5. Add deploy keys to the bypass list of the `main-protection` ruleset.

## Verify a published build

A successful publication from `main` requires a signed GitHub provenance bundle for the registry manifest. To verify a build, do the following:

1. Follow the [digest verification steps](https://github.com/platform-factory/platform-workflows/blob/295b27135058a35719bf4462e1888a2bb742d7d7/README.md#verify-provenance-before-a-release) with the approved build commit and caller pin.
2. Check that the scan evidence belongs to that same run.
