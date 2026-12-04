{{- define "uno.encryption.validate" -}}
{{- if hasKey . "key" -}}
  {{- fail "config.encryption.key is no longer supported; use config.encryption.primary and config.encryption.accepted instead" -}}
{{- end -}}
{{- if and (not (kindIs "invalid" .keySecret)) (or .primary .accepted) -}}
  {{- fail "config.encryption.keySecret cannot be combined with primary or accepted" -}}
{{- end -}}
{{- $primary := .primary -}}
{{- if or (not (kindIs "string" $primary)) (and $primary (or (eq (trim $primary) "") (contains "," $primary))) -}}
  {{- fail "config.encryption.primary must be a string without commas or whitespace-only values" -}}
{{- end -}}
{{- $accepted := .accepted -}}
{{- if not (kindIs "slice" $accepted) -}}
  {{- fail "config.encryption.accepted must be a list of strings" -}}
{{- end -}}
{{- range $accepted -}}
  {{- if or (not (kindIs "string" .)) (eq (trim .) "") (contains "," .) -}}
    {{- fail "config.encryption.accepted must contain non-empty strings without commas" -}}
  {{- end -}}
{{- end -}}
{{- end -}}
