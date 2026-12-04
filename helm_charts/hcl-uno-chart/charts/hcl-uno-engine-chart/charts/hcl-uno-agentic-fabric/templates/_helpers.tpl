{{/*
Expand the name of the chart.
*/}}
{{- define "agenticFabric.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" | lower }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "agenticFabric.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" | lower }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" | lower }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" | lower }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "agenticFabric.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "agenticFabric.labels" -}}
helm.sh/chart: {{ include "agenticFabric.chart" . }}
{{ include "agenticFabric.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "agenticFabric.selectorLabels" -}}
app.kubernetes.io/name: {{ include "agenticFabric.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}


{{/*
Builder-style image helpers (mirror agenticbuilder.image / .imagePullPolicy / .pull.secret in
hcl-uno-agentic-ai-builder/templates/_helpers.tpl, same `(list $root $container)` argument shape).

Deliberate differences from the builder, so nobody "fixes" them back:
(a) No global.hclImageRegistry remap. The builder maps hclcr.io -> hclcr.io/uno, which would redirect
    fabric images away from hclcr.io/slt/fabric.
(b) `default` instead of `eq` on possibly-nil globals (Helm's eq can error on a nil operand).
(c) The fabric `imagePullSecrets` list is kept and UNIONED with the global/additional secrets (the
    builder has no such list); it does not take precedence any more.
(d) sa-<namespace> and sa-uno are appended like the builder. On a standalone fabric install those
    ServiceAccount-bound Secrets may not exist: the kubelet only logs a warning for absent entries.
*/}}

{{/*
Resolve the image of one fabric-owned container. Renders the single line `image: "<ref>"`.

Args: (list $root $container) where $container is the values block of the service
(e.g. .Values.memory): it must carry `imageName`, and may carry `image.{repository,tag}`.
Returns: `image: "<ref>"`.
- imageName with a tag (":" after the last "/") or a digest ("@") is a FULL reference, used verbatim
  (third-party images such as audit/opa, or a user-pinned digest). Checking only the last path
  segment keeps a registry port ("reg:5000/x") from being mistaken for a tag.
- otherwise "<repository>/<imageName>:<tag>", where repository/tag come from the container's
  `image` override first, then the global `image` block.
Raises: fail via `required` when imageName is empty.
Why one helper: every container used to inline its own string (and bff had a private
override); a single resolution rule is what makes the per-container override and the digest
form work everywhere.
*/}}
{{- define "agenticFabric.image" -}}
{{- $root := index . 0 -}}{{- $c := (index . 1) | default dict -}}
{{- $img := tpl (toString (required "imageName is required for every fabric container" $c.imageName)) $root | trim -}}
{{- if or (contains ":" (last (splitList "/" $img))) (contains "@" $img) -}}
image: {{ $img | quote }}
{{- else -}}
{{- $ov := $c.image | default dict -}}
{{- $repo := ($ov.repository | default $root.Values.image.repository) | toString | trimSuffix "/" -}}
{{- $tag := ($ov.tag | default $root.Values.image.tag) | toString -}}
image: {{ printf "%s/%s:%s" $repo $img $tag | quote }}
{{- end -}}
{{- end -}}

{{/*
Pull policy of one fabric-owned container. Renders `imagePullPolicy: <policy>`.
Args: (list $root $container). Precedence: container image.imagePullPolicy, global
image.imagePullPolicy, then "Always".
*/}}
{{- define "agenticFabric.imagePullPolicy" -}}
{{- $root := index . 0 -}}{{- $c := (index . 1) | default dict -}}
{{- $ov := $c.image | default dict -}}
imagePullPolicy: {{ $ov.imagePullPolicy | default (($root.Values.image | default dict).imagePullPolicy) | default "Always" }}
{{- end -}}

{{/*
Init-container image (full reference, tpl-rendered, quoted; no pull policy, like the builder).
Args: (list $root "busybox"|"postgres"). Reads image.init.<key>, falling back to the pinned
defaults so a values file that drops `image.init` still renders.
*/}}
{{- define "agenticFabric.initImage" -}}
{{- $root := index . 0 -}}{{- $k := index . 1 -}}
{{- $d := dict "busybox" "busybox:1.38.0" "postgres" "postgres:16.14" -}}
{{- tpl (toString (index (($root.Values.image | default dict).init | default dict) $k | default (index $d $k))) $root | quote -}}
{{- end -}}

{{/*
Pod `imagePullSecrets`. Renders the `imagePullSecrets:` list (never empty: sa-uno is always present).
Args: root context (.).
Order, de-duplicated: imagePullSecrets list entries, global.hclImagePullSecret, additionalPullSecret
(all tpl-rendered), sa-<release namespace>, sa-uno. See the differences (c)/(d) above.
*/}}
{{- define "agenticFabric.pull.secret" -}}
{{- $s := list -}}
{{- range (.Values.imagePullSecrets | default list) }}{{ $s = append $s (tpl (toString (ternary .name . (kindIs "map" .))) $) }}{{ end -}}
{{- with (.Values.global | default dict).hclImagePullSecret }}{{ $s = append $s (tpl (toString .) $) }}{{ end -}}
{{- with .Values.additionalPullSecret }}{{ $s = append $s (tpl (toString .) $) }}{{ end -}}
{{- $s = append $s (printf "sa-%s" .Release.Namespace) -}}{{- $s = append $s "sa-uno" -}}
imagePullSecrets:
{{- range (uniq $s) }}
  - name: {{ . }}
{{- end }}
{{- end -}}

{{/* Pod-level settings are opt-in by default to avoid changing existing releases. */}}
{{- define "agenticFabric.podSettings" -}}
{{- if .Values.serviceAccount.create }}
serviceAccountName: {{ include "agenticFabric.serviceAccountName" . }}
{{- else if .Values.serviceAccount.name }}
serviceAccountName: {{ .Values.serviceAccount.name }}
{{- end }}
{{- if or .Values.serviceAccount.create .Values.serviceAccount.name }}
automountServiceAccountToken: {{ .Values.serviceAccount.automountServiceAccountToken }}
{{- end }}
{{- with .Values.podSecurityContext }}
securityContext:
{{- toYaml . | nindent 2 }}
{{- end }}
{{- end }}

{{- define "agenticFabric.serviceAccountName" -}}
{{- default (include "agenticFabric.fullname" .) .Values.serviceAccount.name -}}
{{- end }}

{{- define "agenticFabric.sensitiveConfigSecretName" -}}
{{- if and (not .Values.sensitiveConfig.create) (not .Values.sensitiveConfig.existingSecret) -}}
{{- fail "sensitiveConfig.existingSecret must be set when sensitiveConfig.create is false" -}}
{{- end -}}
{{- default (printf "%s-sensitive-config" (include "agenticFabric.fullname" .)) .Values.sensitiveConfig.existingSecret -}}
{{- end }}

{{- define "agenticFabric.containerSecurityContext" -}}
{{- with .Values.containerSecurityContext }}
securityContext:
{{- toYaml . | nindent 2 }}
{{- end }}
{{- end }}

{{/*
Resolve a value from .Values.config with keyword-specific fallback.
Lookup order:
1) config.<keyword>.<path>
2) config.<path>

Usage:
  {{ include "agenticFabric.configValueWithKeywordFallback" (dict "context" . "keyword" "memory" "path" "postgres.db") }}
  {{ include "agenticFabric.configValueWithKeywordFallback" (dict "context" . "keyword" "policyManager" "path" (list "postgres" "db")) }}
*/}}
{{- define "agenticFabric.configValueWithKeywordFallback" -}}
{{- $ctx := .context -}}
{{- $config := default (dict) $ctx.Values.config -}}
{{- $keyword := default "" .keyword -}}
{{- $path := .path -}}
{{- if kindIs "string" $path -}}
  {{- $path = splitList "." $path -}}
{{- end -}}

{{- $specificFound := true -}}
{{- $specificValue := $config -}}

{{- if ne $keyword "" -}}
  {{- if and (kindIs "map" $specificValue) (hasKey $specificValue $keyword) -}}
    {{- $specificValue = index $specificValue $keyword -}}
  {{- else -}}
    {{- $specificFound = false -}}
  {{- end -}}
{{- end -}}

{{- if $specificFound -}}
  {{- range $key := $path -}}
    {{- if and (kindIs "map" $specificValue) (hasKey $specificValue $key) -}}
      {{- $specificValue = index $specificValue $key -}}
    {{- else -}}
      {{- $specificFound = false -}}
    {{- end -}}
  {{- end -}}
{{- end -}}

{{- $defaultFound := true -}}
{{- $defaultValue := $config -}}
{{- range $key := $path -}}
  {{- if and (kindIs "map" $defaultValue) (hasKey $defaultValue $key) -}}
    {{- $defaultValue = index $defaultValue $key -}}
  {{- else -}}
    {{- $defaultFound = false -}}
  {{- end -}}
{{- end -}}

{{- if $specificFound -}}
{{- $specificValue -}}
{{- else if $defaultFound -}}
{{- $defaultValue -}}
{{- end -}}
{{- end }}

{{/*
Main-container PostgreSQL environment for one service.
Usage: {{ include "agenticFabric.postgresEnvConfigWithFallback" (list . "memory") | nindent 12 }}
Args: (list $ctx "<kw>") kw in policyManager|memory|guardrails|eval|audit
Returns: env list items POSTGRES_HOST/PORT/DB/USER/PASSWORD and PGSSLMODE, all resolved through
agenticFabric.postgres.service. Every Postgres consumer must set ALL of these itself because the
common ConfigMap no longer exports any Postgres key. In legacy mode with an admin user Secret,
POSTGRES_USER is a secretKeyRef instead of a literal.
*/}}
{{- define "agenticFabric.postgresEnvConfigWithFallback" -}}
{{- $context := index . 0 -}}
{{- $s := include "agenticFabric.postgres.service" (list $context (index . 1)) | fromYaml -}}
- name: POSTGRES_HOST
  value: {{ $s.host | quote }}
- name: POSTGRES_PORT
  value: {{ $s.port | quote }}
- name: POSTGRES_DB
  value: {{ $s.db | quote }}
- name: POSTGRES_USER
  {{- if $s.userFromSecret }}
  valueFrom:
    secretKeyRef:
      name: {{ $s.userFromSecret.name | quote }}
      key: {{ $s.userFromSecret.key | quote }}
  {{- else }}
  value: {{ $s.user | quote }}
  {{- end }}
- name: POSTGRES_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ $s.secretName | quote }}
      key: {{ $s.passwordSecretKey | quote }}
- name: PGSSLMODE
  value: {{ $s.sslMode | quote }}
{{- end -}}

{{/* 
Helper to build a URL from schema, host, and port values in the config using a keyword.
Usage: {{ include "agenticFabric.buildURLFromConfig" (list . "memory") }}
*/}}
{{- define "agenticFabric.buildURLFromConfig" -}}
{{- $context := index . 0 -}}
{{- $keyword := index . 1 -}}

{{- $configMap := index $context.Values "config" $keyword -}}
{{- $schema := index $configMap "schema" -}}
{{- $host := index $configMap "host" -}}
{{- $port := index $configMap "port" -}}

{{- printf "%s://%s:%s" ( tpl $schema $context ) ( tpl $host $context) (tpl (toString $port) $context) -}}
{{- end -}}

{{- define "agenticFabric.valkeyEnvConfigWithFallback" -}}
{{- $context := index . 0 }}
{{- $keyword := index . 1 }}
- name: REDIS_HOST
  value: {{ include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.host") | quote }}
- name: REDIS_PORT
  value: {{ include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.port") | quote }}
- name: REDIS_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.passwordSecretName") | quote }}
      key: {{ include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.passwordSecretKey") | quote }}
- name: REDIS_DB
  value: {{ include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.db") | quote }}
- name: REDIS_URL
  value: {{ printf "redis://:%s@%s:%s/%s" (include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.password") ) (include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.host") ) (include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.port") ) (include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.db") ) }}

- name: VALKEY_HOST
  value: {{ include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.host") | quote }}
- name: VALKEY_PORT
  value: {{ include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.port") | quote }}
- name: VALKEY_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.passwordSecretName") | quote }}
      key: {{ include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.passwordSecretKey") | quote }}
- name: VALKEY_DB
  value: {{ include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.db") | quote }}
- name: VALKEY_URL
  value: {{ printf "redis://:%s@%s:%s/%s" (include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.password") ) (include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.host") ) (include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.port") ) (include "agenticFabric.configValueWithKeywordFallback" (dict "context" $context "keyword" $keyword "path" "valkey.db") ) }}
{{- end -}}


{{/*
Base domain name for agenticFabric.
Precedence:
1. .Values.ingress.baseDomainName (if explicitly set and not empty)
2. .Values.global.baseDomainName (if set)
3. .Values.global.ingress.baseDomainName (if set)
*/}}
{{- define "agenticFabric.baseDomainName" -}}
{{- $domain := "" -}}
{{- if .Values.ingress.baseDomainName -}}
  {{- $domain = .Values.ingress.baseDomainName -}}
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

{{/*
Audit Valkey URL helper
*/}}
{{- define "agenticFabric.auditValkeyUrl" -}}
{{- if and .Values.audit .Values.audit.config .Values.audit.config.valkeyUrl -}}
{{- tpl .Values.audit.config.valkeyUrl . -}}
{{- else -}}
{{- $host := tpl (default "valkey" .Values.config.valkey.host) . -}}
{{- $port := tpl (toString (default 6379 .Values.config.valkey.port)) . -}}
{{- $db := "0" -}}
{{- if and .Values.audit .Values.audit.config .Values.audit.config.valkey .Values.audit.config.valkey.db -}}
  {{- $db = toString .Values.audit.config.valkey.db -}}
{{- end -}}
{{- if and .Values.config.valkey .Values.config.valkey.passwordSecretName -}}
{{- printf "redis://:$(VALKEY_PASSWORD)@%s:%s/%s" $host $port $db -}}
{{- else -}}
{{- printf "redis://%s:%s/%s" $host $port $db -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
PostgreSQL service catalogue.
Output: YAML list of {kw, slug, enabled}. Consume with `fromYamlArray`.
  kw      values key under .Values.config (config.<kw>.postgres)
  slug    short name used in generated Secret names: <fullname>-<slug>-postgres
  enabled whether the owning Deployment is rendered
Why static: every consumer (Secrets, validation, init containers) must iterate the same
fixed set, and eval-service/eval-worker deliberately share the single "eval" entry.
Args: root context ($).
*/}}
{{- define "agenticFabric.postgres.keywords" -}}
- kw: policyManager
  slug: policy-manager
  enabled: {{ and .Values.policyManager .Values.policyManager.enabled | default false }}
- kw: memory
  slug: memory
  enabled: {{ and .Values.memory .Values.memory.enabled | default false }}
- kw: guardrails
  slug: guardrails
  enabled: {{ and .Values.guardrail .Values.guardrail.enabled | default false }}
- kw: eval
  slug: eval
  enabled: {{ and .Values.eval .Values.eval.enabled | default false }}
- kw: audit
  slug: audit
  enabled: {{ and .Values.audit .Values.audit.enabled | default false }}
{{- end -}}

{{/*
Resolve the ADMIN / shared PostgreSQL connection (config.postgres).
Single source of truth: nothing else may read config.postgres.* directly.
Args: root context ($).
Returns: YAML dict (use `fromYaml`) with keys
  host, port, sslMode              tpl-rendered strings
  initDatabases                    bool (default true)
  adminSessionDB                   string (default "postgres")
  user                             literal admin user (used only when userSecretName is "")
  userSecretName, userSecretKey    Secret holding the admin user ("" = use literal user)
  passwordSecretName, passwordSecretKey
  reassignLegacyObjects            bool (default true)
Fallback / alias order (first non-empty wins):
  user:         adminUser -> deprecated `user` -> "postgres"
  password Secret name: adminPasswordSecretName -> deprecated postgresPasswordSecretName
  password Secret key:  adminPasswordSecretKey  -> deprecated postgresPasswordSecretKey -> "password"
When adminUserSecretName is non-empty it wins over the literal user.
*/}}
{{- define "agenticFabric.postgres.admin" -}}
{{- $ctx := . -}}
{{- $pg := default (dict) (default (dict) $ctx.Values.config).postgres -}}
{{- $userSecret := tpl (toString (default "" $pg.adminUserSecretName)) $ctx -}}
{{- $pwSecret := tpl (toString (default (default "" $pg.postgresPasswordSecretName) $pg.adminPasswordSecretName)) $ctx -}}
{{- $init := true -}}
{{- if hasKey $pg "initDatabases" -}}{{- $init = $pg.initDatabases -}}{{- end -}}
{{- $reassign := true -}}
{{- if hasKey $pg "reassignLegacyObjects" -}}{{- $reassign = $pg.reassignLegacyObjects -}}{{- end -}}
{{- dict
    "host" (tpl (toString (default "" $pg.host)) $ctx)
    "port" (tpl (toString (default "5432" $pg.port)) $ctx)
    "sslMode" (tpl (toString (default "require" $pg.sslMode)) $ctx)
    "initDatabases" (and $init true)
    "adminSessionDB" (toString (default "postgres" $pg.adminSessionDB))
    "user" (toString (default (default "postgres" $pg.user) $pg.adminUser))
    "userSecretName" $userSecret
    "userSecretKey" (toString (default "user" $pg.adminUserSecretKey))
    "passwordSecretName" $pwSecret
    "passwordSecretKey" (toString (default (default "password" $pg.postgresPasswordSecretKey) $pg.adminPasswordSecretKey))
    "reassignLegacyObjects" (and $reassign true)
  | toYaml -}}
{{- end -}}

{{/*
Resolve one fabric service's PostgreSQL settings (config.<kw>.postgres, falling back to config.postgres).
Args: (list $ctx "<kw>")  kw in policyManager|memory|guardrails|eval|audit
Returns: YAML dict (use `fromYaml`) with keys
  kw, slug, enabled
  provisioned   initDatabases && provision && enabled
  legacy        user == "" -> service runs with the ADMIN credentials (pre-1.1 behaviour)
  host, port, sslMode, db, user         tpl-rendered strings
  userFromSecret {name,key}             legacy only, and only when an admin user Secret is configured
  secretName, passwordSecretKey, userSecretKey   Secret holding the service password
  createSecret, shared                  bool
  extensions                            list of strings
Legacy services read their password (and optionally user) from the admin Secret.
*/}}
{{- define "agenticFabric.postgres.service" -}}
{{- $ctx := index . 0 -}}
{{- $kw := index . 1 -}}
{{- $admin := include "agenticFabric.postgres.admin" $ctx | fromYaml -}}
{{- $svcCfg := default (dict) (index (default (dict) $ctx.Values.config) $kw) -}}
{{- $pg := default (dict) $svcCfg.postgres -}}
{{- $slug := "" -}}{{- $enabled := false -}}
{{- range include "agenticFabric.postgres.keywords" $ctx | fromYamlArray -}}
  {{- if eq .kw $kw -}}{{- $slug = .slug -}}{{- $enabled = .enabled -}}{{- end -}}
{{- end -}}
{{- if eq $slug "" -}}{{- fail (printf "agenticFabric.postgres.service: unknown keyword %q" $kw) -}}{{- end -}}
{{- $user := tpl (toString (default "" $pg.user)) $ctx -}}
{{- $legacy := eq $user "" -}}
{{- $createSecret := true -}}
{{- if hasKey $pg "createSecret" -}}{{- $createSecret = $pg.createSecret -}}{{- end -}}
{{- $provision := true -}}
{{- if hasKey $pg "provision" -}}{{- $provision = $pg.provision -}}{{- end -}}
{{- $out := dict "kw" $kw "slug" $slug "enabled" $enabled
    "provisioned" (and $admin.initDatabases $provision $enabled)
    "legacy" $legacy
    "host" (tpl (toString (default $admin.host $pg.host)) $ctx)
    "port" (tpl (toString (default $admin.port $pg.port)) $ctx)
    "sslMode" (tpl (toString (default $admin.sslMode $pg.sslMode)) $ctx)
    "db" (tpl (toString (default "" $pg.db)) $ctx)
    "createSecret" (and $createSecret true)
    "shared" (and (default false $pg.shared) true)
    "extensions" (default (list) $pg.extensions)
    "userSecretKey" (toString (default "user" $pg.userSecretKey)) -}}
{{- if $legacy -}}
  {{- $_ := set $out "user" $admin.user -}}
  {{- $_ := set $out "secretName" $admin.passwordSecretName -}}
  {{- $_ := set $out "passwordSecretKey" $admin.passwordSecretKey -}}
  {{- if $admin.userSecretName -}}
    {{- $_ := set $out "userFromSecret" (dict "name" $admin.userSecretName "key" $admin.userSecretKey) -}}
  {{- end -}}
{{- else -}}
  {{- $_ := set $out "user" $user -}}
  {{- $name := tpl (toString (default "" $pg.passwordSecretName)) $ctx -}}
  {{- if eq $name "" -}}{{- $name = printf "%s-%s-postgres" (include "agenticFabric.fullname" $ctx) $slug -}}{{- end -}}
  {{- $_ := set $out "secretName" $name -}}
  {{- $_ := set $out "passwordSecretKey" (toString (default "password" $pg.passwordSecretKey)) -}}
{{- end -}}
{{- toYaml $out -}}
{{- end -}}

{{/*
Render-time validation of the PostgreSQL values. One `fail` per rule, naming the exact values key.
Rules: (1) admin password Secret required when initDatabases; (2) identifier / extension syntax
(defence in depth, the SQL uses %I/%L anyway); (3) service user must not equal the literal admin
user; (4) createSecret=false needs passwordSecretName; (5) two provisioned services on one database
with different users are rejected unless both are shared (5a) and not both tenant-schema services
(5b); (6) deprecated audit.config.postgres.db must agree with config.audit.postgres.db.
Args: root context ($).
Returns: nothing (renders an empty string); fails the render on violation.
*/}}
{{- define "agenticFabric.postgres.validate" -}}
{{- $ctx := . -}}
{{- $admin := include "agenticFabric.postgres.admin" $ctx | fromYaml -}}
{{- if and $admin.initDatabases (eq $admin.passwordSecretName "") -}}
  {{- fail "config.postgres.adminPasswordSecretName is empty but config.postgres.initDatabases=true: the init containers need the admin password Secret" -}}
{{- end -}}
{{- $rows := list -}}
{{- range include "agenticFabric.postgres.keywords" $ctx | fromYamlArray -}}
  {{- $s := include "agenticFabric.postgres.service" (list $ctx .kw) | fromYaml -}}
  {{- if $s.enabled -}}
    {{- if not $s.legacy -}}
      {{- if not (regexMatch "^[A-Za-z_][A-Za-z0-9_-]{0,62}$" $s.user) -}}
        {{- fail (printf "config.%s.postgres.user %q is not a valid identifier (^[A-Za-z_][A-Za-z0-9_-]{0,62}$)" $s.kw $s.user) -}}
      {{- end -}}
      {{- if and (eq $admin.userSecretName "") (eq $s.user $admin.user) -}}
        {{- fail (printf "config.%s.postgres.user %q equals the admin user config.postgres.adminUser; use a dedicated role or set user: \"\" for legacy mode" $s.kw $s.user) -}}
      {{- end -}}
      {{- if and (not $s.createSecret) (eq (index (default (dict) (index (default (dict) $ctx.Values.config) $s.kw).postgres) "passwordSecretName" | default "") "") -}}
        {{- fail (printf "config.%s.postgres.createSecret=false requires config.%s.postgres.passwordSecretName (an existing Secret)" $s.kw $s.kw) -}}
      {{- end -}}
    {{- end -}}
    {{- if not (regexMatch "^[A-Za-z_][A-Za-z0-9_-]{0,62}$" $s.db) -}}
      {{- fail (printf "config.%s.postgres.db %q is not a valid identifier (^[A-Za-z_][A-Za-z0-9_-]{0,62}$)" $s.kw $s.db) -}}
    {{- end -}}
    {{- range $s.extensions -}}
      {{- if not (regexMatch "^[a-z0-9_]+$" (toString .)) -}}
        {{- fail (printf "config.%s.postgres.extensions entry %q must match ^[a-z0-9_]+$" $s.kw (toString .)) -}}
      {{- end -}}
    {{- end -}}
    {{- if and $s.provisioned (not $s.legacy) -}}{{- $rows = append $rows $s -}}{{- end -}}
  {{- end -}}
{{- end -}}
{{- range $i, $a := $rows -}}
  {{- range $j, $b := $rows -}}
    {{- if and (lt $i $j) (eq $a.host $b.host) (eq $a.port $b.port) (eq $a.db $b.db) (ne $a.user $b.user) -}}
      {{- if or (not $a.shared) (not $b.shared) -}}
        {{- fail (printf "config.%s.postgres and config.%s.postgres use database %q with different users, but not both set shared: true; set shared: true on both or use separate databases" $a.kw $b.kw $a.db) -}}
      {{- end -}}
      {{- if and (has $a.kw (list "policyManager" "memory" "eval")) (has $b.kw (list "policyManager" "memory" "eval")) -}}
        {{- fail (printf "config.%s.postgres and config.%s.postgres cannot share database %q: both create <tenant>_schema schemas and would collide (shared databases cannot hold two of policyManager/memory/eval with different users)" $a.kw $b.kw $a.db) -}}
      {{- end -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- $oldAudit := "" -}}
{{- if and $ctx.Values.audit $ctx.Values.audit.config $ctx.Values.audit.config.postgres -}}
  {{- $oldAudit = toString (default "" $ctx.Values.audit.config.postgres.db) -}}
{{- end -}}
{{- if ne $oldAudit "" -}}
  {{- $newAudit := include "agenticFabric.postgres.service" (list $ctx "audit") | fromYaml -}}
  {{- if ne $oldAudit $newAudit.db -}}
    {{- fail (printf "audit.config.postgres.db (%q) is deprecated and differs from config.audit.postgres.db (%q); remove it and set config.audit.postgres.db" $oldAudit $newAudit.db) -}}
  {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Init container that waits for the PostgreSQL port of one service.
Args: (list $ctx "<kw>")
Returns: one YAML list item (indent 0), `- name: init-wait-for-postgres`.
*/}}
{{- define "agenticFabric.postgres.waitContainer" -}}
{{- $context := index . 0 -}}
{{- $s := include "agenticFabric.postgres.service" (list $context (index . 1)) | fromYaml -}}
- name: init-wait-for-postgres
  image: {{ include "agenticFabric.initImage" (list $context "busybox") }}
  {{- with $context.Values.initContainerSecurityContext }}
  securityContext:
{{- toYaml . | nindent 4 }}
  {{- end }}
  env:
    - name: POSTGRES_HOST
      value: {{ $s.host | quote }}
    - name: POSTGRES_PORT
      value: {{ $s.port | quote }}
  command: ['sh', '-c', 'until nc -z "$POSTGRES_HOST" "$POSTGRES_PORT"; do echo waiting for $POSTGRES_HOST:$POSTGRES_PORT; sleep 5; done;']
  {{- with $context.Values.initContainerResources }}
  resources:
{{- toYaml . | nindent 4 }}
  {{- end }}
{{- end -}}

{{/*
Init container that provisions the service role / database / grants / extensions with the ADMIN
credentials, then exits so the service starts with its own credentials.
Args: (list $ctx "<kw>")
Returns: one YAML list item (indent 0), `- name: init-provision-postgres`.
Secrets: the admin user/password and the service password are injected via secretKeyRef env vars and
never appear in argv (the script reads the service password inside psql with \getenv).
Idempotent: safe to re-run on every pod start; concurrent pods are serialised by an advisory lock.
*/}}
{{- define "agenticFabric.postgres.provisionContainer" -}}
{{- $context := index . 0 -}}
{{- $s := include "agenticFabric.postgres.service" (list $context (index . 1)) | fromYaml -}}
{{- $a := include "agenticFabric.postgres.admin" $context | fromYaml -}}
- name: init-provision-postgres
  image: {{ include "agenticFabric.initImage" (list $context "postgres") }}
  {{- with $context.Values.initContainerSecurityContext }}
  securityContext:
{{- toYaml . | nindent 4 }}
  {{- end }}
  env:
    - name: PGHOST
      value: {{ $s.host | quote }}
    - name: PGPORT
      value: {{ $s.port | quote }}
    - name: PGSSLMODE
      value: {{ $s.sslMode | quote }}
    - name: PGCONNECT_TIMEOUT
      value: "10"
    - name: PGUSER
      {{- if $a.userSecretName }}
      valueFrom:
        secretKeyRef:
          name: {{ $a.userSecretName | quote }}
          key: {{ $a.userSecretKey | quote }}
      {{- else }}
      value: {{ $a.user | quote }}
      {{- end }}
    - name: PGPASSWORD
      valueFrom:
        secretKeyRef:
          name: {{ $a.passwordSecretName | quote }}
          key: {{ $a.passwordSecretKey | quote }}
    - name: PG_ADMIN_SESSION_DB
      value: {{ $a.adminSessionDB | quote }}
    - name: PG_REASSIGN_LEGACY
      value: {{ $a.reassignLegacyObjects | toString | quote }}
    - name: SVC_USER
      value: {{ $s.user | quote }}
    - name: SVC_DB
      value: {{ $s.db | quote }}
    {{- if not $s.legacy }}
    - name: SVC_PASSWORD
      valueFrom:
        secretKeyRef:
          name: {{ $s.secretName | quote }}
          key: {{ $s.passwordSecretKey | quote }}
    {{- end }}
    - name: SVC_SHARED
      value: {{ $s.shared | toString | quote }}
    - name: SVC_EXTENSIONS
      value: {{ join "," $s.extensions | quote }}
    - name: SVC_LEGACY
      value: {{ $s.legacy | toString | quote }}
  command:
    - sh
    - -c
    - |
{{- include "agenticFabric.postgres.provisionScript" $context | nindent 6 }}
  {{- with $context.Values.initContainerResources }}
  resources:
{{- toYaml . | nindent 4 }}
  {{- end }}
{{- end -}}

{{/*
Predicate helper: renders "true" when the provision init container must be rendered.
Args: (list $ctx "<kw>")
Returns: "true" or "" (empty). Rule: initDatabases && (provisioned || legacy).
*/}}
{{- define "agenticFabric.postgres.needsProvision" -}}
{{- $s := include "agenticFabric.postgres.service" . | fromYaml -}}
{{- $a := include "agenticFabric.postgres.admin" (index . 0) | fromYaml -}}
{{- if and $a.initDatabases (or $s.provisioned $s.legacy) -}}true{{- end -}}
{{- end -}}

{{/*
`initContainers:` block for a fabric-owned pod: wait for Postgres, then provision when enabled.
Usage: {{ include "agenticFabric.initPostgres" (list . "guardrails") | nindent 6 }}
Args: (list $ctx "<kw>")
Returns: YAML `initContainers:` key with one or two items.
Note: the former third positional `enableVector` argument is gone; extensions now come from
config.<kw>.postgres.extensions.
*/}}
{{- define "agenticFabric.initPostgres" -}}
{{- $context := index . 0 -}}
initContainers:
{{- include "agenticFabric.postgres.waitContainer" (list $context (index . 1)) | nindent 2 }}
{{- if include "agenticFabric.postgres.needsProvision" (list $context (index . 1)) }}
{{- include "agenticFabric.postgres.provisionContainer" (list $context (index . 1)) | nindent 2 }}
{{- end }}
{{- end -}}

{{/*
Predicate fragment selecting objects that belong to the legacy admin role in a NON-system schema
and are not extension members. Used by the ownership handover in provisionScript.
Args: (list "<owner col>" "<schema-name col>" "<object-oid col>" "<catalog name>")
Returns: SQL boolean expression text.
Why not a database-wide bulk reassignment: it would also move shared objects such as other
services' databases; this filter keeps the handover scoped to the current database.
*/}}
{{- define "agenticFabric.postgres.legacyFilter" -}}
{{- $owner := index . 0 -}}{{- $nsp := index . 1 -}}{{- $oid := index . 2 -}}{{- $cat := index . 3 -}}
{{ $nsp }} NOT IN ('pg_catalog','information_schema') AND {{ $nsp }} NOT LIKE 'pg\_%' AND {{ $owner }} = (SELECT oid FROM pg_roles WHERE rolname = current_user) AND NOT EXISTS (SELECT 1 FROM pg_depend d WHERE d.classid = '{{ $cat }}'::regclass AND d.objid = {{ $oid }} AND d.deptype = 'e')
{{- end -}}

{{/*
POSIX sh provisioning script for one service (run by init-provision-postgres).
Env inputs only: PGHOST PGPORT PGSSLMODE PGUSER PGPASSWORD PGCONNECT_TIMEOUT PG_ADMIN_SESSION_DB
SVC_USER SVC_DB SVC_PASSWORD SVC_SHARED SVC_EXTENSIONS PG_REASSIGN_LEGACY SVC_LEGACY.
Design notes:
- Two psql sessions: CREATE DATABASE cannot run inside a transaction block and the grants /
  ownership statements must run connected to the service database. No single-transaction mode.
- Statements are generated with format(%I/%L) + \gexec so identifiers and literals are quoted by
  the server; the heredocs are quoted so the shell never interpolates inside SQL.
- The service password is read with \getenv inside psql (keeps it out of argv, unlike -v).
- Advisory lock per session serialises concurrent pods.
- Own-DB mode hands over objects owned by the ADMIN role in this database only (idempotent).
- No statement here removes any database, role, schema or object.
Args: root context ($) (unused; kept for symmetry with the other defines).
*/}}
{{- define "agenticFabric.postgres.provisionScript" -}}
set -eu
case "${SVC_SHARED:-false}" in true|false) ;; *) echo "agenticFabric: invalid SVC_SHARED" >&2; exit 1 ;; esac
case "${PG_REASSIGN_LEGACY:-true}" in true|false) ;; *) echo "agenticFabric: invalid PG_REASSIGN_LEGACY" >&2; exit 1 ;; esac
if [ "${SVC_LEGACY:-false}" != "true" ] && [ -z "${SVC_PASSWORD:-}" ]; then
  echo "agenticFabric: SVC_PASSWORD is empty; refusing to set an empty role password" >&2
  exit 1
fi

# Only non-secret values are passed with -v (argv is world-readable inside the pod).
run_psql() {
  _db="$1"
  psql -X -q -v ON_ERROR_STOP=1 \
    -v svc="$SVC_USER" -v db="$SVC_DB" -v shared="$SVC_SHARED" \
    -v extensions="$SVC_EXTENSIONS" -v reassign="$PG_REASSIGN_LEGACY" -d "$_db"
}

if [ "${SVC_LEGACY:-false}" = "true" ]; then
  echo "agenticFabric: legacy mode, only ensuring database $SVC_DB exists"
  run_psql "$PG_ADMIN_SESSION_DB" <<'SQL'
\set VERBOSITY terse
SELECT pg_advisory_lock(hashtext('agenticfabric-pg-provision')) \g /dev/null
SELECT format('CREATE DATABASE %I', :'db') WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = :'db') \gexec
SQL
  run_psql "$SVC_DB" <<'SQL'
\set VERBOSITY terse
SELECT pg_advisory_lock(hashtext('agenticfabric-pg-provision')) \g /dev/null
SELECT format('CREATE EXTENSION IF NOT EXISTS %I', e) FROM unnest(string_to_array(:'extensions', ',')) e WHERE e <> '' \gexec
SQL
  echo "agenticFabric: provisioning done (legacy)"
  exit 0
fi

echo "agenticFabric: provisioning role $SVC_USER and database $SVC_DB (shared=$SVC_SHARED)"
run_psql "$PG_ADMIN_SESSION_DB" <<'SQL'
\set VERBOSITY terse
\getenv pw SVC_PASSWORD
SELECT pg_advisory_lock(hashtext('agenticfabric-pg-provision')) \g /dev/null
SELECT format('DO $x$ BEGIN RAISE EXCEPTION %L; END $x$', 'agenticfabric: service role equals admin role') WHERE :'svc' = current_user \gexec
SELECT 'SET log_statement = ''none''' WHERE (SELECT rolsuper FROM pg_roles WHERE rolname = current_user) \gexec
SELECT format('CREATE ROLE %I LOGIN', :'svc') WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'svc') \gexec
SELECT format('ALTER ROLE %I WITH LOGIN PASSWORD %L', :'svc', :'pw') \gexec
SELECT format('GRANT %I TO %I', :'svc', current_user) WHERE NOT (SELECT rolsuper FROM pg_roles WHERE rolname = current_user) AND NOT pg_has_role(current_user, :'svc', 'MEMBER') \gexec
SELECT format('CREATE DATABASE %I OWNER %I ENCODING %L TEMPLATE template0', :'db', :'svc', 'UTF8') WHERE :'shared' = 'false' AND NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = :'db') \gexec
SELECT format('CREATE DATABASE %I ENCODING %L TEMPLATE template0', :'db', 'UTF8') WHERE :'shared' = 'true' AND NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = :'db') \gexec
SELECT format('GRANT CONNECT, TEMPORARY ON DATABASE %I TO %I', :'db', :'svc') \gexec
SELECT format('GRANT CREATE ON DATABASE %I TO %I', :'db', :'svc') WHERE :'shared' = 'true' \gexec
SQL

if [ "$SVC_SHARED" = "true" ]; then
  # Shared mode: no ownership change and no handover, only grants on public and extensions.
  run_psql "$SVC_DB" <<'SQL'
\set VERBOSITY terse
SELECT pg_advisory_lock(hashtext('agenticfabric-pg-provision')) \g /dev/null
SELECT format('GRANT USAGE, CREATE ON SCHEMA public TO %I', :'svc') WHERE EXISTS (SELECT 1 FROM pg_namespace WHERE nspname = 'public') AND NOT has_schema_privilege(:'svc', 'public', 'CREATE') \gexec
SELECT format('CREATE EXTENSION IF NOT EXISTS %I', e) FROM unnest(string_to_array(:'extensions', ',')) e WHERE e <> '' \gexec
SELECT count(*) AS admin_objs FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relkind IN ('r','p','v','m','S','f') AND {{ include "agenticFabric.postgres.legacyFilter" (list "c.relowner" "n.nspname" "c.oid" "pg_class") }} \gset
\echo 'agenticFabric: shared database, objects owned by the admin role (left unchanged):' :admin_objs
SQL
else
  run_psql "$SVC_DB" <<'SQL'
\set VERBOSITY terse
SELECT pg_advisory_lock(hashtext('agenticfabric-pg-provision')) \g /dev/null
SELECT count(*) AS legacy_objs FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relkind IN ('r','p','v','m','S','f') AND {{ include "agenticFabric.postgres.legacyFilter" (list "c.relowner" "n.nspname" "c.oid" "pg_class") }} \gset
SELECT (:legacy_objs > 0 AND :'reassign' = 'false') AS must_fail, (:'reassign' = 'true') AS do_reassign \gset
\if :must_fail
  \echo 'agenticFabric: database' :"db" 'has' :legacy_objs 'objects owned by the admin role; reassignLegacyObjects=false -> refusing'
  DO $$ BEGIN RAISE EXCEPTION 'agenticfabric: legacy-owned objects present and handover disabled'; END $$;
\endif
\if :do_reassign
  SELECT format('ALTER SCHEMA %I OWNER TO %I', n.nspname, :'svc') FROM pg_namespace n WHERE {{ include "agenticFabric.postgres.legacyFilter" (list "n.nspowner" "n.nspname" "n.oid" "pg_namespace") }} \gexec
  SELECT format('ALTER %s %s OWNER TO %I', CASE c.relkind WHEN 'v' THEN 'VIEW' WHEN 'm' THEN 'MATERIALIZED VIEW' WHEN 'f' THEN 'FOREIGN TABLE' WHEN 'S' THEN 'SEQUENCE' ELSE 'TABLE' END, c.oid::regclass, :'svc') FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relkind IN ('r','p','v','m','S','f') AND {{ include "agenticFabric.postgres.legacyFilter" (list "c.relowner" "n.nspname" "c.oid" "pg_class") }} AND NOT (c.relkind = 'S' AND EXISTS (SELECT 1 FROM pg_depend d WHERE d.classid = 'pg_class'::regclass AND d.objid = c.oid AND d.refclassid = 'pg_class'::regclass AND d.deptype IN ('a','i'))) ORDER BY (c.relkind = 'S') \gexec
  SELECT format('ALTER TYPE %s OWNER TO %I', t.oid::regtype, :'svc') FROM pg_type t JOIN pg_namespace n ON n.oid = t.typnamespace WHERE (t.typtype IN ('e','d','r') OR (t.typtype = 'c' AND (SELECT relkind FROM pg_class WHERE oid = t.typrelid) = 'c')) AND {{ include "agenticFabric.postgres.legacyFilter" (list "t.typowner" "n.nspname" "t.oid" "pg_type") }} \gexec
  SELECT format('ALTER ROUTINE %s OWNER TO %I', p.oid::regprocedure, :'svc') FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE {{ include "agenticFabric.postgres.legacyFilter" (list "p.proowner" "n.nspname" "p.oid" "pg_proc") }} \gexec
  SELECT count(*) AS third_party FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname NOT IN ('pg_catalog','information_schema') AND n.nspname NOT LIKE 'pg\_%' AND c.relowner NOT IN (SELECT oid FROM pg_roles WHERE rolname IN (current_user, :'svc')) \gset
  \echo 'agenticFabric: objects owned by other roles left unchanged:' :third_party
\endif
SELECT format('ALTER DATABASE %I OWNER TO %I', :'db', :'svc') WHERE (SELECT datdba FROM pg_database WHERE datname = current_database()) <> (SELECT oid FROM pg_roles WHERE rolname = :'svc') \gexec
SELECT format('GRANT USAGE, CREATE ON SCHEMA public TO %I', :'svc') WHERE EXISTS (SELECT 1 FROM pg_namespace WHERE nspname = 'public') AND NOT has_schema_privilege(:'svc', 'public', 'CREATE') \gexec
SELECT format('CREATE EXTENSION IF NOT EXISTS %I', e) FROM unnest(string_to_array(:'extensions', ',')) e WHERE e <> '' \gexec
SQL
fi
echo "agenticFabric: provisioning done"
{{- end -}}

{{/*
Resolve one authorization.certs entry to its Secret name.
tpl runs on the RAW value first (so "{{ .Release.Name }}" works), then the
result is trimmed. Callers add `| lower` only where a DNS label is needed
(volume name, file name, subPath); secretName keeps the un-lowered result.
Extra tpl variable: .unofullname (= uno.fullname, i.e. the engine fullname).
Usage: include "agenticFabric.hclauthorization.secretName" (list $ctx $key $value)
Args: list of (root context, certs key, raw value).
Returns: the trimmed, tpl-rendered Secret name.
Raises: fail on an empty/null value or one that renders to an empty string.
*/}}
{{- define "agenticFabric.hclauthorization.secretName" -}}
{{- $ctx := index . 0 -}}{{- $key := index . 1 -}}{{- $raw := index . 2 -}}
{{- if not $raw -}}
{{- fail (printf "authorization.certs.%s must be a non-empty Secret name" $key) -}}
{{- end -}}
{{- /* ✅ tpl before lower keeps template code intact; ❌ lower-then-tpl (old) broke {{ .Release.Name }} */ -}}
{{- $tplCtx := merge (dict "unofullname" (include "uno.fullname" $ctx)) $ctx -}}
{{- $name := tpl (toString $raw) $tplCtx | trim -}}
{{- if not $name -}}
{{- fail (printf "authorization.certs.%s rendered to an empty Secret name" $key) -}}
{{- end -}}
{{- $name -}}
{{- end -}}

{{/*
Env per authorization.certs key -> /authcert/<secret>_<idx>.crt (idx = sorted key order).
Args: root context. Returns: YAML list items (starts with a newline) or nothing.
*/}}
{{- define "agenticFabric.hclauthorization.env" -}}
{{- $ctx := . -}}
{{- if .Values.authorization.certs }}
{{- $idx := 0 -}}
{{- range $key, $value := .Values.authorization.certs }}
{{- $val := include "agenticFabric.hclauthorization.secretName" (list $ctx $key $value) | lower }}
- name: {{ $key }}
  value: /authcert/{{ $val }}_{{ $idx }}.crt
{{- $idx = add $idx 1 }}
{{- end }}
{{- end }}
{{- end -}}

{{/*
One subPath mount per key (all keys may share one volume).
Args: root context. Returns: YAML list items (starts with a newline) or nothing.
*/}}
{{- define "agenticFabric.hclauthorization.volumeMount" -}}
{{- $ctx := . -}}
{{- if .Values.authorization.certs }}
{{- $idx := 0 -}}
{{- range $key, $value := .Values.authorization.certs }}
{{- $val := include "agenticFabric.hclauthorization.secretName" (list $ctx $key $value) | lower }}
- name: {{ $val }}-cert-volume
  mountPath: /authcert/{{ $val }}_{{ $idx }}.crt
  subPath: {{ $val }}.crt
  readOnly: true
{{- $idx = add $idx 1 -}}
{{- end }}
{{- end }}
{{- end -}}

{{/*
One volume per distinct (lowered) Secret name, tls.crt only (dedup: several keys may share a Secret).
Args: root context. Returns: YAML list items (starts with a newline) or nothing.
*/}}
{{- define "agenticFabric.hclauthorization.volume" -}}
{{- $ctx := . -}}
{{- if .Values.authorization.certs }}
{{- $seen := dict -}}
{{- range $key, $value := .Values.authorization.certs -}}
{{- $secret := include "agenticFabric.hclauthorization.secretName" (list $ctx $key $value) -}}
{{- $val := lower $secret -}}
{{- if not (hasKey $seen $val) }}
- name: {{ $val }}-cert-volume
  secret:
    defaultMode: 0644
    secretName: {{ $secret | quote }}
    items:
    - key: tls.crt
      path: {{ $val }}.crt
{{- $_ := set $seen $val true -}}
{{- end }}
{{- end }}
{{- end }}
{{- end -}}

{{- define "uno.fullname" -}}
{{- $name := default .Release.Name .Values.nameOverride -}}
{{- printf "%s"  $name | trunc 42 | trimSuffix "-" -}}
{{- end -}}

{{/*
Name of the Fabric system-token JWT Secret/Certificate.
Fails fast when systemJwt.useCustomizedCert is true but certSecretName is
empty, mirroring agenticFabric.sensitiveConfigSecretName's guard above --
without this, deployments would mount a Secret that nothing creates and
pods would hang in ContainerCreating.
*/}}
{{- define "agenticFabric.systemJwt.cert.name" -}}
{{- if .Values.systemJwt.useCustomizedCert }}
{{- if not .Values.systemJwt.certSecretName }}
{{- fail "systemJwt.certSecretName is required when systemJwt.useCustomizedCert is true" }}
{{- end }}
{{- tpl .Values.systemJwt.certSecretName . }}
{{- else if .Values.systemJwt.certSecretName }}
{{- tpl .Values.systemJwt.certSecretName . }}
{{- else }}
{{- printf "%s-%s" (include "agenticFabric.fullname" .) "asap-system-jwt" | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{/*
Name of the cert-manager Issuer used to sign the Fabric system-token
Certificate. When systemJwt.issuerName is set, references that
operator-supplied Issuer instead of the self-signed one this chart creates.
*/}}
{{- define "agenticFabric.systemJwt.issuer.name" -}}
{{- if .Values.systemJwt.issuerName }}
{{- tpl .Values.systemJwt.issuerName . }}
{{- else }}
{{- printf "%s-%s" (include "agenticFabric.fullname" .) "asap-system-issuer" | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{/*
Volume for the Fabric system-token JWT Secret (tls.crt + tls.key), mounted
whole (not single-key subPath, unlike agenticFabric.hclauthorization.volume)
so both the public cert and private key are available at /security/jwt.
SIGNER pods only; verify-only pods use agenticFabric.systemJwt.verifyVolume.
Renders nothing when systemJwt.enabled is false.
*/}}
{{- define "agenticFabric.systemJwt.volume" -}}
{{- if .Values.systemJwt.enabled }}
- name: asap-system-jwt-vol
  secret:
    defaultMode: {{ .Values.systemJwt.defaultMode | default 0444 }}
    secretName: {{ include "agenticFabric.systemJwt.cert.name" . | quote }}
{{- end }}
{{- end -}}

{{/*
Verification-only volume for pods that check, but never mint, system tokens:
same name/mountPath as agenticFabric.systemJwt.volume so volumeMounts is shared,
but only tls.crt is projected (tls.key never reaches the pod).
*/}}
{{- define "agenticFabric.systemJwt.verifyVolume" -}}
{{- if .Values.systemJwt.enabled }}
- name: asap-system-jwt-vol
  secret:
    defaultMode: {{ .Values.systemJwt.defaultMode | default 0444 }}
    secretName: {{ include "agenticFabric.systemJwt.cert.name" . | quote }}
    items:
      - key: tls.crt
        path: tls.crt
{{- end }}
{{- end -}}

{{/*
VolumeMount for the Fabric system-token JWT Secret. Fixed literal mountPath
/security/jwt to match asap-platform's docker-compose bind mount -- do not
parameterise (see plan's "Path convention" design note).
*/}}
{{- define "agenticFabric.systemJwt.volumeMounts" -}}
{{- if .Values.systemJwt.enabled }}
- name: asap-system-jwt-vol
  mountPath: /security/jwt
  readOnly: true
{{- end }}
{{- end -}}

{{/* Verification cert env only (every fabric pod). */}}
{{- define "agenticFabric.systemJwt.verifyEnv" -}}
{{- if .Values.systemJwt.enabled }}
- name: HCL_AUTHORIZATION_ASAP_SYSTEM
  value: "/security/jwt/tls.crt"
{{- end }}
{{- end -}}

{{/*
Signer-pod env: verification cert (HCL_AUTHORIZATION_ASAP_SYSTEM, tls.crt) plus
the signing key (JWT_SYSTEM_PRIVATE_KEY_PATH, tls.key) and TTL. Both paths are
literal, matching asap-platform/.env.template:220-221. Rendered output is
unchanged from before; verify-only pods use agenticFabric.systemJwt.verifyEnv.
*/}}
{{- define "agenticFabric.systemJwt.env" -}}
{{- if .Values.systemJwt.enabled }}
{{- include "agenticFabric.systemJwt.verifyEnv" . }}
- name: JWT_SYSTEM_PRIVATE_KEY_PATH
  value: "/security/jwt/tls.key"
- name: JWT_SYSTEM_TOKEN_TTL_SECONDS
  value: {{ .Values.systemJwt.tokenTtlSeconds | default 3600 | quote }}
{{- end }}
{{- end -}}

{{/* ---- Agentic AI Builder system-token trust (verification only) ---- */}}

{{/*
"true" when fabric pods must trust Agentic AI Builder system tokens, else "".
authorization.builderSystemJwt.enabled: auto (follow global.enableAgenticAIBuilder) | true | false.
Raises: fail on any other value.
*/}}
{{- define "agenticFabric.builderJwt.enabled" -}}
{{- $cfg := (.Values.authorization | default dict).builderSystemJwt | default dict -}}
{{- $mode := "auto" -}}
{{- if hasKey $cfg "enabled" -}}{{- $mode = toString $cfg.enabled -}}{{- end -}}
{{- if eq $mode "auto" -}}
{{- $global := .Values.global | default dict -}}
{{- if eq (toString $global.enableAgenticAIBuilder) "true" -}}true{{- end -}}
{{- else if eq $mode "true" -}}true
{{- else if ne $mode "false" -}}
{{- fail (printf "authorization.builderSystemJwt.enabled must be auto, true or false (got %q)" $mode) -}}
{{- end -}}
{{- end -}}

{{/*
Builder JWT Secret name (tpl'd; .unofullname available). Must equal
agenticbuilder.jwt.cert.name (<builder fullname>-ab-jwt) and live in this namespace.
Raises: fail when empty.
*/}}
{{- define "agenticFabric.builderJwt.secretName" -}}
{{- $cfg := (.Values.authorization | default dict).builderSystemJwt | default dict -}}
{{- $name := "" -}}
{{- if $cfg.secretName -}}
{{- $name = tpl (toString $cfg.secretName) (merge (dict "unofullname" (include "uno.fullname" .)) .) | trim -}}
{{- end -}}
{{- if not $name -}}
{{- fail "authorization.builderSystemJwt.secretName is required when builder system-token trust is enabled" -}}
{{- end -}}
{{- $name -}}
{{- end -}}

{{/*
Builder cert volume: tls.crt ONLY (verification).
✅ Directory mount (no subPath) so cert-manager rotations propagate;
❌ whole-Secret mount rejected: it would project the builder private key.
*/}}
{{- define "agenticFabric.builderJwt.volume" -}}
{{- if include "agenticFabric.builderJwt.enabled" . }}
- name: agentic-ab-jwt-verify
  secret:
    defaultMode: 0444
    secretName: {{ include "agenticFabric.builderJwt.secretName" . | quote }}
    items:
      - key: tls.crt
        path: tls.crt
{{- end }}
{{- end -}}

{{/* Builder cert mount (directory mount, no subPath). */}}
{{- define "agenticFabric.builderJwt.volumeMount" -}}
{{- if include "agenticFabric.builderJwt.enabled" . }}
- name: agentic-ab-jwt-verify
  mountPath: /jwt/agenticbuilder
  readOnly: true
{{- end }}
{{- end -}}

{{/* Same literal path builder pods use (agenticbuilder common-config.yaml:120). */}}
{{- define "agenticFabric.builderJwt.env" -}}
{{- if include "agenticFabric.builderJwt.enabled" . }}
- name: HCL_AUTHORIZATION_AGENTIC_AI_BUILDER_SYSTEM
  value: "/jwt/agenticbuilder/tls.crt"
{{- end }}
{{- end -}}

{{/*
Service-token authorization material for ONE fabric pod. Every fabric Deployment
includes each of these exactly once; do not include the sub-helpers directly.
Usage:
  volumes:      {{- include "agenticFabric.authorization.volumes"      (dict "ctx" . "signsSystemJwt" false) | nindent 8 }}
  env:          {{- include "agenticFabric.authorization.env"          (dict "ctx" . "signsSystemJwt" false) | nindent 12 }}
  volumeMounts: {{- include "agenticFabric.authorization.volumeMounts" (dict "ctx" . "signsSystemJwt" false) | nindent 12 }}
signsSystemJwt=true ONLY for pods that mint asap-system tokens (they get tls.key +
JWT_SYSTEM_PRIVATE_KEY_PATH); false = verification cert only. Required on purpose
so a new pod cannot silently inherit the private key or silently miss the cert.
Args: dict with "ctx" (root context) and "signsSystemJwt" (bool).
Raises: fail when the dict shape is wrong or certs collide with chart-set env vars.
*/}}
{{- define "agenticFabric.authorization.args" -}}
{{- if not (and (kindIs "map" .) (hasKey . "ctx") (hasKey . "signsSystemJwt")) -}}
{{- fail "agenticFabric.authorization.*: call with (dict \"ctx\" . \"signsSystemJwt\" true|false)" -}}
{{- end -}}
{{- end -}}

{{- define "agenticFabric.authorization.volumes" -}}
{{- include "agenticFabric.authorization.args" . -}}
{{- $ctx := .ctx -}}
{{- include "agenticFabric.hclauthorization.volume" $ctx -}}
{{- if .signsSystemJwt -}}
{{- include "agenticFabric.systemJwt.volume" $ctx -}}
{{- else -}}
{{- include "agenticFabric.systemJwt.verifyVolume" $ctx -}}
{{- end -}}
{{- include "agenticFabric.builderJwt.volume" $ctx -}}
{{- end -}}

{{- define "agenticFabric.authorization.volumeMounts" -}}
{{- include "agenticFabric.authorization.args" . -}}
{{- $ctx := .ctx -}}
{{- include "agenticFabric.hclauthorization.volumeMount" $ctx -}}
{{- include "agenticFabric.systemJwt.volumeMounts" $ctx -}}
{{- include "agenticFabric.builderJwt.volumeMount" $ctx -}}
{{- end -}}

{{- define "agenticFabric.authorization.env" -}}
{{- include "agenticFabric.authorization.args" . -}}
{{- $ctx := .ctx -}}
{{- $certs := $ctx.Values.authorization.certs | default dict -}}
{{- /* Duplicate env names would silently be "last wins"; fail instead. */ -}}
{{- if and $ctx.Values.systemJwt.enabled (hasKey $certs "HCL_AUTHORIZATION_ASAP_SYSTEM") -}}
{{- fail "authorization.certs.HCL_AUTHORIZATION_ASAP_SYSTEM conflicts with systemJwt (set by the chart); remove it or set systemJwt.enabled=false" -}}
{{- end -}}
{{- if and (include "agenticFabric.builderJwt.enabled" $ctx) (hasKey $certs "HCL_AUTHORIZATION_AGENTIC_AI_BUILDER_SYSTEM") -}}
{{- fail "authorization.certs.HCL_AUTHORIZATION_AGENTIC_AI_BUILDER_SYSTEM conflicts with authorization.builderSystemJwt; remove it or set builderSystemJwt.enabled=false" -}}
{{- end -}}
{{- include "agenticFabric.hclauthorization.env" $ctx -}}
{{- if .signsSystemJwt -}}
{{- include "agenticFabric.systemJwt.env" $ctx -}}
{{- else -}}
{{- include "agenticFabric.systemJwt.verifyEnv" $ctx -}}
{{- end -}}
{{- include "agenticFabric.builderJwt.env" $ctx -}}
{{- end -}}

{{/* ==================================================================
     Internal HTTPS (tls.*) helpers.
     Every helper that emits volumes/mounts/env/names renders nothing when
     certificates.enabled is false, except listenerEnv/probes/scheme/portName/
     containerPort/internalURL, which must still describe the plain-HTTP
     fallback so certificates.enabled=false renders a working pod.
     ================================================================== */}}

{{/*
Resource name "<fullname>-<suffix>". The fullname is truncated first so the
suffix is never cut off (truncating the joined string would make the CA and
leaf names collide for long release names). Never uses `default` on a literal
containing template actions (agenticbuilder certificates-issuer.yaml:27 does,
which renders `{{ $fullname }}` verbatim).
Usage: {{ include "agenticFabric.tls.name" (list . "fabric-tls") }}
*/}}
{{- define "agenticFabric.tls.name" -}}
{{- $ctx := index . 0 -}}
{{- $suffix := index . 1 -}}
{{- $max := sub 62 (len $suffix) | int -}}
{{- printf "%s-%s" (include "agenticFabric.fullname" $ctx | trunc $max | trimSuffix "-") $suffix -}}
{{- end -}}

{{/*
Name of the leaf Secret/Certificate (tls.crt, tls.key, ca.crt). Fails fast when
useCustomizedCert is true without certSecretName: otherwise pods would mount a
Secret nothing creates and hang in ContainerCreating (same guard as
agenticFabric.systemJwt.cert.name).
*/}}
{{- define "agenticFabric.tls.cert.name" -}}
{{- if .Values.certificates.useCustomizedCert }}
{{- if not .Values.certificates.certSecretName }}
{{- fail "certificates.certSecretName is required when certificates.useCustomizedCert is true" }}
{{- end }}
{{- tpl .Values.certificates.certSecretName . }}
{{- else if .Values.certificates.certSecretName }}
{{- tpl .Values.certificates.certSecretName . }}
{{- else }}
{{- include "agenticFabric.tls.name" (list . "fabric-tls") }}
{{- end }}
{{- end }}

{{/* Secret holding the CA keypair: the operator's (caPairSecretName) or the chart-created one. */}}
{{- define "agenticFabric.tls.ca.secret.name" -}}
{{- if .Values.certificates.caPairSecretName }}
{{- tpl .Values.certificates.caPairSecretName . }}
{{- else }}
{{- include "agenticFabric.tls.name" (list . "fabric-ca") }}
{{- end }}
{{- end }}

{{/* Issuer that signs the leaf: the operator's (issuerName) or the chart's CA Issuer. */}}
{{- define "agenticFabric.tls.issuer.name" -}}
{{- if .Values.certificates.issuerName }}
{{- tpl .Values.certificates.issuerName . }}
{{- else }}
{{- include "agenticFabric.tls.name" (list . "fabric-ca-issuer") }}
{{- end }}
{{- end }}

{{/* selfSigned Issuer that bootstraps the CA Certificate. */}}
{{- define "agenticFabric.tls.selfsigned.name" -}}
{{- include "agenticFabric.tls.name" (list . "fabric-selfsigned-issuer") }}
{{- end }}

{{/* URL scheme, port name and container port. The fallback is the plain-HTTP port (certificates.enabled=false). */}}
{{- define "agenticFabric.scheme" -}}
{{- if .Values.certificates.enabled }}https{{ else }}http{{ end }}
{{- end -}}

{{- define "agenticFabric.portName" -}}
{{- if .Values.certificates.enabled }}https{{ else }}http{{ end }}
{{- end -}}

{{/* Usage: {{ include "agenticFabric.containerPort" (list . 8000) }} */}}
{{- define "agenticFabric.containerPort" -}}
{{- $ctx := index . 0 -}}
{{- if $ctx.Values.certificates.enabled }}8443{{ else }}{{ index . 1 }}{{ end }}
{{- end -}}

{{/*
In-cluster URL of a fabric service: <scheme>://<fullname>-<name>:<port>.
Usage: {{ include "agenticFabric.internalURL" (list . "guardrail") }}
(second arg is the top-level values key: policyManager, guardrail, memory, eval)
*/}}
{{- define "agenticFabric.internalURL" -}}
{{- $ctx := index . 0 -}}
{{- $svc := index $ctx.Values (index . 1) -}}
{{- $scheme := ternary "https" "http" $ctx.Values.certificates.enabled -}}
{{- printf "%s://%s-%s:%s" $scheme (include "agenticFabric.fullname" $ctx) $svc.name (toString $svc.port) -}}
{{- end -}}

{{/*
certificates.fabricAdditionalCASecrets, normalised to a list of {secretName, secretKey, path}.
Accepts the same entry formats as agenticbuilder's common.truststore.agenticAdditionalCASecrets:
  - "my-ca-secret"                                  -> key ca.crt
  - {secretName: my-ca-secret, secretKey: root.pem} -> secretKey optional, defaults to ca.crt
secretName and secretKey go through tpl. Each CA is projected flat as /ca/<secretName>.crt:
the bff/simple-ui loaders read only top-level *.crt/*.pem (common_client walks subdirectories,
so flat works for both). Fails on a name that would collide with the fabric ca.crt or with
another entry, because duplicate projected paths are only rejected by the API server at apply.
Returns YAML ({items: [...]}); use with fromYaml.
*/}}
{{- define "agenticFabric.tls.additionalCAs" -}}
{{- $items := list -}}
{{- $seen := dict "ca" "the fabric internal CA (ca.crt)" -}}
{{- range (.Values.certificates.fabricAdditionalCASecrets | default list) -}}
  {{- $name := "" -}}{{- $key := "ca.crt" -}}
  {{- if kindIs "string" . -}}
    {{- $name = tpl . $ -}}
  {{- else if and (kindIs "map" .) (hasKey . "secretName") -}}
    {{- $name = tpl (toString .secretName) $ -}}
    {{- if .secretKey }}{{- $key = tpl (toString .secretKey) $ -}}{{- end -}}
  {{- else -}}
    {{- fail "certificates.fabricAdditionalCASecrets entries must be a string or an object with secretName (and optional secretKey)" -}}
  {{- end -}}
  {{- if not $name -}}
    {{- fail "certificates.fabricAdditionalCASecrets: secretName must not be empty" -}}
  {{- end -}}
  {{- if hasKey $seen $name -}}
    {{- fail (printf "certificates.fabricAdditionalCASecrets: %q collides with %s (projected as /ca/%s.crt)" $name (get $seen $name) $name) -}}
  {{- end -}}
  {{- $_ := set $seen $name "another fabricAdditionalCASecrets entry" -}}
  {{- $items = append $items (dict "secretName" $name "secretKey" $key "path" (printf "%s.crt" $name)) -}}
{{- end -}}
{{- toYaml (dict "items" $items) -}}
{{- end -}}

{{/* "true" when /ca must be mounted: internal TLS on, or any additional CA configured. */}}
{{- define "agenticFabric.tls.trustEnabled" -}}
{{- if or .Values.certificates.enabled (.Values.certificates.fabricAdditionalCASecrets | default list) }}true{{ end -}}
{{- end -}}

{{/*
Volumes: the whole leaf Secret at /https (tls.crt + tls.key, only when certificates.enabled)
and the /ca trust volume. Directory mounts, never subPath: subPath mounts do not receive
Secret updates (renewals).
*/}}
{{- define "agenticFabric.tls.volumes" -}}
{{- if .Values.certificates.enabled }}
- name: fabric-tls
  secret:
    defaultMode: {{ .Values.certificates.defaultMode | default 0444 }}
    secretName: {{ include "agenticFabric.tls.cert.name" . | quote }}
{{- end }}
{{- include "agenticFabric.tls.caVolume" . }}
{{- end -}}

{{/*
The /ca trust volume, also used alone by client-only pods (eval-worker).
A projected volume: ca.crt from the fabric leaf Secret (when certificates.enabled) plus
<secretName>.crt per certificates.fabricAdditionalCASecrets entry. Renders nothing when neither applies.
*/}}
{{- define "agenticFabric.tls.caVolume" -}}
{{- if include "agenticFabric.tls.trustEnabled" . }}
- name: fabric-ca
  projected:
    defaultMode: {{ .Values.certificates.defaultMode | default 0444 }}
    sources:
{{- if .Values.certificates.enabled }}
      - secret:
          name: {{ include "agenticFabric.tls.cert.name" . | quote }}
          items:
            - key: ca.crt
              path: ca.crt
{{- end }}
{{- range (include "agenticFabric.tls.additionalCAs" . | fromYaml).items }}
      - secret:
          name: {{ .secretName | quote }}
          items:
            - key: {{ .secretKey | quote }}
              path: {{ .path }}
{{- end }}
{{- end }}
{{- end -}}

{{- define "agenticFabric.tls.volumeMounts" -}}
{{- if .Values.certificates.enabled }}
- name: fabric-tls
  mountPath: /https
  readOnly: true
{{- end }}
{{- include "agenticFabric.tls.caVolumeMount" . }}
{{- end -}}

{{- define "agenticFabric.tls.caVolumeMount" -}}
{{- if include "agenticFabric.tls.trustEnabled" . }}
- name: fabric-ca
  mountPath: /ca
  readOnly: true
{{- end }}
{{- end -}}

{{/*
Client-side trust: the common_client TrustStore (and the bff/simple-ui helpers) load every
PEM in this folder on top of the system roots. Injected wherever /ca is mounted
(certificates.enabled or certificates.fabricAdditionalCASecrets).
*/}}
{{- define "agenticFabric.tls.trustEnv" -}}
{{- if include "agenticFabric.tls.trustEnabled" . }}
- name: TRUSTSTORE_CA_FOLDER_PATH
  value: "/ca"
- name: TRUSTSTORE_VERIFY_HOSTNAME
  value: "true"
{{- end }}
{{- end -}}

{{/*
Listener env read by serve-listener.sh as <PREFIX>NAME (same contract as compose).
Renders ENABLE_HTTPS=false + HTTP_PORT when certificates.enabled is false, because the image
default is HTTPS and would otherwise crashloop without certificates.
Usage: {{ include "agenticFabric.tls.listenerEnv" (dict "ctx" . "prefix" "MEMORY_" "httpPort" 8000) }}
*/}}
{{- define "agenticFabric.tls.listenerEnv" -}}
{{- $p := .prefix -}}
{{- if .ctx.Values.certificates.enabled }}
- name: {{ $p }}ENABLE_HTTPS
  value: "true"
- name: {{ $p }}HTTPS_PORT
  value: "8443"
- name: {{ $p }}HTTP_PORT
  value: {{ .httpPort | quote }}
- name: {{ $p }}SSL_CERTFILE
  value: "/https/tls.crt"
- name: {{ $p }}SSL_KEYFILE
  value: "/https/tls.key"
{{- else }}
- name: {{ $p }}ENABLE_HTTPS
  value: "false"
- name: {{ $p }}HTTP_PORT
  value: {{ .httpPort | quote }}
{{- end }}
{{- end -}}

{{/*
startup/readiness/liveness httpGet probes on the named port. The kubelet does not verify
the certificate for HTTPS httpGet probes, so no CA/SAN is needed for them.
Args: ctx, path (startup + liveness), readinessPath (optional; defaults to path, e.g. frontend-bff
serves /health/readiness, audit serves /ready while startup/liveness use /ping).
Usage: {{ include "agenticFabric.probes" (dict "ctx" . "path" "/health") }}
       {{ include "agenticFabric.probes" (dict "ctx" . "path" "/ping" "readinessPath" "/ready") }}
*/}}
{{- define "agenticFabric.probes" -}}
{{- $ctx := .ctx -}}
{{- $scheme := upper (include "agenticFabric.scheme" $ctx) -}}
{{- $port := include "agenticFabric.portName" $ctx -}}
{{- $p := $ctx.Values.probes -}}
{{- $paths := dict "startup" .path "readiness" (.readinessPath | default .path) "liveness" .path -}}
{{- range $name, $key := dict "startupProbe" "startup" "readinessProbe" "readiness" "livenessProbe" "liveness" }}
{{ $name }}:
  httpGet:
    path: {{ index $paths $key }}
    port: {{ $port }}
    scheme: {{ $scheme }}
  periodSeconds: {{ (index $p $key).periodSeconds }}
  failureThreshold: {{ (index $p $key).failureThreshold }}
  timeoutSeconds: {{ $p.timeoutSeconds }}
{{- end }}
{{- end -}}

{{/*
Ingress `annotations:` block of the frontend-bff Ingress (kept as a helper for future Ingresses).
User values (ingress.annotations) always win. For ingressClassName "nginx" with
certificates.enabled, nginx.ingress.kubernetes.io/backend-protocol: "HTTPS" is added unless the
user already set that key (a duplicate key would be invalid YAML). nginx does not verify the pod
certificate by default (proxy-ssl-verify off): the hop is encrypted, not authenticated. Other
controllers need their own backend-TLS setting. Renders nothing when the map ends up empty.
Usage: {{- include "agenticFabric.ingressAnnotations" . | nindent 2 }}
*/}}
{{- define "agenticFabric.ingressAnnotations" -}}
{{- $annotations := deepCopy (.Values.ingress.annotations | default dict) -}}
{{- if and .Values.certificates.enabled (eq (.Values.ingress.ingressClassName | default "") "nginx") (not (hasKey $annotations "nginx.ingress.kubernetes.io/backend-protocol")) -}}
{{- $_ := set $annotations "nginx.ingress.kubernetes.io/backend-protocol" "HTTPS" -}}
{{- end -}}
{{- if $annotations }}
annotations:
  {{- range $k, $v := $annotations }}
  {{ $k }}: {{ $v | toString | quote }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Public hostname of the LiteLLM AI gateway (no scheme).
Args: root context (.).
Returns: tpl(config.aiGateway.ingressHost), else tpl("litellm" + baseDomainName).
Why shared: frontend-bff advertises https://<this> as BFF_LITELLM_PUBLIC_URL and the opt-in LiteLLM
Route uses the same host, so the two cannot drift.
*/}}
{{- define "agenticFabric.aiGateway.publicHost" -}}
{{- tpl (toString (.Values.config.aiGateway.ingressHost | default (printf "litellm%s" (include "agenticFabric.baseDomainName" .)))) . -}}
{{- end -}}

{{/* ==================================================================
     OpenShift Routes (route.openshift.io/v1). Rendered only when the cluster serves that API.
     ================================================================== */}}

{{/*
Truthiness probe: are fabric OpenShift Routes in play at all?
Args: root context (.).
Returns: "true" iff the cluster serves route.openshift.io/v1 (.Capabilities.APIVersions; under
`helm template` pass `--api-versions route.openshift.io/v1`) AND routes.enabled is true; else "".
Why `and` with .Values.routes first: Go templates short-circuit `and`, so a parent that nulls the
whole routes block cannot trigger a nil-pointer error.
Why the capability gate: vanilla Kubernetes renders exactly what it rendered before this feature.
*/}}
{{- define "agenticFabric.routes.enabled" -}}
{{- if and (.Capabilities.APIVersions.Has "route.openshift.io/v1") .Values.routes .Values.routes.enabled }}true{{ end -}}
{{- end -}}

{{/*
Truthiness probe: does one specific Route render?
Args: list of (root context, route key) where key is one of frontendBFF | litellm | langfuse.
Returns: "true" iff routes are enabled, routes.<key>.enabled is true and the target component is
deployed (frontendBFF.enabled / litellm.enabled / bundled Langfuse enabled); else "".
Why component gating: a Route to a Service that is not rendered would be a dangling object.
*/}}
{{- define "agenticFabric.route.on" -}}
{{- $root := index . 0 -}}
{{- $key := index . 1 -}}
{{- if include "agenticFabric.routes.enabled" $root -}}
{{- if dig $key "enabled" false $root.Values.routes -}}
{{- if eq $key "frontendBFF" -}}{{- if $root.Values.frontendBFF.enabled }}true{{ end -}}
{{- else if eq $key "litellm" -}}{{- if $root.Values.litellm.enabled }}true{{ end -}}
{{- else if eq $key "langfuse" -}}{{- if include "agenticFabric.langfuse.enabled" $root }}true{{ end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
Effective TLS termination of the frontend-bff Route.
Args: root context (.).
Returns: lower-cased routes.frontendBFF.termination; when empty, "passthrough" if
certificates.enabled (backend speaks HTTPS) else "edge" (backend speaks plain HTTP).
Raises: nothing; the value is NOT validated here (see agenticFabric.routes.validate).
Why `default ""` before toString: `toString nil` yields "<nil>" (plan 001 convention).
*/}}
{{- define "agenticFabric.route.frontendBFF.termination" -}}
{{- $t := (dig "frontendBFF" "termination" "" .Values.routes) | default "" | toString | lower | trim -}}
{{- if $t -}}{{ $t }}
{{- else if .Values.certificates.enabled -}}passthrough
{{- else -}}edge{{- end -}}
{{- end -}}

{{/*
Explicit host of the frontend-bff Route.
Args: root context (.).
Returns: tpl(routes.frontendBFF.host), or "" so OpenShift generates the host.
Raises: nothing (a tpl error in the value itself would surface as a render error).
Why tpl: lets a values file use e.g. "{{ .Release.Name }}-bff.<domain>"; such a value cannot be
passed with --set (Helm's --set parser splits on commas and braces), so use a values file.
*/}}
{{- define "agenticFabric.route.frontendBFF.host" -}}
{{- tpl (toString ((dig "frontendBFF" "host" "" .Values.routes) | default "")) . -}}
{{- end -}}

{{/*
Extra leaf-certificate SAN contributed by the frontend-bff Route.
Args: root context (.).
Returns: the Route host iff the Route renders, is passthrough and has an explicit host; else "".
Why passthrough only: the client then validates the backend leaf directly, so the host must be a SAN.
With edge/reencrypt the router presents its own certificate and the leaf needs no extra name.
*/}}
{{- define "agenticFabric.route.frontendBFF.leafSAN" -}}
{{- if include "agenticFabric.route.on" (list . "frontendBFF") -}}
{{- if eq (include "agenticFabric.route.frontendBFF.termination" .) "passthrough" -}}
{{- include "agenticFabric.route.frontendBFF.host" . -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
Route `annotations:` block.
Args: list of (root context, the route's values map).
Returns: routes.annotations overlaid by the route's own annotations; plus
haproxy.router.openshift.io/timeout when `timeout` is set and that key is not already present
(user annotations win, same rule as ingressAnnotations; a duplicate key would be invalid YAML).
Renders nothing when the result is empty.
Raises: nothing (timeout format is checked by agenticFabric.routes.validate).
Why deepCopy: mergeOverwrite mutates its first argument and would otherwise change .Values.
Usage: {{- include "agenticFabric.route.annotations" (list . $r) | nindent 2 }}
*/}}
{{- define "agenticFabric.route.annotations" -}}
{{- $root := index . 0 -}}
{{- $rv := index . 1 -}}
{{- $a := deepCopy ($root.Values.routes.annotations | default dict) -}}
{{- $a = mergeOverwrite $a (deepCopy ($rv.annotations | default dict)) -}}
{{- $timeout := $rv.timeout | default "" | toString -}}
{{- if and $timeout (not (hasKey $a "haproxy.router.openshift.io/timeout")) -}}
{{- $_ := set $a "haproxy.router.openshift.io/timeout" $timeout -}}
{{- end -}}
{{- if $a }}
annotations:
  {{- range $k, $v := $a }}
  {{ $k }}: {{ $v | toString | quote }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Route values guard. Renders nothing.
Args: root context (.).
Raises: only when a Route would actually render (capability present and route enabled), so a
values file shared between OpenShift and vanilla Kubernetes never breaks the latter. Checks:
- frontendBFF termination is edge|passthrough|reencrypt (anything else would be silently ignored);
- certificates.enabled=true: edge is invalid (router would speak plain HTTP to the HTTPS listener);
- certificates.enabled=false: only edge is valid (backend is plain HTTP);
- reencrypt requires destinationCACertificate; any other termination must not set it;
- every enabled route's timeout matches ^[0-9]+(us|ms|s|m|h|d)?$.
- litellm route: the public host must contain a dot; langfuse route: nextauth.url is https with a host and no port.
Why fail instead of ignore: every rejected combination would otherwise render a Route that
OpenShift admits but that returns 503/TLS errors, or a value that is silently dropped.
Thread-safety: pure function of .Values and .Capabilities, no shared state.
*/}}
{{- define "agenticFabric.routes.validate" -}}
{{- if include "agenticFabric.routes.enabled" . -}}
{{- if include "agenticFabric.route.on" (list . "frontendBFF") -}}
{{- $t := include "agenticFabric.route.frontendBFF.termination" . -}}
{{- $ca := (dig "frontendBFF" "destinationCACertificate" "" .Values.routes) | default "" | toString | trim -}}
{{- if not (has $t (list "edge" "passthrough" "reencrypt")) -}}
{{- fail (printf "routes.frontendBFF.termination must be one of edge, passthrough, reencrypt (or empty for auto), got %q." $t) -}}
{{- end -}}
{{- if and (not .Values.certificates.enabled) (ne $t "edge") -}}
{{- fail (printf "routes.frontendBFF.termination=%s is invalid while certificates.enabled=false: the backend serves plain HTTP. Use edge (or leave it empty), or set certificates.enabled=true." $t) -}}
{{- end -}}
{{- if and .Values.certificates.enabled (eq $t "edge") -}}
{{- fail "routes.frontendBFF.termination=edge is invalid while certificates.enabled=true: the router would send plain HTTP to the HTTPS listener. Use passthrough or reencrypt, or set certificates.enabled=false." -}}
{{- end -}}
{{- if and (eq $t "reencrypt") (not $ca) -}}
{{- fail "routes.frontendBFF.destinationCACertificate is required when termination=reencrypt (without it the router would not trust the fabric CA). Get the CA with: oc get secret <FABRIC_CA_SECRET> -n <NAMESPACE> -o jsonpath='{.data.ca\\.crt}' | base64 -d. A bring-your-own CA (certificates.caPairSecretName) avoids the first-install chicken-and-egg." -}}
{{- end -}}
{{- if and $ca (ne $t "reencrypt") -}}
{{- fail (printf "routes.frontendBFF.destinationCACertificate is only valid with termination=reencrypt, got termination=%s. Remove it or set termination=reencrypt." $t) -}}
{{- end -}}
{{- end -}}
{{- if include "agenticFabric.route.on" (list . "litellm") -}}
{{- if not (contains "." (include "agenticFabric.aiGateway.publicHost" .)) -}}
{{- fail "routes.litellm.enabled=true needs a resolvable public host: set config.aiGateway.ingressHost, or a base domain (ingress.baseDomainName / global.baseDomainName) so the host becomes litellm<baseDomainName>." -}}
{{- end -}}
{{- end -}}
{{- if include "agenticFabric.route.on" (list . "langfuse") -}}
{{- $url := include "agenticFabric.langfuse.routeURL" . -}}
{{- $u := urlParse $url -}}
{{- if ne $u.scheme "https" -}}
{{- fail (printf "routes.langfuse.enabled=true requires langfuse.langfuse.nextauth.url to be an https:// URL (the Route terminates TLS at the router and the URL must equal the public URL), got %q." (toString .Values.langfuse.langfuse.nextauth.url)) -}}
{{- end -}}
{{- if or (not $u.host) (contains ":" $u.host) -}}
{{- fail (printf "routes.langfuse.enabled=true requires langfuse.langfuse.nextauth.url to have a host without a port (Route hosts cannot carry a port), got %q." (toString .Values.langfuse.langfuse.nextauth.url)) -}}
{{- end -}}
{{- end -}}
{{- range $key := list "frontendBFF" "litellm" "langfuse" -}}
{{- if include "agenticFabric.route.on" (list $ $key) -}}
{{- $timeout := (dig $key "timeout" "" $.Values.routes) | default "" | toString -}}
{{- if and $timeout (not (regexMatch "^[0-9]+(us|ms|s|m|h|d)?$" $timeout)) -}}
{{- fail (printf "routes.%s.timeout %q is invalid: use digits plus an optional unit (us, ms, s, m, h, d), e.g. \"120s\"." $key $timeout) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
Fail the render when the bundled LiteLLM would be deployed under a name that differs from the
gateway host that memory/guardrails/UnO are told to call (config.aiGateway.host).

Args: the root context (.).
Raises: fail on mismatch. Skipped when litellm.enabled is false (external gateway).
Why a helper, not a vendored-chart edit: litellm templates are values-only by rule.
*/}}
{{- define "agenticFabric.validateAIGateway" -}}
{{- if .Values.litellm.enabled -}}
{{- $fn := tpl (toString (.Values.litellm.fullnameOverride | default "")) . -}}
{{- $host := tpl (toString .Values.config.aiGateway.host) . -}}
{{- if ne $fn $host -}}
{{- fail (printf "litellm.fullnameOverride (%q) must equal config.aiGateway.host (%q) while litellm.enabled=true. Set both to the same value, or set litellm.enabled=false to use an external gateway." $fn $host) -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/* ==================================================================
     Quick-install prerequisites (dev only): bundled Langfuse + OPA.
     ================================================================== */}}

{{/*
Truthiness probe for the bundled Langfuse quick install.
Args: root context (.).
Returns: the string "true" when langfuse.enabled is set, otherwise an empty string
(use as `{{ if include "agenticFabric.langfuse.enabled" . }}`).
Why `and .Values.langfuse`: tolerates a parent that nulls the whole block.
*/}}
{{- define "agenticFabric.langfuse.enabled" -}}
{{- if and .Values.langfuse .Values.langfuse.enabled }}true{{ end -}}
{{- end -}}

{{/*
Name of the fabric-generated Langfuse Secret.
Args: root context (.).
Returns: the literal "langfuse-quickinstall".
Why a literal: the (non-tpl) Langfuse subchart values reference this name verbatim, so it
cannot depend on .Release.Name. Tradeoff: one quick-install Langfuse per namespace.
*/}}
{{- define "agenticFabric.langfuse.secretName" -}}langfuse-quickinstall{{- end -}}

{{/*
Name of the bundled Langfuse web Service.
Args: root context (.).
Returns: <langfuse.fullnameOverride>-web (a literal, never release-scoped; see langfuse.secretName).
Why a helper: langfuse.host and the Langfuse Route must target the same Service.
*/}}
{{- define "agenticFabric.langfuse.webServiceName" -}}
{{- printf "%s-web" .Values.langfuse.fullnameOverride -}}
{{- end -}}

{{/*
Langfuse base URL fed to LANGFUSE_HOST and LANGFUSE_BASE_URL.
Args: root context (.).
Returns: http://<langfuse.fullnameOverride>-web:<port> when the bundled Langfuse is enabled
("enabled wins": config.langfuseHost is ignored), otherwise tpl(config.langfuseHost).
The port is read with `dig` (default 3000) so it never depends on subchart value coalescing.
*/}}
{{- define "agenticFabric.langfuse.host" -}}
{{- if include "agenticFabric.langfuse.enabled" . -}}
{{- printf "http://%s:%v" (include "agenticFabric.langfuse.webServiceName" .) (dig "langfuse" "web" "service" "port" 3000 .Values.langfuse) -}}
{{- else -}}
{{- tpl (toString .Values.config.langfuseHost) . -}}
{{- end -}}
{{- end -}}

{{/*
Secret holding LANGFUSE_PUBLIC_KEY / LANGFUSE_SECRET_KEY for fabric consumers.
Args: root context (.).
Returns: the generated quick-install Secret when enabled, else the sensitive-config Secret.
Both Secrets use identical key names, so consumers only switch `name:`.
*/}}
{{- define "agenticFabric.langfuse.keysSecretName" -}}
{{- if include "agenticFabric.langfuse.enabled" . -}}{{ include "agenticFabric.langfuse.secretName" . }}
{{- else -}}{{ include "agenticFabric.sensitiveConfigSecretName" . }}{{- end -}}
{{- end -}}

{{/*
Langfuse values guard. Renders nothing.
Args: root context (.).
Raises: when langfuse.enabled and langfuse.fullnameOverride is empty (the web Service name is
derived from it).
*/}}
{{- define "agenticFabric.langfuse.validate" -}}
{{- if and (include "agenticFabric.langfuse.enabled" .) (not .Values.langfuse.fullnameOverride) -}}
{{- fail "langfuse.fullnameOverride must be set (literal) while langfuse.enabled=true; the fabric derives http://<fullnameOverride>-web:3000 from it." -}}
{{- end -}}
{{- end -}}

{{/*
Bundle server URL for the bundled OPA discovery service.
Args: root context (.).
Returns: tpl(opa.bundleServerUrl) when set, otherwise this release's policy-manager URL
(<scheme>://<fullname>-<name>:<policyManager.port>; https when certificates.enabled; the port is
policyManager.port, 8443 in the fabric chart defaults but 8000 in the umbrella values).
*/}}
{{- define "agenticFabric.opa.bundleServerURL" -}}
{{- if .Values.opa.bundleServerUrl -}}{{ tpl (toString .Values.opa.bundleServerUrl) . }}
{{- else -}}{{ include "agenticFabric.internalURL" (list . "policyManager") }}{{- end -}}
{{- end -}}

{{/*
Bundled-OPA values guard. Renders nothing; a no-op unless opa.enabled.
Args: root context (.).
Raises: when config.opa.host is not a DNS-1035 label (the Service is named after it), when
config.opa.schema is not http (the bundled OPA is plain HTTP), when there is neither a
policy-manager nor opa.bundleServerUrl. The OCI registry check (bundled Zot gone while
config.ociRegistry.host still targets it) lives in agenticFabric.agntcyDir.validate, because
policy-manager needs the registry even without OPA.
*/}}
{{- define "agenticFabric.opa.validate" -}}
{{- /* Always on: config.opa feeds LiteLLM LITELLM_OPA_BASE_URL and memory OPA_URL, which call the
OPA data API (/v1/data/...). policy-manager is only OPA's bundle/discovery server, it does not serve
that API; with opa.enabled the bundled OPA Service (named config.opa.host) would also collide with
the policy-manager Service and be shadowed by it. Matches the bare name and any <name>.<ns>... FQDN. */ -}}
{{- $opaHost := tpl (toString .Values.config.opa.host) . -}}
{{- $pmSvc := printf "%s-%s" (include "agenticFabric.fullname" .) (toString .Values.policyManager.name) -}}
{{- if or (eq $opaHost $pmSvc) (hasPrefix (printf "%s." $pmSvc) $opaHost) -}}
{{- fail (printf "config.opa.host (%q) is the policy-manager Service: policy-manager does not serve the OPA data API (it is only OPA's bundle/discovery server). Point config.opa at OPA itself (default host \"opa\", port 8181; with opa.enabled=true keep the default)." $opaHost) -}}
{{- end -}}
{{- if and .Values.opa .Values.opa.enabled -}}
{{- $host := tpl (toString .Values.config.opa.host) . -}}
{{- if not (regexMatch "^[a-z]([-a-z0-9]{0,61}[a-z0-9])?$" $host) -}}
{{- fail (printf "config.opa.host (%q) must be a bare Service name (DNS-1035 label) while opa.enabled=true: the bundled OPA Service is created with that name." $host) -}}
{{- end -}}
{{- if ne (tpl (toString .Values.config.opa.schema) .) "http" -}}
{{- fail "config.opa.schema must be \"http\" while opa.enabled=true (the bundled OPA serves plain HTTP)." -}}
{{- end -}}
{{- if and (not .Values.opa.bundleServerUrl) (not .Values.policyManager.enabled) -}}
{{- fail "opa.enabled=true needs policyManager.enabled=true or opa.bundleServerUrl (OPA discovery bundle server)." -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
policy-manager OCI registry TLS/auth env, derived from config.ociRegistry.
Args: root context (.).
Renders: POLICY_MANAGER_OCI_INSECURE ("true" for schema http, else "false"),
POLICY_MANAGER_OCI_TLS_VERIFY ("false" for http; config.ociRegistry.tlsVerify for https: true,
false or a CA bundle path), and, only when config.ociRegistry.auth.existingSecret is set,
POLICY_MANAGER_OCI_AUTH_USERNAME / _PASSWORD as secretKeyRef (never plaintext).
*/}}
{{- define "agenticFabric.ociRegistry.policyManagerEnv" -}}
{{- $reg := .Values.config.ociRegistry -}}
{{- $http := eq (lower (tpl (toString $reg.schema) .)) "http" -}}
{{- $verify := "false" -}}
{{- if not $http -}}{{- $verify = ternary "true" (toString $reg.tlsVerify) (kindIs "invalid" $reg.tlsVerify) -}}{{- end -}}
- name: POLICY_MANAGER_OCI_INSECURE
  value: {{ ternary "true" "false" $http | quote }}
- name: POLICY_MANAGER_OCI_TLS_VERIFY
  value: {{ $verify | quote }}
{{- $auth := $reg.auth | default dict -}}
{{- with $auth.existingSecret }}
- name: POLICY_MANAGER_OCI_AUTH_USERNAME
  valueFrom:
    secretKeyRef:
      name: {{ tpl (toString .) $ | quote }}
      key: {{ $auth.usernameKey | default "username" | quote }}
- name: POLICY_MANAGER_OCI_AUTH_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ tpl (toString .) $ | quote }}
      key: {{ $auth.passwordKey | default "password" | quote }}
{{- end }}
{{- end -}}

{{/*
AGNTCY (dir apiserver + nested Zot) values guard. Renders nothing; a no-op unless
agntcyDir.enabled is false.
Args: root context (.).
Raises: when agntcyDir.enabled=false but config.ociRegistry.host is still the bundled Zot
(<release>-agntcy-zot) or config.agntcy.host is still the bundled apiserver
(<release>-agntcy-apiserver): neither Service exists then, and policy-manager, OPA (via
discovery), frontend-bff would point at nothing.
*/}}
{{- define "agenticFabric.agntcyDir.validate" -}}
{{- $on := dig "enabled" true (.Values.agntcyDir | default dict) -}}
{{- if not $on -}}
{{- if eq (tpl (toString .Values.config.ociRegistry.host) .) (printf "%s-agntcy-zot" .Release.Name) -}}
{{- fail "agntcyDir.enabled=false removes the bundled Zot: point config.ociRegistry (schema/host/port) at an external OCI registry (needs an OCI registry for policy bundles and AGNTCY records)." -}}
{{- end -}}
{{- if eq (tpl (toString .Values.config.agntcy.host) .) (printf "%s-agntcy-apiserver" .Release.Name) -}}
{{- fail "agntcyDir.enabled=false removes the bundled dir apiserver: point config.agntcy.host (schema/port) at an external AGNTCY apiserver." -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/* ==================================================================
     OIDC: ONE input (config.oidc.issuerUrl), everything else derived.
     ================================================================== */}}

{{/*
Normalised OIDC issuer URL: the single source for every fabric OIDC consumer.

Args: root context (.).
Returns: config.oidc.issuerUrl, tpl-rendered once (root context), trimmed, without a trailing "/".
Raises: fail via `required` when issuerUrl is empty or missing.
Why strip the trailing "/": the discovery URL is issuer + "/.well-known/openid-configuration"
(OIDC Discovery), so a trailing slash would produce "//". The real `iss` claim must not end in "/"
either (it must match byte-for-byte), so a provider that does must be fixed at the IdP.
Why a named helper and not a tpl chain in values: one normalisation point, no value is re-templated
more than once, and overlays that override only issuerUrl cannot desync the derived URLs.
*/}}
{{- define "agenticFabric.oidc.issuerUrl" -}}
{{- $o := .Values.config.oidc | default dict -}}
{{- tpl (toString (required "config.oidc.issuerUrl is required" $o.issuerUrl)) . | trim | trimSuffix "/" -}}
{{- end -}}

{{/*
OIDC token endpoint.

Args: root context (.).
Returns: config.oidc.tokenUrl (tpl-rendered) when set, else "<issuer>/protocol/openid-connect/token".
The derived path follows the realm-style layout of this IdP family; set tokenUrl for any other IdP.
Raises: fail via `required` (through the issuer helper) when issuerUrl is empty.
*/}}
{{- define "agenticFabric.oidc.tokenUrl" -}}
{{- $o := .Values.config.oidc | default dict -}}
{{- if $o.tokenUrl -}}{{ tpl (toString $o.tokenUrl) . | trim }}
{{- else -}}{{ printf "%s/protocol/openid-connect/token" (include "agenticFabric.oidc.issuerUrl" .) }}{{- end -}}
{{- end -}}

{{/*
OIDC discovery document URL (OIDC Discovery: issuer + "/.well-known/openid-configuration").

Args: root context (.).
Returns: the URL string. Raises: as agenticFabric.oidc.issuerUrl.
*/}}
{{- define "agenticFabric.oidc.discoveryUrl" -}}
{{- printf "%s/.well-known/openid-configuration" (include "agenticFabric.oidc.issuerUrl" .) -}}
{{- end -}}

{{/*
JSON list string for LITELLM_AUTH_JWT_AGENTICBUILDER_ISSUERS: [issuer] + config.oidc.extraIssuers.

Args: root context (.).
Returns: a compact JSON array of unique strings (extraIssuers are tpl-rendered individually).
LiteLLM treats these as internal issuers and skips audience enforcement for them, so the realm
issuer being first keeps the previous behaviour (plan Q9). Raises: as agenticFabric.oidc.issuerUrl.
*/}}
{{- define "agenticFabric.oidc.litellmIssuersJson" -}}
{{- $l := list (include "agenticFabric.oidc.issuerUrl" .) -}}
{{- range ((.Values.config.oidc | default dict).extraIssuers | default list) }}{{ $l = append $l (tpl (toString .) $) }}{{ end -}}
{{- $l | uniq | toJson -}}
{{- end -}}

{{/*
Name of the fabric-owned LiteLLM OIDC ConfigMap.
Args: root context (.). Returns: "<release>-agenticfabric-litellm-oidc".
Built from .Release.Name only (like the litellm-opa ConfigMap) because the same string is also
listed, as a literal template, in litellm.environmentConfigMaps and tpl-rendered by the LiteLLM
chart in its own scope, where agenticFabric.* helpers are not reachable.
*/}}
{{- define "agenticFabric.litellm.oidcConfigMapName" -}}{{ printf "%s-agenticfabric-litellm-oidc" .Release.Name }}{{- end -}}

{{/*
OIDC values guard. Renders nothing; included from validate.yaml.

Args: root context (.).
Raises: fail when
- config.oidc.issuerUrl is empty, or is not an http(s) URL without query/fragment;
- litellm.enabled=true and litellm.environmentConfigMaps lacks the OIDC ConfigMap (Helm lists
  replace instead of merging, so an overriding user file would silently drop the OIDC settings and
  LiteLLM would fall back to its built-in defaults).
*/}}
{{- define "agenticFabric.oidc.validate" -}}
{{- $iss := include "agenticFabric.oidc.issuerUrl" . -}}
{{- if not (regexMatch "^https?://[^?#\\s]+$" $iss) -}}
{{- fail (printf "config.oidc.issuerUrl (%q) must be an http(s) URL without query/fragment, e.g. https://sso.example.com/realms/<realm>." $iss) -}}
{{- end -}}
{{- if .Values.litellm.enabled -}}
{{- $names := list -}}{{- range (.Values.litellm.environmentConfigMaps | default list) }}{{ $names = append $names (tpl (toString .) $) }}{{ end -}}
{{- if not (has (include "agenticFabric.litellm.oidcConfigMapName" .) $names) -}}
{{- fail (printf "litellm.environmentConfigMaps must include %q (LiteLLM OIDC settings derived from config.oidc.issuerUrl). Lists replace, they do not merge: re-add it when overriding." (include "agenticFabric.litellm.oidcConfigMapName" .)) -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/* ==================================================================
     Fabric chart cleanup (2026-11): fail-fast guard for renamed values keys.
     ================================================================== */}}

{{/*
Fail the render when a values file still uses a key that was renamed or removed by the
2026-11 fabric cleanup. Renders nothing; included FIRST in validate.yaml.

Args: root context (.).
Raises: fail, naming the old key and its replacement, for the first old key that is present.
Table: `$rows` below is a list of [<old dotted path under .Values> <new key / replacement text>].
Append a row per renamed key; nothing else needs to change.

Why fail instead of ignore: Helm coalesces maps across layers, so an old key left in any layer
(umbrella, engine, user file, --reuse-values) would be silently ignored and the chart would fall
back to its default (e.g. the default IdP issuer, or a different image). Failing is the only
way to make that visible.
Removed components: a key of a deleted component cannot be "renamed"; a dedicated guard after the table handles it.
✅ presence is tested with hasKey, so an explicitly empty old value is also reported.
❌ keys set to null are removed by Helm before templating and cannot be reported (harmless).
Thread-safety: pure function of .Values, no shared state.
*/}}
{{- define "agenticFabric.migration.validate" -}}
{{- $rows := list -}}
{{- /* Item 1: ASAP -> fabric. Env var ASAP_RUNTIME_BASE_URL is kept (the eval app reads only that name). */ -}}
{{- $rows = append $rows (list "eval.asapRuntimeBaseUrl" "eval.runtimeBaseUrl") -}}
{{- /* Item 4: one OIDC input. */ -}}
{{- $rows = append $rows (list "config.oidcIssuerUrl" "config.oidc.issuerUrl") -}}
{{- $rows = append $rows (list "config.oidcTokenUrl" "config.oidc.tokenUrl (normally delete it: the token URL is derived from the issuer)") -}}
{{- $rows = append $rows (list "config.oidcClientId" "config.oidc.clientId") -}}
{{- $rows = append $rows (list "config.oidcClientSecret" "nothing: OIDC_CLIENT_SECRET was only used by a removed component; delete it") -}}
{{- $rows = append $rows (list "litellm.envVars.LITELLM_AUTH_JWT_OIDC_DISCOVERY_URL" "config.oidc.issuerUrl (the discovery URL is derived; ConfigMap <release>-agenticfabric-litellm-oidc)") -}}
{{- $rows = append $rows (list "litellm.envVars.LITELLM_AUTH_JWT_AGENTICBUILDER_ISSUERS" "config.oidc.issuerUrl / config.oidc.extraIssuers (derived)") -}}
{{- /* Item 5: builder-style images. */ -}}
{{- $rows = append $rows (list "image.pullPolicy" "image.imagePullPolicy") -}}
{{- $rows = append $rows (list "postgresInit.waitImage" "image.init.busybox") -}}
{{- $rows = append $rows (list "postgresInit.databaseImage" "image.init.postgres") -}}
{{- $rows = append $rows (list "frontendBFF.tag" "frontendBFF.image.tag") -}}
{{- $rows = append $rows (list "audit.image.repository" "audit.imageName (full reference \"<repository>:<tag>\")") -}}
{{- $rows = append $rows (list "audit.image.tag" "audit.imageName (full reference \"<repository>:<tag>\")") -}}
{{- $rows = append $rows (list "audit.image.pullPolicy" "audit.image.imagePullPolicy") -}}
{{- $rows = append $rows (list "opa.image.repository" "opa.imageName (full reference \"<repository>:<tag>\")") -}}
{{- $rows = append $rows (list "opa.image.tag" "opa.imageName (full reference \"<repository>:<tag>\")") -}}
{{- $rows = append $rows (list "opa.image.pullPolicy" "opa.image.imagePullPolicy") -}}
{{- range $row := $rows -}}
{{- $old := index $row 0 -}}
{{- $new := index $row 1 -}}
{{- $cur := $.Values -}}
{{- $found := true -}}
{{- range $seg := splitList "." $old -}}
{{- if and $found (kindIs "map" $cur) (hasKey $cur $seg) -}}
{{- $cur = index $cur $seg -}}
{{- else -}}
{{- $found = false -}}
{{- end -}}
{{- end -}}
{{- if $found -}}
{{- fail (printf "%s was renamed to %s (fabric chart cleanup 2026-11). See CHANGELOG 'Migration'. With helm upgrade --reuse-values, use --reset-then-reuse-values or remove the old key." $old $new) -}}
{{- end -}}
{{- end -}}
{{- /* Removed components. Keyed on enabled=true only, so a leftover disabled block (or devUI.tag alone) keeps working while a user who expects the component running gets an explicit error. */ -}}
{{- if and (kindIs "map" .Values.devUI) .Values.devUI.enabled -}}
{{- fail "devUI was removed (the dev-ui component is no longer shipped by the Agentic Fabric chart). Delete agenticFabric.devUI from your values; with helm upgrade --reuse-values use --reset-then-reuse-values." -}}
{{- end -}}
{{- end -}}
