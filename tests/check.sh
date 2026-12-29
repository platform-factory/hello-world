#!/usr/bin/env bash
set -euo pipefail

releases=https://github.com/platform-factory/platform-blueprints/releases/download

for target in dev staging prod; do
  if [[ -f "k8s/$target/Chart.yaml" ]]; then
    # Argo CD would also run a chart or template committed here, wherever it came from.
    if [[ "$(git ls-files "k8s/$target")" != "k8s/$target/Chart.yaml"$'\n'"k8s/$target/values.yaml" ]]; then
      echo "k8s/$target must hold only Chart.yaml and values.yaml in Git" >&2
      exit 1
    fi
    # Helm ignores any other top-level setting without a warning.
    if ! grep -q '^workload:$' "k8s/$target/values.yaml" ||
      grep -qvE '^(workload:$| |#|$)' "k8s/$target/values.yaml"; then
      echo "k8s/$target/values.yaml: start with 'workload:' at the left margin and put every setting under it" >&2
      exit 1
    fi
    # Helm prints one line per chart: name, version, address, and "ok" once it is downloaded.
    chart=$(helm dependency list "k8s/$target" --max-col-width 0 | awk 'NR > 1 && NF')
    read -r name version address status <<< "$chart"
    if [[ "$chart" == *$'\n'* || "$name" != workload || "$address" != "$releases/workload-$version" ]]; then
      echo "k8s/$target/Chart.yaml must use only the workload chart, from $releases/workload-VERSION" >&2
      exit 1
    fi
    # Helm would render an old download without a warning, so replace it.
    if [[ "$status" != ok ]]; then helm dependency update "k8s/$target"; fi
    manifest=$(helm template hello-world "k8s/$target" --namespace orders)
  else
    manifest=$(kubectl kustomize "k8s/$target")
  fi
  if ! grep -q '^  replicas: 0$' <<< "$manifest"; then
    image=$(awk 'NF >= 2 && $(NF-1) == "image:" { print $NF }' <<< "$manifest")
    if [[ ! "$image" =~ ^us-central1-docker\.pkg\.dev/[a-z0-9-]+/workloads/hello-world:[0-9a-f]{12}-[0-9]{8}T[0-9]{6}Z$ ]]; then
      echo "k8s/$target needs a published release tag, got $image" >&2
      exit 1
    fi
  fi
done

# For the reviewer to read. A difference is not a failure.
show_differences() {
  if [[ ! -f "k8s/$1/Chart.yaml" || ! -f "k8s/$2/Chart.yaml" ]]; then
    echo "$1 and $2 are not compared until both use the chart"
    return
  fi
  for file in Chart.yaml values.yaml; do
    echo "Differences between $1 and $2 in $file:"
    # diff returns 1 for a difference and 2 for an error.
    diff "k8s/$1/$file" "k8s/$2/$file" || [[ $? -eq 1 ]]
  done
}
show_differences dev staging
show_differences staging prod

image=$(docker build --quiet .)
container=$(docker run --detach --read-only --publish 127.0.0.1::8080 "$image")
trap 'docker rm --force "$container" >/dev/null' EXIT
address=$(docker port "$container" 8080/tcp)
health=$(curl -fsS --retry 12 --retry-all-errors --retry-delay 1 --max-time 5 "http://$address/healthz")
test "$health" = Healthy
greeting=$(curl -fsS "http://$address/")
test "$greeting" = 'Hello, World!'
