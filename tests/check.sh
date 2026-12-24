#!/usr/bin/env bash
set -euo pipefail

for target in dev staging prod; do
  manifest=$(kubectl kustomize "k8s/$target")
  if ! grep -q '^  replicas: 0$' <<< "$manifest"; then
    image=$(awk 'NF >= 2 && $(NF-1) == "image:" { print $NF }' <<< "$manifest")
    if [[ ! "$image" =~ ^us-central1-docker\.pkg\.dev/[a-z0-9-]+/workloads/hello-world:[0-9a-f]{12}-[0-9]{8}T[0-9]{6}Z$ ]]; then
      echo "k8s/$target needs a published release tag, got $image" >&2
      exit 1
    fi
  fi
done

image=$(docker build --quiet .)
container=$(docker run --detach --read-only --publish 127.0.0.1::8080 "$image")
trap 'docker rm --force "$container" >/dev/null' EXIT
address=$(docker port "$container" 8080/tcp)
health=$(curl -fsS --retry 12 --retry-all-errors --retry-delay 1 --max-time 5 "http://$address/healthz")
test "$health" = Healthy
greeting=$(curl -fsS "http://$address/")
test "$greeting" = 'Hello, World!'
