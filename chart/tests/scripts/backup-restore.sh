#!/bin/bash
set -euo pipefail
trap 'echo "❌ exit at ${0}:${LINENO}, command was: ${BASH_COMMAND}" 1>&2' ERR

KASTEN_NS="${KASTEN_NAMESPACE:?KASTEN_NAMESPACE must be set}"
APP_NS="${TEST_NAMESPACE:-kasten-bbtest}"
TEST_IMAGE="${TEST_IMAGE:-registry1.dso.mil/ironbank/big-bang/base:2.1.0}"
POLICY="bbtest-backup"
PROFILE="bbtest-location"
PROFILE_SECRET="bbtest-location-creds"
TOKEN="bbtest-$(date +%s)"
TIMEOUT_SECONDS="${TIMEOUT_SECONDS:-900}"

cleanup() {
  echo "Cleanup: removing test resources"
  kubectl delete policies.config.kio.kasten.io "${POLICY}" -n "${KASTEN_NS}" --ignore-not-found --wait=false || true
  kubectl delete profiles.config.kio.kasten.io "${PROFILE}" -n "${KASTEN_NS}" --ignore-not-found --wait=false || true
  kubectl delete secret "${PROFILE_SECRET}" -n "${KASTEN_NS}" --ignore-not-found || true
  kubectl delete namespace "${APP_NS}" --ignore-not-found --wait=false || true
}
trap cleanup EXIT

# wait_for_state <resource> <name> <namespace or ""> : waits for .status.state == Complete
wait_for_state() {
  local resource="$1" name="$2" ns="$3" state="" elapsed=0
  local nsflag=()
  [[ -n "${ns}" ]] && nsflag=(-n "${ns}")
  while true; do
    state=$(kubectl get "${resource}" "${name}" "${nsflag[@]}" -o jsonpath='{.status.state}' 2>/dev/null || true)
    echo "  ${resource}/${name}: ${state:-<none>} (${elapsed}s)"
    case "${state}" in
      Complete) return 0 ;;
      Failed|Cancelled|Skipped)
        kubectl get "${resource}" "${name}" "${nsflag[@]}" -o yaml || true
        return 1 ;;
    esac
    if (( elapsed >= TIMEOUT_SECONDS )); then
      echo "Timed out waiting for ${resource}/${name}"
      kubectl get "${resource}" "${name}" "${nsflag[@]}" -o yaml || true
      return 1
    fi
    sleep 10
    elapsed=$((elapsed + 10))
  done
}

echo "Test 1: Kasten aggregated APIs are available"
for api in apps actions repositories; do
  for attempt in $(seq 1 30); do
    status=$(kubectl get apiservice "v1alpha1.${api}.kio.kasten.io" -o jsonpath='{.status.conditions[?(@.type=="Available")].status}' 2>/dev/null || true)
    [[ "${status}" == "True" ]] && break
    echo "  v1alpha1.${api}.kio.kasten.io Available=${status:-unknown}, retrying (${attempt}/30)"
    sleep 10
  done
  if [[ "${status}" != "True" ]]; then
    kubectl get apiservice "v1alpha1.${api}.kio.kasten.io" -o yaml || true
    echo "❌ APIService v1alpha1.${api}.kio.kasten.io is not available"
    exit 1
  fi
done
echo "✅ Test 1 passed"

echo "Test 2: Kasten Deployments are available and the dashboard (login page) responds"
kubectl wait deployment --all -n "${KASTEN_NS}" --for=condition=Available --timeout=600s
code=$(curl -sL -o /dev/null -w '%{http_code}' --retry 10 --retry-delay 6 --retry-all-errors "http://gateway.${KASTEN_NS}.svc.cluster.local/${DASHBOARD_PATH:-k10}/" || true)
if [[ "${code}" != "200" ]]; then
  echo "❌ Dashboard returned HTTP ${code}"
  exit 1
fi
echo "✅ Test 2 passed"

echo "Test 3: back up a test namespace"
kubectl create namespace "${APP_NS}" --dry-run=client -o yaml | kubectl apply -f -
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: bbtest-data
  namespace: ${APP_NS}
data:
  token: "${TOKEN}"
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: bbtest-app
  namespace: ${APP_NS}
  labels:
    app.kubernetes.io/name: bbtest-app
spec:
  # Scaled to zero so no image is pulled into the test namespace
  replicas: 0
  selector:
    matchLabels:
      app.kubernetes.io/name: bbtest-app
  template:
    metadata:
      labels:
        app.kubernetes.io/name: bbtest-app
    spec:
      containers:
        - name: app
          image: ${TEST_IMAGE}
          command: ["sleep", "infinity"]
          securityContext:
            runAsUser: 1000
            runAsGroup: 1000
            runAsNonRoot: true
            allowPrivilegeEscalation: false
            readOnlyRootFilesystem: true
            capabilities:
              drop: ["ALL"]
EOF

EXPORT_ACTION=""
if [[ -n "${S3_ENDPOINT:-}" ]]; then
  echo "  S3_ENDPOINT is set: creating location profile ${PROFILE} for ${S3_ENDPOINT}/${S3_BUCKET}"
  kubectl create secret generic "${PROFILE_SECRET}" -n "${KASTEN_NS}" \
    --type=secrets.kanister.io/aws \
    --from-literal=aws_access_key_id="${S3_ACCESS_KEY:?S3_ACCESS_KEY must be set with S3_ENDPOINT}" \
    --from-literal=aws_secret_access_key="${S3_SECRET_KEY:?S3_SECRET_KEY must be set with S3_ENDPOINT}" \
    --dry-run=client -o yaml | kubectl apply -f -
  cat <<EOF | kubectl apply -f -
apiVersion: config.kio.kasten.io/v1alpha1
kind: Profile
metadata:
  name: ${PROFILE}
  namespace: ${KASTEN_NS}
spec:
  type: Location
  locationSpec:
    type: ObjectStore
    credential:
      secretType: AwsAccessKey
      secret:
        apiVersion: v1
        kind: secret
        name: ${PROFILE_SECRET}
        namespace: ${KASTEN_NS}
    objectStore:
      objectStoreType: S3
      name: ${S3_BUCKET}
      region: ${S3_REGION}
      endpoint: ${S3_ENDPOINT}
      skipSSLVerify: ${S3_SKIP_SSL_VERIFY}
EOF
  for attempt in $(seq 1 30); do
    validation=$(kubectl get profiles.config.kio.kasten.io "${PROFILE}" -n "${KASTEN_NS}" -o jsonpath='{.status.validation}' 2>/dev/null || true)
    [[ "${validation}" == "Success" ]] && break
    echo "  profile validation=${validation:-pending} (${attempt}/30)"
    sleep 10
  done
  if [[ "${validation}" != "Success" ]]; then
    kubectl get profiles.config.kio.kasten.io "${PROFILE}" -n "${KASTEN_NS}" -o yaml || true
    echo "❌ Location profile did not validate"
    exit 1
  fi
  EXPORT_ACTION="
    - action: export
      exportParameters:
        frequency: '@onDemand'
        profile:
          name: ${PROFILE}
          namespace: ${KASTEN_NS}
        exportData:
          enabled: true"
fi

cat <<EOF | kubectl apply -f -
apiVersion: config.kio.kasten.io/v1alpha1
kind: Policy
metadata:
  name: ${POLICY}
  namespace: ${KASTEN_NS}
spec:
  comment: Big Bang Kasten package test
  frequency: '@onDemand'
  selector:
    matchExpressions:
      - key: k10.kasten.io/appNamespace
        operator: In
        values:
          - ${APP_NS}
  actions:
    - action: backup${EXPORT_ACTION}
EOF
# Kasten rejects a run of a policy it has not validated yet
for attempt in $(seq 1 30); do
  validation=$(kubectl get policies.config.kio.kasten.io "${POLICY}" -n "${KASTEN_NS}" -o jsonpath='{.status.validation}' 2>/dev/null || true)
  [[ "${validation}" == "Success" ]] && break
  echo "  policy validation=${validation:-pending} (${attempt}/30)"
  sleep 2
done
if [[ "${validation}" != "Success" ]]; then
  kubectl get policies.config.kio.kasten.io "${POLICY}" -n "${KASTEN_NS}" -o yaml || true
  echo "❌ Policy did not validate"
  exit 1
fi

# Kasten actions are aggregated API types, not CRDs, so skip client-side validation
RUN=$(cat <<EOF | kubectl create --validate=false -o jsonpath='{.metadata.name}' -f -
apiVersion: actions.kio.kasten.io/v1alpha1
kind: RunAction
metadata:
  generateName: bbtest-run-
spec:
  subject:
    kind: Policy
    name: ${POLICY}
    namespace: ${KASTEN_NS}
EOF
)
echo "  Created RunAction ${RUN}"
wait_for_state runactions.actions.kio.kasten.io "${RUN}" ""
echo "✅ Test 3 passed"

echo "Test 4: restore the test namespace from the restore point"
RP=""
for attempt in $(seq 1 30); do
  RP=$(kubectl get restorepoints.apps.kio.kasten.io -n "${APP_NS}" --sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1:].metadata.name}' 2>/dev/null || true)
  [[ -n "${RP}" ]] && break
  echo "  waiting for a restore point (${attempt}/30)"
  sleep 10
done
[[ -n "${RP}" ]] || { echo "❌ No restore point found in ${APP_NS}"; exit 1; }
echo "  Using restore point ${RP}"

kubectl delete configmap bbtest-data -n "${APP_NS}"
kubectl delete deployment bbtest-app -n "${APP_NS}"

RESTORE=$(cat <<EOF | kubectl create --validate=false -o jsonpath='{.metadata.name}' -f -
apiVersion: actions.kio.kasten.io/v1alpha1
kind: RestoreAction
metadata:
  generateName: bbtest-restore-
  namespace: ${APP_NS}
spec:
  subject:
    kind: RestorePoint
    name: ${RP}
    namespace: ${APP_NS}
  targetNamespace: ${APP_NS}
EOF
)
echo "  Created RestoreAction ${RESTORE}"
wait_for_state restoreactions.actions.kio.kasten.io "${RESTORE}" "${APP_NS}"

restored=$(kubectl get configmap bbtest-data -n "${APP_NS}" -o jsonpath='{.data.token}')
if [[ "${restored}" != "${TOKEN}" ]]; then
  echo "❌ Restored ConfigMap token '${restored}' does not match '${TOKEN}'"
  exit 1
fi
kubectl get deployment bbtest-app -n "${APP_NS}" >/dev/null
echo "✅ Test 4 passed"

echo "✅ All Kasten tests passed"
