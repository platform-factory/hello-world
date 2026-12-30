# Working on hello-world

Read [README.md](README.md) and [workload.yaml](workload.yaml). Run `bash tests/check.sh` from the repository root. Report any checks that could not run.

Keep one deployable workload in this repository. Use `orders` as its namespace. Domain ownership changes go through `platform-domains`. This service's own entry, with its environments, is `orders/hello-world.yaml` in `platform-apps`. Propose a pull request for release changes, keep credentials out of Git and leave the cluster and cloud accounts untouched.
