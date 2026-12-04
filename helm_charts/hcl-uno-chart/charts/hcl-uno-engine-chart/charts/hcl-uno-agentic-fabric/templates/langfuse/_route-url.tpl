{{- define "agenticFabric.langfuse.routeURL" -}}
{{- $chart := .Values.langfuse | default dict -}}
{{- $config := $chart.langfuse | default dict -}}
{{- $nextauth := $config.nextauth | default dict -}}
{{- $url := $nextauth.url | default "" | toString | trim -}}
{{- if not $url -}}
{{- fail "routes.langfuse.enabled=true requires langfuse.langfuse.nextauth.url to be set to the public https:// URL." -}}
{{- end -}}
{{- if contains "{{" $url -}}
{{- fail "langfuse.langfuse.nextauth.url must be a literal public https:// URL, not a Helm template: the bundled Langfuse chart does not evaluate this value with tpl." -}}
{{- end -}}
{{- $url -}}
{{- end -}}