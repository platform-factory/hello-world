# Work on hello-world

When you work in this repository, do the following:

1. Read [`README.md`](README.md) and [`workload.yaml`](workload.yaml).
2. From the repository root, run `bash tests/check.sh`.
3. Report any checks that couldn't run.

Follow these rules:

- Keep one service in this repository. It has one workload, `hello-world`.
- Use `orders` as its namespace.
- Make domain ownership changes through `platform-domains`. This service's own entry, with its path and workload, is `orders/hello-world.yaml` in `platform-apps`.
- For release changes, propose a pull request.
- Keep credentials out of Git.
- Leave the cluster and cloud accounts untouched.
