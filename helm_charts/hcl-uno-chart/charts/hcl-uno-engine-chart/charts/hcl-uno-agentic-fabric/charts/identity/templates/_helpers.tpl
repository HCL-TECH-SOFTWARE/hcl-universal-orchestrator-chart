{{/*
Expand the name of the chart.
*/}}
{{- define "identity.name" -}}
{{- default "agntcy-identity" .Values.nameOverride | lower | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
*/}}
{{- define "identity.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | lower | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default "agntcy-identity" .Values.nameOverride | lower }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | lower | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | lower | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "identity.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "identity.labels" -}}
helm.sh/chart: {{ include "identity.chart" . }}
{{ include "identity.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "identity.selectorLabels" -}}
app.kubernetes.io/name: {{ include "identity.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Resolve base domain name with guaranteed leading dot.
*/}}
{{- define "identity.baseDomainName" -}}
{{- $domain := "" -}}
{{- if .Values.ui.ingress.baseDomainName -}}
  {{- $domain = .Values.ui.ingress.baseDomainName -}}
{{- else if and .Values.global .Values.global.baseDomainName -}}
  {{- $domain = .Values.global.baseDomainName -}}
{{- else if and .Values.global .Values.global.ingress .Values.global.ingress.baseDomainName -}}
  {{- $domain = .Values.global.ingress.baseDomainName -}}
{{- end -}}
{{- if and $domain (not (hasPrefix "." $domain)) -}}
  {{- printf ".%s" $domain -}}
{{- else -}}
  {{- $domain -}}
{{- end -}}
{{- end -}}
