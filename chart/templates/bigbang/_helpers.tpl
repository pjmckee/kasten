{{/*
Chart name and version, used by the helm.sh/chart label.
*/}}
{{- define "kasten.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels for Big Bang resources added by this package.
*/}}
{{- define "kasten.labels" -}}
helm.sh/chart: {{ include "kasten.chart" . }}
app.kubernetes.io/name: kasten
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Kasten service ports that serve Prometheus metrics on /metrics.
The key is the Service port name. The value is the `service` label Kasten's own
Prometheus applies to the target, which the bundled Grafana dashboards query.
An empty value keeps the Service name without its "-svc" suffix.
*/}}
{{- define "kasten.metricsPorts" -}}
http: ""
bloblifecyclemanager: bloblifecyclemanager
garbagecollector: garbagecollector
repositories: repositories
vbrintegrationapi: vbrintegrationapi
events: events
{{- end }}
