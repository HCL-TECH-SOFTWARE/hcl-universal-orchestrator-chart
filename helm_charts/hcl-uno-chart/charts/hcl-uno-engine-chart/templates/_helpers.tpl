{{/* vim: set filetype=mustache: */}}
{{/* Expand the name of the chart. */}}
{{- define "name" -}}
{{- default .Release.Name .Values.nameOverride | trunc 42 | trimSuffix "-" -}}
{{- end -}}
{{/* Create a default fully qualified app name. We truncate at 63 chars because . . . */}}
{{- define "fullname" -}}
{{- $name := default .Release.Name .Values.nameOverride -}}
{{- printf "%s"  $name | trunc 42 | trimSuffix "-" -}}
{{- end -}}

{{- define "common.mhsUrl" -}}
{{- if .Values.licenseServerUrl }}
{{- printf "%s"  (tpl ( .Values.licenseServerUrl |default "") .)  -}}
{{- else if .Values.global.licenseServerUrl }}
{{- printf "%s"  (tpl ( .Values.global.licenseServerUrl |default "") .)  -}}
{{- else  }}
{{- printf "%s"  (tpl ( .Values.config.license.licenseServerUrl |default "") .)  -}}
{{- end -}}
{{- end -}}

{{- define "common.mhsKey" -}}
{{- if .Values.licenseServerKey }}
{{- printf "%s"  (tpl (include "uno.credential.value" .Values.licenseServerKey) .) -}}
{{- else if .Values.global.licenseServerKey }}
{{- printf "%s"  (tpl (include "uno.credential.value" .Values.global.licenseServerKey) .) -}}
{{- else  }}
{{- printf "%s"  (tpl (include "uno.credential.value" .Values.config.license.licenseServerKey) .) -}}
{{- end -}}
{{- end -}}

{{/* support credentials supplied as either direct values or from external secrets (done via name;key map). */}}
{{- define "uno.credential.value" -}}
{{- if kindIs "string" . -}}
{{- . -}}
{{- end -}}
{{- end -}}
{{- define "uno.credential.secretKeyRef" -}}
name: {{ .name | quote }}
key: {{ .key | quote }}
{{- end -}}

{{- define "baseImageName" -}}
{{- printf "%s"  "hcl-uno-" -}}
{{- end -}}

{{- define "uno.microservices.list" -}}
{{- $myList := list ""  -}}

{{- if eq .Values.global.deploymentType  "full" }}
{{- $myList =  concat $myList (list "console" "agentmanager" "executor" "gateway" "eventmanager" "iaa" "orchestrator" "scheduler" "toolbox" "timer" "storage" "audit" "notification") -}}
{{- else if eq .Values.global.deploymentType  "aio" -}}
{{- $myList =  append $myList "console-aio"  -}}
{{- end -}}

{{- if eq "true" (include "uno.enableMultitenant" .) }}
{{- $myList =  append $myList "tenantmanager" -}}
{{- end -}}

{{- if and .Values.config.genai.enabled .Values.config.genai.internal }}
{{- $myList =  append $myList "genai" -}}
{{- end -}}

{{ $myList = uniq $myList }}
{{ $myList = compact $myList }}
{{ toJson $myList }}
{{- end -}}

{{- define "uno.microservices.externalservices.list" -}}
{{- $fullName := include "fullname" . -}}
{{- $myList := list -}}
{{- if eq "true" (include "uno.enableAgenticAIBuilder" .) -}}
{{- $myList = append $myList (printf "https://%s-agentic-%s-headless:%s" $fullName .Values.agenticAIBuilder.ams.name (toString .Values.agenticAIBuilder.ams.port)) -}}
{{- end -}}
{{ toJson $myList }}

{{- end -}}

{{- define "uno.microservices.services.urls" -}}
{{- $fullName := include "fullname" . -}}
{{- $myList := include "uno.microservices.list" . | fromJsonArray -}}
{{- $externalList := include "uno.microservices.externalservices.list" . | fromJsonArray -}}
{{- $names := list -}}
{{- range $myList }}
  {{- $names = append $names (printf "https://%s-%s-headless:8443" $fullName .) -}}
{{- end }}
{{- range $externalList }}
  {{- $names = append $names . -}}
{{- end }}
{{- join "," $names -}}
{{- end -}}

{{- define "uno.console.public.host" -}}
{{ $fullName := include "fullname" . }}
{{- printf "%s-%s"  $fullName "waconsole" -}}
{{- end -}}

{{- define "uno.console.internal.host" -}}
{{ $fullName := include "fullname" . }}
{{- printf "%s-%s"  $fullName "waconsole" -}}
{{- end -}}

{{- define "uno.console.public.port" -}}
{{ $fullName := include "fullname" . }}
{{- printf "%s"  "9443" -}}
{{- end -}}

{{- define "uno.console.sofy.port" -}}
{{- printf "%s"  "443" -}}
{{- end -}}

{{- define "uno.serviceAccount" -}}
{{ $fullName := include "fullname" . }}
{{- $name := default .Values.global.serviceAccountName "uno-user" -}}
{{- printf "%s-%s" $fullName  $name  -}}
{{- end -}}

{{- define "common.baseDomainName" -}}
{{- if .Values.global.sofySolutionContext }}
{{- printf ".$(SOFY_HOSTNAME)" -}}
{{- else if .Values.gatewayApi.enabled }}
{{- printf "%s" .Values.gatewayApi.baseDomainName -}}
{{- else }}
{{- printf "%s" .Values.ingress.baseDomainName -}}
{{- end -}}
{{- end -}}

{{/*
Resolves whether multitenant mode is enabled using either:
- .Values.config.multitenant.enabled
- .Values.global.enableMultitenant

Usage:
{{- if eq "true" (include "uno.enableMultitenant" .) }}
...
{{- end }}
*/}}
{{- define "uno.enableMultitenant" -}}
{{- $config := .Values.config | default dict -}}
{{- $multitenant := $config.multitenant | default dict -}}
{{- $global := .Values.global | default dict -}}
{{- $configEnabled := eq (toString ($multitenant.enabled | default false)) "true" -}}
{{- $globalEnabled := eq (toString ($global.enableMultitenant | default false)) "true" -}}
{{- or $configEnabled $globalEnabled -}}
{{- end -}}

{{/*
Resolves whether the Agentic AI Builder is enabled using either:
- .Values.global.enableAgenticAIBuilder
- .Values.global.enableAgenticFabric

Usage:
{{- if eq "true" (include "uno.enableAgenticAIBuilder" .) }}
...
{{- end }}
*/}}
{{- define "uno.enableAgenticAIBuilder" -}}
{{- $global := .Values.global | default dict -}}
{{- $builderEnabled := eq (toString ($global.enableAgenticAIBuilder | default false)) "true" -}}
{{- $fabricEnabled := eq (toString ($global.enableAgenticFabric | default false)) "true" -}}
{{- or $builderEnabled $fabricEnabled -}}
{{- end -}}

{{/*
Returns the health probes (Startup, Liveness, Readiness)
*/}}
{{- define "uno.probes" -}}
{{- $v := .Values.deployment.global.probes -}}

{{- if $v.startup.enabled }}
startupProbe:
  httpGet:
    path: /q/health/started
    port: https
    scheme: HTTPS
  initialDelaySeconds: {{ $v.startup.initialDelaySeconds | default 15 }}
  periodSeconds: {{ $v.startup.periodSeconds | default 10 }}
  failureThreshold: {{ $v.startup.failureThreshold | default 30 }}
{{- end }}

readinessProbe:
  httpGet:
    path: /q/health/ready
    port: https
    scheme: HTTPS
  initialDelaySeconds: {{ $v.readiness.initialDelaySeconds | default 15 }}
  periodSeconds: {{ $v.readiness.periodSeconds | default 5 }}
  failureThreshold: {{ $v.readiness.failureThreshold | default 40 }}
  timeoutSeconds: {{ $v.readiness.timeoutSeconds | default 5 }}

livenessProbe:
  httpGet:
    path: /q/health/live
    port: https
    scheme: HTTPS
  initialDelaySeconds: {{ $v.liveness.initialDelaySeconds | default 60 }}
  periodSeconds: {{ $v.liveness.periodSeconds | default 10 }}
  failureThreshold: {{ $v.liveness.failureThreshold | default 3 }}
  timeoutSeconds: {{ $v.liveness.timeoutSeconds | default 5 }}

{{- end -}}


{{- define "uno.containerSecurityContext" -}}
securityContext:
  runAsNonRoot: true
  seccompProfile: 
    type: RuntimeDefault
  privileged: false
  readOnlyRootFilesystem: false
  allowPrivilegeEscalation: false     
  capabilities:
    drop:
    - ALL 
{{- end -}}

{{/*
Returns the securityContext
*/}}
{{- define "uno.securityContext" -}}
hostNetwork: false
hostPID: false
hostIPC: false
securityContext:
        runAsNonRoot: true
        {{- if not (.Capabilities.APIVersions.Has "security.openshift.io/v1") }} 
        runAsUser: 1001
        runAsGroup: 1001
        fsGroup: 1001
        {{- end }}
        supplementalGroups: [{{ .Values.supplementalGroupId | default 999 }}]
{{- end -}}





{{- define "uno.resources" -}}
resources:
  requests:
    {{- if (((.item).resources).requests).cpu  }}
    cpu: {{ .item.resources.requests.cpu  | quote }}
    {{- else }}
    cpu: {{ .root.Values.deployment.global.resources.requests.cpu | quote}}
    {{- end }} 
    {{- if  (((.item).resources).requests).memory  }}
    memory: {{ .item.resources.requests.memory  | quote }}
    {{- else }}
    memory: {{ .root.Values.deployment.global.resources.requests.memory | quote }}
    {{- end }} 
  limits:
    {{- if  (((.item).resources).limits).cpu  }}
    cpu: {{ .item.resources.limits.cpu  | quote}}
    {{- else }}
    cpu: {{ .root.Values.deployment.global.resources.limits.cpu | quote }}
    {{- end }} 
    {{- if (((.item).resources).limits).memory  }}
    memory: {{ .item.resources.limits.memory  | quote }}
    {{- else }}
    memory:  {{ .root.Values.deployment.global.resources.limits.memory | quote}}
    {{- end }} 
{{- end -}}

{{- define "uno.resourcesM" -}}
resources:
  limits:
    cpu: '2'
    memory: 1024Mi
  requests:
    cpu: '0.3'
    memory: 512Mi
{{- end -}}


{{- define "uno.annotationKeepResource" -}}
"helm.sh/resource-policy": "keep"
{{- end -}}


{{- define "uno.prometheus.annotation" -}}
prometheus.io/scrape: "true"
prometheus.io/scheme: "https"
prometheus.io/port: "8443"
prometheus.io/path: "/q/metrics"
{{- end -}}

{{- define "uno.common.label" -}}
uno.microservice.version: 2.1.8.0
app.kubernetes.io/name: {{ .Release.Name | quote}}
app.kubernetes.io/managed-by: {{ .Release.Service | quote }}
app.kubernetes.io/instance: {{ .Release.Name | quote }}
helm.sh/chart: {{ .Chart.Name | quote }}
meta.helm.sh/release-name: {{ .Release.Name | quote }}
release: {{ .Release.Name | quote }}
{{- range .Values.global.customLabels }}
{{ .name }}: {{ .value | quote }} 
{{- end }}
{{- end -}}


{{- define "uno.tenantmanager.env" -}}
{{ $fullName := include "fullname" . }}
- name: UNO_GENAI_ADMINKEY
  valueFrom:
    secretKeyRef:
      name: {{ .Release.Name }}-uno-secret
      key: ADMIN_KEY
      optional: true
# uno.tenantmanager.tenant.db.prefix
- name: UNO_TENANTMANAGER_TENANT_DB_PREFIX
  value: {{ .Values.config.multitenant.tenantDbPrefix | quote }}
# uno.tenantmanager.tenant.trial.defaultExpiration
- name: UNO_TENANTMANAGER_TENANT_TRIAL_DEFAULTEXPIRATION
  value: {{ .Values.config.multitenant.trial.defaultExpiration | quote }}
# uno.tenantmanager.tenant.trial.cleanup.delay
- name: UNO_TENANTMANAGER_TENANT_TRIAL_CLEANUP_DELAY
  value: {{ .Values.config.multitenant.trial.cleanupDelay | quote }}
# uno.tenantmanager.tenant.subscribed.cleanup.delay
- name: UNO_TENANTMANAGER_TENANT_SUBSCRIBED_CLEANUP_DELAY
  value: {{ .Values.config.multitenant.subscribed.cleanupDelay | quote }}
# uno.tenantmanager.tenant.expirationCheck.interval
- name: UNO_TENANTMANAGER_TENANT_EXPIRATIONCHECK_INTERVAL
  value: {{ .Values.config.multitenant.expirationCheckInterval | quote }}
# uno.tenantmanager.region
- name: UNO_TENANTMANAGER_REGION
  value: {{ .Values.config.multitenant.region | quote }}
# uno.tenantmanager.whitelabel
- name: UNO_TENANTMANAGER_WHITELABEL
  value: {{ .Values.config.multitenant.whitelabel | quote }}
# uno.tenantmanager.trialMaxJobPerDay
- name: UNO_TENANTMANAGER_TRIALMAXJOBPERDAY
  value: {{ .Values.config.multitenant.trialMaxJobPerDay | quote }}
# uno.tenantmanager.trialMaxAIAgentPerDay
- name: UNO_TENANTMANAGER_TRIALMAXAIAGENTPERDAY
  value: {{ .Values.config.multitenant.trialMaxAIAgentPerDay | quote }}
# uno.tenantmanager.token.per.ai.agent.call
- name: UNO_TENANTMANAGER_TOKEN_PER_AI_AGENT_CALL
  value: {{ .Values.config.multitenant.tokenPerAIAgentCall | quote }}
# uno.tenantmanager.token.per.job
- name: UNO_TENANTMANAGER_TOKEN_PER_JOB
  value: {{ .Values.config.multitenant.tokenPerJob | quote }}
# uno.tenantmanager.authorization.admin.userIds
- name: UNO_TENANTMANAGER_AUTHORIZATION_ADMIN_USERIDS
  value: {{ .Values.config.multitenant.admins.userIds | join "," | quote }}
# uno.tenantmanager.authorization.admin.groupIds
- name: UNO_TENANTMANAGER_AUTHORIZATION_ADMIN_GROUPIDS
  value: {{ .Values.config.multitenant.admins.groupIds | join "," | quote }}
# uno.tenantmanager.authorization.admin.userIdFilters
- name: UNO_TENANTMANAGER_AUTHORIZATION_ADMIN_USERIDFILTERS
  value: {{ .Values.config.multitenant.admins.userIdFilters | join "," | quote }}
# uno.tenantmanager.authorization.display.userIds
- name: UNO_TENANTMANAGER_AUTHORIZATION_DISPLAY_USERIDS
  value: {{ .Values.config.multitenant.viewers.userIds | join "," | quote }}
# uno.tenantmanager.authorization.display.groupIds
- name: UNO_TENANTMANAGER_AUTHORIZATION_DISPLAY_GROUPIDS
  value: {{ .Values.config.multitenant.viewers.groupIds | join "," | quote }}
# uno.tenantmanager.authorization.display.userIdFilters
- name: UNO_TENANTMANAGER_AUTHORIZATION_DISPLAY_USERIDFILTERS
  value: {{ .Values.config.multitenant.viewers.userIdFilters | join "," | quote }}
# uno.tenantmanager.domain
- name: UNO_TENANTMANAGER_DOMAIN
  value: {{ .Values.ingress.baseDomainName | quote }}
# uno.tenantmanager.domain.hyphenated
- name: UNO_TENANTMANAGER_DOMAIN_HYPHENATED
  value: {{ .Values.ingress.baseDomainName | replace "." "-" | quote }}
# uno.tenantmanager.audit.max.retention.duration
- name: UNO_TENANTMANAGER_AUDIT_MAX_RETENTION_DURATION
  value: {{ .Values.config.multitenant.auditMaxRetentionDuration | quote }}
# uno.tenantmanager.audit.cleanup.frequency
- name: UNO_TENANTMANAGER_AUDIT_CLEANUP_FREQUENCY
  value: {{ .Values.config.multitenant.auditCleanupFrequency | quote }}
# uno.tenantmanager.justification.description.required
- name: UNO_TENANTMANAGER_JUSTIFICATION_DESCRIPTION_REQUIRED
  value: {{ .Values.config.multitenant.justification.justificationDescriptionRequired | quote }}
# uno.tenantmanager.justification.category.required
- name: UNO_TENANTMANAGER_JUSTIFICATION_CATEGORY_REQUIRED
  value: {{ .Values.config.multitenant.justification.justificationCategoryRequired | quote }}
# uno.tenantmanager.justification.ticket.number.required
- name: UNO_TENANTMANAGER_JUSTIFICATION_TICKET_NUMBER_REQUIRED
  value: {{ .Values.config.multitenant.justification.justificationTicketNumberRequired | quote }}
- name: UNO_TENANTMANAGER_JUSTIFICATION_CATEGORIES
  value: {{ .Values.config.multitenant.justification.justificationCategories | quote }}
# uno.tenantmanager.microservices.urls
- name: UNO_TENANTMANAGER_MICROSERVICES_URLS
  value: {{ include "uno.microservices.services.urls" . | quote }}
# uno.tenantmanager.console.hostname
- name: UNO_TENANTMANAGER_CONSOLE_HOSTNAME
  value: {{ printf "%s.%s" .Values.deployment.console.ingressPrefix (trimPrefix "." .Values.ingress.baseDomainName) | quote }}
#uno.tenantmanager.mail.support.trial
- name: UNO_TENANTMANAGER_MAIL_SUPPORT_TRIAL
  value: {{ .Values.config.multitenant.trialSupportLink | quote }}
#uno.tenantmanager.mail.support.subscribed
- name: UNO_TENANTMANAGER_MAIL_SUPPORT_SUBSCRIBED
  value: {{ .Values.config.multitenant.subscribedSupportLink | quote }}
#uno.tenantmanager.mail.sender
- name: UNO_TENANTMANAGER_MAIL_SENDER
  value: {{ .Values.config.multitenant.eMailSender | quote }}
#uno.tenantmanager.mail.tenant.created.subject
- name: UNO_TENANTMANAGER_MAIL_TENANT_CREATED_SUBJECT
  value: {{ .Values.config.multitenant.eMailTenantReadySubject | quote }}
#uno.tenantmanager.mail.send.trial
- name: UNO_TENANTMANAGER_MAIL_SEND_TRIAL
  value: {{ .Values.config.multitenant.eMailSendForTrial | quote }}
#uno.tenantmanager.mail.send.subscribed
- name: UNO_TENANTMANAGER_MAIL_SEND_SUBSCRIBED
  value: {{ .Values.config.multitenant.eMailSendForSubscribed | quote }}
{{- if .Values.config.multitenant.marketplace.HCLSoftware.enabled }}
# HCL Software Marketplace integration
#uno.tenantmanager.mail.other-recipients.enabled
- name: UNO_TENANTMANAGER_MAIL_OTHER_RECIPIENTS_ENABLED
  value: {{ .Values.config.multitenant.eMailOtherRecipientsEnabled | quote }}
#uno.tenantmanager.mail.other-recipients
- name: UNO_TENANTMANAGER_MAIL_OTHER_RECIPIENTS
  value: {{ .Values.config.multitenant.eMailOtherRecipients | quote }}
# uno.tenantmanager.marketplace.enabled
- name: UNO_TENANTMANAGER_MARKETPLACE_ENABLED
  value: "true"
# uno.tenantmanager.marketplace.regions
- name: UNO_TENANTMANAGER_MARKETPLACE_REGIONS
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.regions | join "," | quote }}
# uno.tenantmanager.marketplace.planIds
- name: UNO_TENANTMANAGER_MARKETPLACE_PLANIDS
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.planIds | join "," | quote }}
{{- if .Values.config.multitenant.marketplace.HCLSoftware.kafka.startDate }}
# uno.tenantmanager.marketplace.message.startDate
- name: UNO_TENANTMANAGER_MARKETPLACE_MESSAGE_STARTDATE
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.kafka.startDate | quote }}
{{- end }}
# uno.tenantmanager.marketplace.kafka.bootstrap.servers
- name: UNO_TENANTMANAGER_MARKETPLACE_KAFKA_BOOTSTRAP_SERVERS
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.kafka.url | quote }}
# uno.tenantmanager.marketplace.kafka.topic
- name: UNO_TENANTMANAGER_MARKETPLACE_KAFKA_TOPIC
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.kafka.topic | quote }}
# uno.tenantmanager.marketplace.kafka.provisioningActivityTopic
- name: UNO_TENANTMANAGER_MARKETPLACE_KAFKA_PROVISIONINGACTIVITYTOPIC
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.kafka.provisioningActivityTopic | quote }}
# uno.tenantmanager.marketplace.kafka.user
- name: UNO_TENANTMANAGER_MARKETPLACE_KAFKA_USER
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.kafka.username | quote }}
# uno.tenantmanager.marketplace.kafka.password
- name: UNO_TENANTMANAGER_MARKETPLACE_KAFKA_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ .Release.Name }}-uno-secret
      key: MARKETPLACE_KAFKA_PASSWORD
      optional: false
# uno.tenantmanager.licenseMultiplier
- name: UNO_TENANTMANAGER_LICENSEMULTIPLIER
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.licenseMultiplier | quote }}
# uno.tenantmanager.marketplace.kafka.schema.registry.url
- name: UNO_TENANTMANAGER_MARKETPLACE_KAFKA_SCHEMA_REGISTRY_URL
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.schemaRegistry.url | quote }}
# uno.tenantmanager.marketplace.kafka.schema.registry.user
- name: UNO_TENANTMANAGER_MARKETPLACE_KAFKA_SCHEMA_REGISTRY_USER
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.schemaRegistry.username | quote }}
# mp.messaging.incoming.marketplace-incoming.value-deserialization-failure-handler=marketplace-failure-handler
- name: MP_MESSAGING_INCOMING_MARKETPLACE_INCOMING_VALUE_DESERIALIZATION_FAILURE_HANDLER
  value: "marketplace-failure-handler"
{{- if .Values.config.multitenant.marketplace.HCLSoftware.kafka.groupId }}
# mp.messaging.incoming.marketplace-incoming.group.id
- name: MP_MESSAGING_INCOMING_MARKETPLACE_INCOMING_GROUP_ID
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.kafka.groupId | quote }}
{{- end }}
# uno.tenantmanager.marketplace.kafka.schema.registry.password
- name: UNO_TENANTMANAGER_MARKETPLACE_KAFKA_SCHEMA_REGISTRY_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ .Release.Name }}-uno-secret
      key: MARKETPLACE_KAFKA_REGISTRY_PASSWORD
      optional: false
#uno.tenantmanager.marketplace.tokenizer.url
- name: UNO_TENANTMANAGER_MARKETPLACE_TOKENIZER_URL
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.tokenizer.url | quote }}
#uno.tenantmanager.marketplace.tokenizer.auth.token
- name: UNO_TENANTMANAGER_MARKETPLACE_TOKENIZER_AUTH_TOKEN
  valueFrom:
    secretKeyRef:
      name: {{ .Release.Name }}-uno-secret
      key: MARKETPLACE_TOKENIZER_AUTH_TOKEN
      optional: false
# uno.license.server.mhs.oauth2.server.url
- name: UNO_LICENSE_SERVER_MHS_OAUTH2_SERVER_URL
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.MHSOAuth2.serverUrl | quote }}
# uno.license.server.mhs.oauth2.client.id
- name: UNO_LICENSE_SERVER_MHS_OAUTH2_CLIENT_ID
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.MHSOAuth2.clientId | quote }}
# uno.license.server.mhs.oauth2.client.secret
- name: UNO_LICENSE_SERVER_MHS_OAUTH2_CLIENT_SECRET
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.MHSOAuth2.clientSecret | quote }}
# uno.tenantmanager.unica.journey.tokenUrl
- name: UNO_TENANTMANAGER_UNICA_JOURNEY_TOKENURL
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.Unica.journey.tokenUrl | quote }}
# uno.tenantmanager.unica.journey.dataUrl
- name: UNO_TENANTMANAGER_UNICA_JOURNEY_DATAURL
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.Unica.journey.dataUrl | quote }}
# uno.tenantmanager.unica.journey.clientId
- name: UNO_TENANTMANAGER_UNICA_JOURNEY_CLIENTID
  value : {{ .Values.config.multitenant.marketplace.HCLSoftware.Unica.journey.clientId | quote }}
# uno.tenantmanager.unica.journey.clientSecret
- name: UNO_TENANTMANAGER_UNICA_JOURNEY_CLIENTSECRET
  valueFrom:
    secretKeyRef:
      name: {{ .Release.Name }}-uno-secret
      key: UNICA_JOURNEY_CLIENT_SECRET
      optional: true
# uno.tenantmanager.unica.journey.entrySourceCode
- name: UNO_TENANTMANAGER_UNICA_JOURNEY_ENTRYSOURCECODE
  value: {{ .Values.config.multitenant.marketplace.HCLSoftware.Unica.journey.entrySourceCode | quote }}
# End of HCL Software Marketplace integration

{{- end -}}
{{- end -}}


{{- define "uno.console.env.variable" -}}
{{ $fullName := include "fullname" . }}
{{ $consolePublicHost :=  include "uno.console.public.host" . }}
{{ $consolePublicPort :=  include "uno.console.public.port" . }}
{{ $consoleSofyPort :=  include "uno.console.sofy.port" . }}

{{- if ((.Values).global).sofySolutionContext }}
- name: HOSTNAME_DOMAIN
  valueFrom:
    configMapKeyRef:
      name: {{ $fullName }}-domain
      key: HOST
- name: UNO_AUTHENTICATION_CONSOLE_HOSTNAME
  value: "waconsole.$(HOSTNAME_DOMAIN)"
- name: UNO_AUTHENTICATION_CONSOLE_PORT
  value: {{ $consoleSofyPort | quote }}
{{- else if ((.Values).global).enableConsole }}
- name: UNO_AUTHENTICATION_CONSOLE_HOSTNAME
  valueFrom:
    configMapKeyRef:
      name: {{ $fullName }}-dwc-config
      key: dwc.public.host
- name: UNO_AUTHENTICATION_CONSOLE_PORT
  valueFrom:
    configMapKeyRef:
      name: {{ $fullName }}-dwc-config
      key: dwc.public.port
{{- else }}
- name: UNO_AUTHENTICATION_CONSOLE_HOSTNAME
  value: {{ .Values.config.console.hostname | default $consolePublicHost | quote }}
- name: UNO_AUTHENTICATION_CONSOLE_PORT
  value: {{ .Values.config.console.port | default $consolePublicPort | quote}}
{{- end }}
- name: UNO_AICHAT_SERVER_CONNECTION_TIMEOUT
  value: {{ .Values.config.aiChat.timeout | default 300 | quote }}
{{- end -}}

{{- define "uno.multitenant.lastLoginForMailNotificationsDuration" -}}
{{- if .Values.config.multitenant.lastLoginForMailNotificationsDuration }}
- name: UNO_ACTIVE_USERS_LAST_LOGIN_DURATION
  value: {{ .Values.config.multitenant.lastLoginForMailNotificationsDuration | quote }}
{{- else }}
- name: UNO_ACTIVE_USERS_LAST_LOGIN_DURATION
  value: "P30D"
{{- end }}
{{- end }}

{{- define "uno.apikey.cleanup.variable" -}}
{{- if .Values.config.apiKey.cleanupFrequencyForPending }}
- name: UNO_PENDING_APIKEYS_CLEANUP_FREQUENCY
  value: {{ .Values.config.apiKey.cleanupFrequencyForPending | quote }}
{{- else }}
- name: UNO_PENDING_APIKEYS_CLEANUP_FREQUENCY
  value: "5m"
{{- end }}
{{- if .Values.config.apiKey.cleanupTimeoutForPending }}
- name: UNO_PENDING_APIKEYS_CLEANUP_TIMEOUT
  value: {{ .Values.config.apiKey.cleanupTimeoutForPending | quote }}
{{- else }}
- name: UNO_PENDING_APIKEYS_CLEANUP_TIMEOUT
  value: "15m"
{{- end }}
{{- end }}

{{- define "uno.apikey.warning.variable" -}}
{{- if .Values.config.apiKey.lifespanWarningDays }}
- name: UNO_MICROSERVICE_APIKEY_LIFESPAN_WARNING_DAYS
  value: {{ .Values.config.apiKey.lifespanWarningDays | quote }}
{{- end }}
{{- end -}}

{{- define "uno.sofy.env.variables" -}}
{{- if .Values.global.sofySolutionContext }}
- name: SOFY_HOSTNAME
  valueFrom:
    configMapKeyRef:
      name: {{ .Release.Name }}-domain
      key: HOST
{{- end }}
{{- end -}}

{{- define "uno.oidc.env.variable" -}}
{{- if .Values.authentication.oidc.connectionTimeout }}
- name: QUARKUS_OIDC_CONNECTION_TIMEOUT
  value: {{ .Values.authentication.oidc.connectionTimeout | quote }}
{{- else }}
- name: QUARKUS_OIDC_CONNECTION_TIMEOUT
  value: "PT1M"
{{- end }}
{{- if .Values.authentication.oidc.pkceRequired }}
- name: QUARKUS_OIDC_AUTHENTICATION_PKCE_REQUIRED
  value: "true"
{{- else }}
- name: QUARKUS_OIDC_AUTHENTICATION_PKCE_REQUIRED
  value: "false"
{{- end }}
{{- if or .Values.authentication.oidc.enabled .Values.global.sofySolutionContext}}
- name: QUARKUS_OIDC_TENANT_ENABLED
  value: "true"
{{- if (.Values.global.sofySolutionContext) }}
- name: QUARKUS_OIDC_AUTH_SERVER_URL
  value: https://sofy-kc.$(SOFY_HOSTNAME)/auth/realms/sofySolution
{{- else }}
- name: QUARKUS_OIDC_AUTH_SERVER_URL
  value: {{ tpl .Values.authentication.oidc.server . | quote }}
{{- end }}
- name: QUARKUS_OIDC_CLIENT_ID
  value: {{ .Values.authentication.oidc.clientId | quote }}
{{- if and (not (kindIs "map" .Values.authentication.oidc.credentialSecret)) (.Values.global.sofySolutionContext) }}
- name: QUARKUS_OIDC_CREDENTIALS_SECRET
  valueFrom:
    secretKeyRef:
      name: {{ printf "%s-%s-%s" .Release.Name "client" "secret" }}
      key: client-secret
      optional: true
{{- else }}
- name: QUARKUS_OIDC_CREDENTIALS_SECRET
  valueFrom:
    secretKeyRef:
      {{- if kindIs "map" .Values.authentication.oidc.credentialSecret }}
      {{- include "uno.credential.secretKeyRef" .Values.authentication.oidc.credentialSecret | nindent 6 }}
      {{- else }}
      name: {{ .Release.Name }}-uno-secret
      key: OIDC_SECRET
      {{- end }}
      optional: true
{{- end }}
- name: QUARKUS_OIDC_TOKEN_STATE_MANAGER_ENCRYPTION_REQUIRED
  value: {{ .Values.authentication.oidc.encryptTokensInCookie | quote }}
- name: QUARKUS_OIDC_TOKEN_STATE_MANAGER_ENCRYPTION_SECRET
  valueFrom:
    secretKeyRef:
      name: {{ .Release.Name }}-uno-secret
      key: OIDC_TOKEN_STATE_MANAGER_ENCRYPTION_SECRET
      optional: false
- name: QUARKUS_OIDC_TOKEN_STATE_MANAGER_SPLIT_TOKENS
  value: {{ .Values.authentication.oidc.splitTokensInCookie | quote }}
- name: QUARKUS_OIDC_TLS_VERIFICATION
  value: {{ .Values.authentication.oidc.tlsVerification | quote }}
{{- if .Values.authentication.oidc.redirectPath }}
- name: QUARKUS_OIDC_AUTHENTICATION_REDIRECT_PATH
  value: {{ .Values.authentication.oidc.redirectPath | quote }}
{{- end }}
{{- else }}
- name: QUARKUS_OIDC_TENANT_ENABLED
  value: "false"
- name: QUARKUS_OIDC_AUTH_SERVER_URL
  value: "https://undefined-host/realms"
{{- end }}
{{- end -}}

{{- define "uno.oidc.enabled.variable" -}}
{{- if or .Values.authentication.oidc.enabled .Values.global.sofySolutionContext}}
- name: UNO_AUTHENTICATION_OIDC_ENABLE
  value: "true"
{{- if .Values.authentication.oidc.groupClaimPath }}
- name: QUARKUS_OIDC_ROLES_ROLE_CLAIM_PATH
  value: {{ .Values.authentication.oidc.groupClaimPath | quote }}
{{- end }}
{{- if .Values.authentication.oidc.principalClaim }}
- name: QUARKUS_OIDC_TOKEN_PRINCIPAL_CLAIM
  value: {{ .Values.authentication.oidc.principalClaim | quote }}
{{- end }}
{{- if .Values.authentication.oidc.authenticationScope }}
- name: QUARKUS_OIDC_AUTHENTICATION_SCOPES
  value: {{ .Values.authentication.oidc.authenticationScope | quote }}
{{- end }}
{{- if .Values.authentication.oidc.jwtGroupClaimPath }}
- name: SMALLRYE_JWT_PATH_GROUPS
  value: {{ .Values.authentication.oidc.jwtGroupClaimPath | quote }}
{{- end }}
{{- if .Values.authentication.oidc.useToManageApiKeys }}
- name: UNO_AUTHENTICATION_ON_FAIL_USE_OIDC
  value: "true"
{{- else }}
- name: UNO_AUTHENTICATION_ON_FAIL_USE_OIDC
  value: "false"
{{- end }}
{{- else }}
- name: UNO_AUTHENTICATION_OIDC_ENABLE
  value: "false"
- name: UNO_AUTHENTICATION_ON_FAIL_USE_OIDC
  value: "false"
{{- end }}
{{- end -}}

{{- define "uno.bulkhead.env.value" -}}
{{- if .Values.bulkhead.request.maxValue }}
- name: BULKHEAD_VALUE
  value: {{ .Values.bulkhead.request.maxValue | quote }}
{{- else }}
- name: BULKHEAD_VALUE
  value: "12"
{{- end }}
{{- if .Values.bulkhead.request.waitingTaskQueue }}
- name: BULKHEAD_WAITINGTASKQUEUE
  value: {{ .Values.bulkhead.request.waitingTaskQueue | quote }}
{{- else }}
- name: BULKHEAD_WAITINGTASKQUEUE
  value: "12"
{{- end }}
{{- end -}}

{{- define "uno.authentication.api.env.variable" -}}
{{- $apiHostname := .Values.authentication.apiHostname }}
{{- if or .Values.ingress.enabled .Values.gatewayApi.enabled }}
  {{- if and .Values.ingress.baseDomainName .Values.ingress.enabled }}
    {{- $apiHostname = printf "%s.%s" .Values.deployment.gateway.ingressPrefix (trimPrefix "." (include "common.baseDomainName" .)) }}
  {{- else if and .Values.gatewayApi.baseDomainName .Values.gatewayApi.enabled }}
    {{- $apiHostname = printf "%s.%s" .Values.deployment.gateway.gatewayApiPrefix (trimPrefix "." (include "common.baseDomainName" .)) }}
  {{- end }}
{{- end }}
{{- if eq "true" (include "uno.enableMultitenant" .) }}
  {{- $apiHostname = printf "{0}.%s" $apiHostname }}
{{- end }}
- name: UNO_AUTHENTICATION_API_HOSTNAME
  value: {{ $apiHostname | quote }}
{{- end -}}

{{- define "uno.extra.packages.url" -}}
  {{- $size := len .Values.global.extraImages -}}
  {{ $fullName := include "fullname" . }}
  {{- range $index, $_ := .Values.global.extraImages -}}
    {{- printf "http://%s-extra-%d:8080" $fullName $index -}}
    {{ if ne $index (sub $size 1) }},{{- end -}}
  {{- end }}
{{- end -}}

{{- define "common.env.variable" -}}
{{ $mhsUrl := include "common.mhsUrl" . }}
{{ $fullName := include "fullname" . }}
{{- $mhsKey := .Values.config.license.licenseServerKey }}
{{- if .Values.licenseServerKey }}
{{- $mhsKey = .Values.licenseServerKey }}
{{- else if .Values.global.licenseServerKey }}
{{- $mhsKey = .Values.global.licenseServerKey }}
{{- end }}
{{- if .Values.deployment.global.debug }}
- name: UNO_DEBUG_SCRIPTS
  value: {{ .Values.deployment.global.debug | quote }}
{{- end }}
- name: UNO_PLUGINS_MANAGEPLUGINS_ENABLED
  value: {{ .Values.config.plugins.managePluginsEnabled | quote }}
{{- if (.Values.config.engine).allowed_referer }}
- name: UNO_ALLOWED_REFERER
  value: {{ .Values.config.engine.allowed_referer | quote }}
{{- end }}
{{- if .Values.config.webhooks.maxSizeBytes }}
- name: WEBHOOK_MAX_SIZE_BYTES
  value: {{  printf "%d" (int .Values.config.webhooks.maxSizeBytes) | quote }}
{{- end }}
{{- if .Values.kafka.maxRequestSize }}
- name: MP_MESSAGING_CONNECTOR_SMALLRYE_KAFKA_MAX_REQUEST_SIZE
  value: {{  printf "%d" (int .Values.kafka.maxRequestSize) | quote }}
{{- end }}
{{- if eq "true" (include "uno.enableMultitenant" .) }}
- name: QUARKUS_PROFILE
  value: multitenant
- name: UNO_MULTI_TENANT_BASE_DOMAIN_NAME
  value: {{ .Values.ingress.baseDomainName | quote }}
- name: UNO_TENANTMANAGER_CLIENT_URL
  value: "https://{{ $fullName }}-tenantmanager:8443"
#uno.multi-tenant.tenant.metrics.enabled
- name: UNO_MULTI_TENANT_TENANT_METRICS_ENABLED
  value: {{ .Values.config.multitenant.tenantMetricsEnabled | quote }}
#uno.multi-tenant.enabled
- name: UNO_MULTI_TENANT_ENABLED
  value: "true"
{{- if .Values.config.multitenant.marketplace.HCLSoftware.enabled }}
# uno.tenantmanager.marketplace.enabled
- name: UNO_TENANTMANAGER_MARKETPLACE_ENABLED
  value: "true"
{{- end }}
{{- end }}
- name: UNO_LICENSE_SERVER_MHS_URL
  value: {{ $mhsUrl | quote }}
- name: UNO_LICENSE_SERVER_MHS_KEY
  valueFrom:
    secretKeyRef:
      {{- if kindIs "map" $mhsKey }}
      {{- include "uno.credential.secretKeyRef" $mhsKey | nindent 6 }}
      {{- else }}
      name: {{ .Release.Name }}-uno-secret
      key: LICENSE_SERVER_MHS_KEY
      {{- end }}
      optional: false
- name: UNO_LICENSE_PROXY_HOSTNAME
  value: {{ .Values.config.license.proxy.hostname | quote }}
- name: UNO_LICENSE_PROXY_PORT
  value: {{ .Values.config.license.proxy.port | quote }}
- name: UNO_LICENSE_PROXY_USER
  value: {{ .Values.config.license.proxy.username | quote }}
- name: UNO_LICENSE_PROXY_PASSWORD
  valueFrom:
    secretKeyRef:
      {{- if kindIs "map" .Values.config.license.proxy.password }}
      {{- include "uno.credential.secretKeyRef" .Values.config.license.proxy.password | nindent 6 }}
      {{- else }}
      name: {{ .Release.Name }}-uno-secret
      key: LICENSE_PROXY_PASSWORD
      {{- end }}
      optional: true
- name: LICENSE
  value: {{ .Values.global.license | quote }} 
- name: UNO_PLANNING_NOT_ACTIVE_WINDOW_MAX
  value: {{ .Values.config.planning.notActiveWindowMax | quote }} 
- name: UNO_PLANNING_NOT_ACTIVE_WINDOW_MIN
  value: {{ .Values.config.planning.notActiveWindowMin | quote }} 
- name: UNO_PLANNING_CLEANUP_RETENTION_DURATION
  value: {{ .Values.config.planning.daysRetentionPlan | quote }} 
- name: UNO_PLANNING_CLEANUP_FAILED_JOBS_RETENTION_DURATION
  value: {{ .Values.config.planning.daysRetentionFailPlan | quote }} 
- name: UNO_PLANNING_CLEANUP_FAILED_JOBS_FREQUENCY
  value: {{ .Values.config.planning.frequencyFailJobCleanUp | quote }} 
- name: UNO_PLANNING_ACTIVE_WINDOW_EXTENSION
  value: {{ .Values.config.planning.activeWindowExtension | quote }} 
- name: UNO_PLANNING_ACTIVE_WINDOW_LICENSE
  value: {{ .Values.config.planning.activeWindow | quote }}
{{- if .Values.config.orchestrator.maxNestingLevel}}
- name: UNO_MAX_NESTING_LEVEL
  value: {{ .Values.config.orchestrator.maxNestingLevel | quote }}
{{- end }}
{{- if .Values.config.orchestrator.humanTaskCancelWindowSeconds }}
- name: UNO_HUMAN_TASK_CANCEL_TIMEOUT_SECONDS
  value: {{ .Values.config.orchestrator.humanTaskCancelWindowSeconds | quote }}
{{- end }}
{{- if .Values.config.orchestrator.countConsumedJobsFrequency }}
# uno.license.count-consumed-jobs.frequency
- name: UNO_LICENSE_COUNT_CONSUMED_JOBS_FREQUENCY
  value: {{ .Values.config.orchestrator.countConsumedJobsFrequency | quote }}
{{- end }}
{{- if .Values.config.orchestrator.jobRunHistoryRetentionDuration }}
- name: UNO_JOB_RUN_HISTORY_RETENTION_DURATION
  value: {{ .Values.config.orchestrator.jobRunHistoryRetentionDuration | quote }}
{{- end }}
{{- if .Values.config.executor.taskRetentionDays }}
 #uno.cloudtask.cleanup.max-age
- name: UNO_CLOUDTASK_CLEANUP_MAX_AGE
  value: {{ .Values.config.executor.taskRetentionDays | quote}}
{{- end }}
{{- if .Values.config.executor.cloudExecutorBlockedPlugin }}
 #uno.cloud.task.launcher.not.supported.job.types
- name: UNO_CLOUD_TASK_LAUNCHER_NOT_SUPPORTED_JOB_TYPES
  value: {{ .Values.config.executor.cloudExecutorBlockedPlugin | quote }}
{{- end }}
#uno.endpoint.monitor.timer.frequency
- name: UNO_ENDPOINT_MONITOR_TIMER_FREQUENCY
  value: {{ .Values.config.endpoints.monitor.frequency.check | quote }}
#uno.endpoint.monitor.frequency.min
- name: UNO_ENDPOINT_MONITOR_FREQUENCY_MIN
  value: {{ .Values.config.endpoints.monitor.frequency.min | quote }}
{{- if .Values.global.sofySolutionContext}}
- name: UNO_GENAI_CLIENT_ENABLED
  value: {{ .Values.config.genai.enabled | quote }}
{{ else }}
- name: UNO_GENAI_CLIENT_ENABLED
  value: {{ .Values.config.genai.enabled | quote }}
{{- end }}
{{- if and .Values.config.genai.enabled .Values.config.genai.internal }}
- name: UNO_GENAI_INTERNAL
  value: {{ .Values.config.genai.internal | quote }}
- name: UNO_GENAI_CLIENT_URL
  value: https://{{ $fullName }}-genai:8443
{{- else }}
- name: UNO_GENAI_CLIENT_URL
  value: {{ .Values.config.genai.serviceUrl | quote }}
{{- end }}
- name: UNO_GENAI_CLIENT_PROXY_HOSTNAME
  value: {{ .Values.config.genai.proxy.hostname | quote }}
- name: UNO_GENAI_CLIENT_PROXY_PORT
  value: {{ .Values.config.genai.proxy.port | quote }}
- name: UNO_GENAI_CLIENT_PROXY_USERNAME
  value: {{ .Values.config.genai.proxy.username | quote }}
- name: UNO_GENAI_CLIENT_PROXY_PASSWORD
  valueFrom:
    secretKeyRef:
      {{- if kindIs "map" .Values.config.genai.proxy.password }}
      {{- include "uno.credential.secretKeyRef" .Values.config.genai.proxy.password | nindent 6 }}
      {{- else }}
      name: {{ .Release.Name }}-uno-secret
      key: GENAI_PROXY_PASSWORD
      {{- end }}
      optional: true
- name: UNO_GENAI_LICENSE_CUSTOM_KEY
  valueFrom:
    secretKeyRef:
      {{- if kindIs "map" .Values.config.genai.betaKey }}
      {{- include "uno.credential.secretKeyRef" .Values.config.genai.betaKey | nindent 6 }}
      {{- else }}
      name: {{ .Release.Name }}-uno-secret
      key: GENAI_API_KEY
      {{- end }}
      optional: true
{{- if .Values.config.endpoint.console }}
- name: UNO_CONSOLE_ENDPOINT
  value: {{ .Values.config.endpoint.console | quote }}
{{- else if .Values.ingress.enabled }}
- name: UNO_CONSOLE_ENDPOINT
  value: {{ printf "https://%s.%s" .Values.deployment.console.ingressPrefix (trimPrefix "." .Values.ingress.baseDomainName) | quote }}
{{- else if .Values.gatewayApi.enabled }}
- name: UNO_CONSOLE_ENDPOINT
  value: {{ printf "https://%s.%s" .Values.deployment.console.gatewayApiPrefix (trimPrefix "." .Values.gatewayApi.baseDomainName) | quote }}
{{- else }}
  {{- if eq .Values.global.deploymentType  "aio" }}
- name: UNO_CONSOLE_ENDPOINT
  value: {{ printf "https://%s-console-aio:8443" $fullName | quote }}
  {{- else }}
- name: UNO_CONSOLE_ENDPOINT
  value: {{ printf "https://%s-console:8443" $fullName | quote }}
  {{- end }}
{{- end }}
{{- if .Values.config.endpoint.agentmanager }}
- name: UNO_AGENTMANAGER_ENDPOINT
  value: {{ .Values.config.endpoint.agentmanager | quote }}
{{- else if .Values.ingress.enabled }}
- name: UNO_AGENTMANAGER_ENDPOINT
  value: {{ printf "https://%s.%s" .Values.deployment.agentmanager.ingressPrefix (trimPrefix "." .Values.ingress.baseDomainName) | quote }}
{{- else if .Values.gatewayApi.enabled }}
- name: UNO_AGENTMANAGER_ENDPOINT
  value: {{ printf "https://%s.%s" .Values.deployment.agentmanager.gatewayApiPrefix (trimPrefix "." .Values.gatewayApi.baseDomainName) | quote }}
{{- else }}
  {{- if eq .Values.global.deploymentType  "aio" }}
- name: UNO_AGENTMANAGER_ENDPOINT
  value: {{ printf "https://%s-console-aio:8443" $fullName | quote }}
  {{- else }}
- name: UNO_AGENTMANAGER_ENDPOINT
  value: {{ printf "https://%s-agentmanager:8443" $fullName | quote }}
  {{- end }}
{{- end }}
{{- if .Values.config.endpoint.gateway }}
- name: UNO_GATEWAY_ENDPOINT
  value: {{ .Values.config.endpoint.gateway | quote }}
{{- else if .Values.ingress.enabled }}
- name: UNO_GATEWAY_ENDPOINT
  value: {{ printf "https://%s.%s" .Values.deployment.gateway.ingressPrefix (trimPrefix "." .Values.ingress.baseDomainName) | quote }}
{{- else if .Values.gatewayApi.enabled }}
- name: UNO_GATEWAY_ENDPOINT
  value: {{ printf "https://%s.%s" .Values.deployment.gateway.gatewayApiPrefix (trimPrefix "." .Values.gatewayApi.baseDomainName) | quote }}
{{- else }}
  {{- if eq .Values.global.deploymentType  "aio" }}
- name: UNO_GATEWAY_ENDPOINT
  value: {{ printf "https://%s-console-aio:8443" $fullName | quote }}
  {{- else }}
- name: UNO_GATEWAY_ENDPOINT
  value: {{ printf "https://%s-gateway:8443" $fullName | quote }}
  {{- end }}
{{- end }}
{{- if eq .Values.global.deploymentType  "aio" }}
- name: UNO_GATEWAY_PRIVATE_ENDPOINT
  value: {{ printf "https://%s-console-aio:8443" $fullName | quote }}
{{- else }}
- name: UNO_GATEWAY_PRIVATE_ENDPOINT
  value: {{ printf "https://%s-gateway:8443" $fullName | quote }}
{{- end }}

- name: UNO_MAIL_ENABLED
  value: {{ .Values.config.mail.enabled | quote }}
- name: UNO_MAIL_SMTP_HOST
  value: {{ .Values.config.mail.smtp.host | quote }}
- name: UNO_MAIL_SMTP_PORT
  value: {{ .Values.config.mail.smtp.port | quote }}
- name: UNO_MAIL_SMTP_STARTTLS_ENABLED
  value: {{ .Values.config.mail.smtp.startTlsEnabled | quote }}
- name: UNO_MAIL_SMTP_SSL_CHECKSERVERIDENTITY
  value: {{ .Values.config.mail.smtp.sslCheckServerIdentity | quote }}
- name: UNO_MAIL_SMTP_SSL_TRUST
  value: {{ .Values.config.mail.smtp.sslTrust | quote }}
- name: UNO_MAIL_SMTP_CONNECTION_TIMEOUT
  value: {{ .Values.config.mail.smtp.connectionTimeoutMs | quote }}
- name: UNO_MAIL_FROM
  value: {{ .Values.config.mail.from | quote }}
- name: UNO_MAIL_USERNAME
  valueFrom:
    secretKeyRef:
      name: {{ .Values.config.mail.credentialsSecretName }}
      key: USERNAME
      optional: true
- name: UNO_MAIL_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ .Values.config.mail.credentialsSecretName }}
      key: PASSWORD
      optional: true
- name: ENGINE_JUSTIFICATION_ENABLED
  value: {{ .Values.config.engine.justificationEnabled | quote }}
- name: ENGINE_JUSTIFICATION_CATEGORY_REQUIRED
  value: {{ .Values.config.engine.justificationCategoryRequired | quote }}
- name: ENGINE_JUSTIFICATION_TICKET_NUMBER_REQUIRED
  value: {{ .Values.config.engine.justificationTicketNumberRequired | quote }}
- name: ENGINE_JUSTIFICATION_DESCRIPTION_REQUIRED
  value: {{ .Values.config.engine.justificationDescriptionRequired | quote }}
- name: UNO_EXTERNAL_NGINX_URL
  value: {{ include "uno.extra.packages.url" . }}
- name: QUARKUS_MONGODB_CONNECTION_STRING
  value: {{ (tpl ( .Values.database.url) .) | quote}}
- name: QUARKUS_MONGODB_CREDENTIALS_USERNAME
  value: {{ .Values.database.username | quote}}
- name: QUARKUS_MONGODB_CREDENTIALS_PASSWORD
  valueFrom:
    secretKeyRef:
      {{- if kindIs "map" .Values.database.password }}
      {{- include "uno.credential.secretKeyRef" .Values.database.password | nindent 6 }}
      {{- else }}
      name: {{ .Release.Name }}-uno-secret
      key: DB_PASSWORD
      {{- end }}
      optional: false
- name: QUARKUS_MONGODB_TLS
  value: {{ .Values.database.tls | quote}}
- name: QUARKUS_MONGODB_TLS_INSECURE
  value: {{ .Values.database.tlsInsecure | quote}}
{{- if .Values.database.authenticationDatabase }}
- name: QUARKUS_MONGODB_CREDENTIALS_AUTH_SOURCE
  value: {{ .Values.database.authenticationDatabase | quote}}
{{- end }}
- name: UNO_DATABASE_TYPE
  value: {{ .Values.database.type | quote }}
- name: KAFKA_BOOTSTRAP_SERVERS
  # if additional bootstrap servers are required, add a comma separated list
  value: {{ (tpl ( .Values.kafka.url) .) | quote}}
- name: UNO_CREATE_TOPICS_ENABLE
  value: {{ .Values.kafka.configureTopicOnStart | quote}}
{{- if .Values.kafka.kerberosServiceName }}
- name: KAFKA_SASL_KERBEROS_SERVICE_NAME
  value: {{ .Values.kafka.kerberosServiceName | quote}}
{{- end }}
{{- if .Values.kafka.oauthLoginCallbackHandlerClass }}
- name: KAFKA_SASL_LOGIN_CALLBACK_HANDLER_CLASS
  value: {{ .Values.kafka.oauthLoginCallbackHandlerClass | quote}}
{{- end }}
{{- if .Values.kafka.oauthTokenEndpointUrl }}
- name: KAFKA_SASL_OAUTHBEARER_TOKEN_ENDPOINT_URL
  value: {{ .Values.kafka.oauthTokenEndpointUrl | quote}}
{{- end }}
{{- if .Values.kafka.prefix }}
- name: KAFKA_DEPLOYMENT_PREFIX
  value: {{ .Values.kafka.prefix | quote}}
{{- end }}
{{- if .Values.kafka.username }}
- name: KAFKA_USER
  value: {{ .Values.kafka.username | quote}}
- name: KAFKA_PASSWORD
  valueFrom:
    secretKeyRef:
      {{- if kindIs "map" .Values.kafka.password }}
      {{- include "uno.credential.secretKeyRef" .Values.kafka.password | nindent 6 }}
      {{- else }}
      name: {{ .Release.Name }}-uno-secret
      key: KAFKA_PASSWORD
      {{- end }}
      optional: false
{{- end }}
{{- if .Values.kafka.tls }}
{{- if .Values.kafka.tlsInsecure }}
- name: KAFKA_SSL_ENDPOINT_IDENTIFICATION_ALGORITHM
  value: ""
{{- else }}
- name: KAFKA_SSL_ENDPOINT_IDENTIFICATION_ALGORITHM
  value: "https"
{{- end }}
- name: KAFKA_SASL_MECHANISM
  value: {{ .Values.kafka.saslMechanism | default "PLAIN"| quote}}
- name: KAFKA_SECURITY_PROTOCOL
  value: {{ .Values.kafka.securityProtocol |default "SASL_SSL" | quote}}
{{- if .Values.kafka.jaasConfig }}
- name: KAFKA_SASL_JAAS_CONFIG
  value: {{ .Values.kafka.jaasConfig | quote}}
{{- end }}
{{- else }}
- name: MP_MESSAGING_CONNECTOR_SMALLRYE_KAFKA_SSL_TRUSTSTORE_LOCATION
  value: ""
- name: MP_MESSAGING_CONNECTOR_SMALLRYE_KAFKA_SSL_TRUSTSTORE_PASSWORD
  value: ""
- name: MP_MESSAGING_CONNECTOR_SMALLRYE_KAFKA_SSL_TRUSTSTORE_TYPE
  value: ""
- name: KAFKA_SASL_JAAS_CONFIG
  value: {{ .Values.kafka.jaasConfig | quote }}
- name: KAFKA_SASL_MECHANISM
  value: {{ .Values.kafka.saslMechanism | quote}}
- name: KAFKA_SECURITY_PROTOCOL
  value: {{ .Values.kafka.securityProtocol |default "PLAINTEXT" | quote}}
{{- end }}
- name: QUARKUS_OPENTELEMETRY_TRACER_EXPORTER_OTLP_ENDPOINT
  value: {{ .Values.config.tracing.otelEndpoint |quote }}
- name: QUARKUS_OTEL_EXPORTER_OTLP_ENDPOINT
  value: {{ .Values.config.tracing.otelEndpoint |quote }}
- name: QUARKUS_OTEL_EXPORTER_OTLP_TRACES_ENDPOINT
  value: {{ .Values.config.tracing.otelEndpoint |quote }}
{{- if .Values.config.tracing.enabled }}
- name: QUARKUS_OTEL_TRACER_SAMPLER
  value: "always_on"
- name: QUARKUS_OTEL_SDK_DISABLED
  value: "false"
{{- else }}
- name: QUARKUS_OTEL_TRACER_SAMPLER
  value: "always_off"
- name: QUARKUS_OTEL_SDK_DISABLED
  value: "true"
{{- end }}
- name: UNO_TRACING_ENABLE_ALL
  value: {{ .Values.config.tracing.traceAll | quote }}
- name: UNO_CREATE_TOPICS_PARTITION
  value: {{ mul .Values.deployment.global.maxTargetReplicas 2 | quote }}
- name: UNO_CREATE_TOPICS_REPLICA
  value: {{ .Values.kafka.topicReplicas | quote }}
- name: QUARKUS_LOG_CATEGORY__COM_HCL__LEVEL
  value: {{ .Values.deployment.global.traceLevel | quote }}
- name: QUARKUS_LOG_LEVEL
  value: {{ .Values.deployment.global.quarkusTraceLevel |default "INFO" | quote }}
- name: QUARKUS_SHUTDOWN_TIMEOUT
  value: "PT20S"
- name: UNO_SECURITY_ENABLE_EXECUTOR_SANDBOX
  value: {{ .Values.deployment.executor.enableExecutorSandbox | quote}}
- name: UNO_IAA_ADMIN_USERNAME
  value: {{ .Values.authentication.adminName | default "wauser" | quote}}
- name: UNO_DISABLE_HOSTNAMEVERIFY
  value: {{ .Values.config.certificates.disableHostnameVerification | quote}}
{{- if eq .Values.global.deploymentType  "aio" }}
- name: UNO_IAA_CLIENT_URL
  value: "https://localhost:8443"
- name: UNO_CALENDAR_CLIENT_URL
  value: "https://localhost:8443"
- name: UNO_METRICS_CLIENT_URL
  value: "https://localhost:8443"
- name: UNO_ORCHESTRATOR_CLIENT_URL
  value: "https://localhost:8443"
- name: UNO_SCHEDULER_CLIENT_URL
  value: "https://localhost:8443"
- name: UNO_STORAGE_CLIENT_URL
  value: "https://localhost:8443"
- name: UNO_VARIABLETABLE_CLIENT_URL
  value: "https://localhost:8443"
- name: UNO_AGENTMANAGER_CLIENT_URL
  value: "https://localhost:8443"
- name: UNO_AUDIT_CLIENT_URL
  value: "https://localhost:8443"
- name: UNO_TIMER_CLIENT_URL
  value: "https://localhost:8443"
- name: UNO_EVENTMANAGER_CLIENT_URL
  value: "https://localhost:8443"
- name: UNO_NOTIFICATION_CLIENT_URL
  value: "https://localhost:8443"
- name: UNO_AIAGENT_INTERNAL_TOOLS_PROVIDERS
  value: "https://localhost:8443"
{{- else }}
- name: UNO_IAA_CLIENT_URL
  value: https://{{ $fullName }}-iaa:8443
- name: UNO_CALENDAR_CLIENT_URL
  value: https://{{ $fullName }}-toolbox:8443
- name: UNO_METRICS_CLIENT_URL
  value: https://{{ $fullName }}-toolbox:8443
- name: UNO_ORCHESTRATOR_CLIENT_URL
  value: https://{{ $fullName }}-orchestrator:8443
- name: UNO_SCHEDULER_CLIENT_URL
  value: https://{{ $fullName }}-scheduler:8443
- name: UNO_STORAGE_CLIENT_URL
  value: https://{{ $fullName }}-storage:8443
- name: UNO_VARIABLETABLE_CLIENT_URL
  value: https://{{ $fullName }}-toolbox:8443
- name: UNO_AGENTMANAGER_CLIENT_URL
  value: https://{{ $fullName }}-agentmanager:8443
- name: UNO_AUDIT_CLIENT_URL
  value: https://{{ $fullName }}-audit:8443
- name: UNO_TIMER_CLIENT_URL
  value: https://{{ $fullName }}-timer:8443
- name: UNO_EVENTMANAGER_CLIENT_URL
  value: https://{{ $fullName }}-eventmanager:8443
- name: UNO_NOTIFICATION_CLIENT_URL
  value: https://{{ $fullName }}-notification:8443
- name: UNO_AIAGENT_INTERNAL_TOOLS_PROVIDERS
  value: "https://{{ $fullName }}-gateway:8443,https://{{ $fullName }}-orchestrator:8443"
{{- end }}
- name: CONSOLE_LOGOUT_ENABLED
  value: {{ .Values.config.console.enableLogout | default "false" | quote}}
- name: CONSOLE_SESSION_TIMEOUT_MINUTES
  value: {{ .Values.config.console.sessionTimeoutMinutes | default "30" | quote}}
- name: UNO_AES_ENCRYPTION_PASSKEY
  valueFrom:
      secretKeyRef:
        {{- if kindIs "map" .Values.config.encryption.keySecret }}
        {{- include "uno.credential.secretKeyRef" .Values.config.encryption.keySecret | nindent 8 }}
        {{- else }}
        name: {{ .Release.Name }}-uno-secret
        key: ENCRYPTION_KEY
        {{- end }}
        optional: false
- name: PRODUCT_DEPLOYMENT_ID
  valueFrom:
    configMapKeyRef:
      name: "{{ $fullName }}-uno-deployment-config"
      key: PRODUCT_DEPLOYMENT_ID
{{- end -}}

{{- define "common.custom.env.variable" -}}
{{- if .Values.global.customEnv }}
{{- range .Values.global.customEnv }}
- name: {{ .name }}
  value: {{ .value | quote }}
{{- end }}
{{ end -}}
{{- end -}}

{{- define "uno.dwcsecretname" -}}
{{- if (.Values.global.dwcconsole).certSecretName }}
{{- printf "%s"  (.Values.global.dwcconsole).certSecretName  -}}
{{- else if .Values.global.enableConsole }}
{{- printf "waconsole-cert-secret"    -}}
{{- else  }}
{{- printf ""    -}}
{{- end -}}
{{- end -}}

{{- define "uno.dwcissuer" -}}
{{- if (.Values.global.dwcconsole).dwcissuer }}
{{- printf "%s"  (.Values.global.dwcconsole).dwcissuer  -}}
{{- else if .Values.global.enableConsole }}
{{- printf "%s%s%s" "https://" .Release.Name "-waconsole-h:9443"    -}}
{{- else  }}
{{- printf "%s%s%s" "https://" .Release.Name "-waconsole-h:9443"    -}}
{{- end -}}
{{- end -}}


{{- define "uno.secret.volumes" -}}
{{ $fullName := include "fullname" . }}
{{ $jwtKeyDef :=printf "%s-%s" $fullName  "jwt-key"}}
{{ $dwcsecretname := include "uno.dwcsecretname" . }}
volumes:
  - name: emptydir
    emptyDir: {}
  - name: plugindir
    emptyDir: {}
  - name: stdlist-volume
    emptyDir: {}
  - name: cert-volume
    secret:
      defaultMode: 0664
      secretName: {{ .Values.config.certificates.certSecretName | quote }}
  - name: jwt-volume
    secret:
      defaultMode: 0664
      secretName: {{ .Values.config.jwt.jwtSecretName  | default $jwtKeyDef  | quote }}
{{- if $dwcsecretname }}
  - name: jwt-dwc-cert-volume
    secret:
      defaultMode: 0664
      secretName: {{ $dwcsecretname  | quote }}
{{- end }}
{{- if eq "true" (include "uno.enableAgenticAIBuilder" .) }}
  - name: {{ $fullName }}-agenticbuilder-jwt-cert-volume
    secret:
      defaultMode: 0644
      secretName: {{ $fullName }}-agentic-ab-jwt
      items:
      - key: tls.crt
        path: tls.crt
{{- if .Values.agenticAIBuilder.certificates.certSecretName }}
  - name: {{ tpl .Values.agenticAIBuilder.certificates.certSecretName . }}-cert-volume
    secret:
      defaultMode: 0664
      secretName: {{ tpl .Values.agenticAIBuilder.certificates.certSecretName . | quote }}
      items:
      - key: tls.crt
        path: {{ tpl .Values.agenticAIBuilder.certificates.certSecretName . }}.crt
{{- end }}
{{- end }}
{{- $fabricTLSSecret := include "uno.agenticFabricTLSSecretName" . }}
{{- if $fabricTLSSecret }}
  - name: {{ $fabricTLSSecret }}-cert-volume
    secret:
      defaultMode: 0664
      secretName: {{ $fabricTLSSecret | quote }}
      items:
      - key: ca.crt
        path: {{ $fabricTLSSecret }}.crt
{{- end }}
  - name: ext-agent-cert-volume
    secret:
      defaultMode: 0664
      secretName: {{ .Values.config.certificates.certExtAgtSecretName | quote }}
{{- range .Values.config.certificates.additionalCASecrets }}
  - name: {{ tpl . $}}-cert-volume
    secret:
      defaultMode: 0664
      secretName: {{ tpl . $ | quote }}
      items:
      - key: tls.crt
        path: {{ tpl . $}}.crt
{{- end }}
{{- range .Values.config.certificates.additionalCASecrets }}
  - name: {{ tpl . $}}-cert-ext-volume
    secret:
      defaultMode: 0664
      secretName: {{ tpl . $ | quote }}
      items:
      - key: tls.crt
        path: {{ tpl . $}}.crt
{{- end }}
{{- end -}}

{{- define "uno.secret.volumes.mounts" -}}
{{ $fullName := include "fullname" . }}
{{ $dwcsecretname := include "uno.dwcsecretname" . }}

volumeMounts:
  - name: cert-volume
    mountPath: /security/certs
  - name: jwt-volume
    mountPath: /security/jwt
  - name: stdlist-volume
    mountPath: /opt/app/stdlist
  - name: ext-agent-cert-volume
    mountPath: /security/ext_agt_depot
{{- if $dwcsecretname }}
  - name: jwt-dwc-cert-volume
    mountPath: /security/dwc-certs
{{- end }}
{{- range .Values.config.certificates.additionalCASecrets }}
  - name: {{ tpl . $}}-cert-volume
    mountPath: /security/certs/additionalCAs/{{ tpl . $}}
{{- end }}
{{- range .Values.config.certificates.additionalCASecrets }}
  - name: {{ tpl . $}}-cert-ext-volume
    mountPath: /security/ext_agt_depot/additionalCAs/{{ tpl . $}}
{{- end }}
{{- if eq "true" (include "uno.enableAgenticAIBuilder" .) }}
  - name: {{ $fullName }}-agenticbuilder-jwt-cert-volume
    mountPath: /security/certs/agenticbuilder/
{{- if .Values.agenticAIBuilder.certificates.certSecretName }}
  - name: {{ tpl .Values.agenticAIBuilder.certificates.certSecretName . }}-cert-volume
    mountPath: /security/certs/additionalCAs/{{ tpl .Values.agenticAIBuilder.certificates.certSecretName . }}
{{- end }}
{{- end }}
{{- $fabricTLSSecret := include "uno.agenticFabricTLSSecretName" . }}
{{- if $fabricTLSSecret }}
  - name: {{ $fabricTLSSecret }}-cert-volume
    mountPath: /security/certs/additionalCAs/{{ $fabricTLSSecret }}
{{- end }}
{{- end -}}


{{- define "uno.cert.issuer" -}}
{{- if .Values.config.certificates.customIssuer -}}
{{- print .Values.config.certificates.customIssuer -}}
{{- else -}}
{{ $fullName := include "fullname" . }}
{{- printf "%s-%s"  $fullName "uno-issuer" -}}
{{- end -}}
{{- end -}}

{{- define "uno.cert.ingressIssuer" -}}
{{- if .Values.config.certificates.customIngressIssuer -}}
{{- print .Values.config.certificates.customIngressIssuer -}}
{{- else -}}
{{ include "uno.cert.issuer" . }}
{{- end -}}
{{- end -}}

{{- define "uno.cert.ingressControllerIssuer" -}}
{{- if .Values.config.multitenant.tenantManagerIngressCertIssuer -}}
{{- print .Values.config.multitenant.tenantManagerIngressCertIssuer -}}
{{- else -}}
{{ include "uno.cert.ingressIssuer" . }}
{{- end -}}
{{- end -}}

{{- define "uno.repouno" -}}
{{- if eq .Values.global.hclImageRegistry "hclcr.io/sofy" -}}
hclcr.io/uno
{{- else if eq .Values.global.hclImageRegistry "hclcr.io" -}}
hclcr.io/uno
{{- else if eq .Values.global.hclImageRegistry "gcr.io/blackjack-209019" -}}
gcr.io/blackjack-209019/services/uno
{{- else if .Values.global.hclImageRegistry -}}
{{ print .Values.global.hclImageRegistry }}
{{- else -}}
{{ print .Values.config.registry.name }}
{{- end -}}
{{- end -}}


{{- define "uno.pluginImageRepository" -}}
{{- if eq .Values.global.hclImageRegistry "hclcr.io/sofy" -}}
hclcr.io/uno
{{- else if eq .Values.global.hclImageRegistry "hclcr.io" -}}
hclcr.io/uno
{{- else if eq .Values.global.hclImageRegistry "gcr.io/blackjack-209019" -}}
gcr.io/blackjack-209019/services/uno
{{- else if  .Values.global.hclImageRegistry  -}}
{{ print .Values.global.hclImageRegistry }}
{{- else -}}
{{ print .Values.global.pluginImageRepository }}
{{- end -}}
{{- end -}}

{{- define "uno.extraImages" -}}
  {{- $root := . -}}
  {{- $imagesList := list -}}
  {{- range $_, $images := $root.Values.global.extraImages -}}
    {{- $imagesRepository := "" -}}
    {{- if eq $root.Values.global.hclImageRegistry "hclcr.io/sofy" -}}
        {{- if contains "/uno" $images.registry -}}
          {{ $imagesRepository = "hclcr.io/uno" }}
        {{- else -}}
          {{ $imagesRepository = "hclcr.io/wa" }}
        {{- end -}}
    {{- else if eq $root.Values.global.hclImageRegistry "hclcr.io" -}}
        {{- if contains "/uno" $images.registry -}}
          {{ $imagesRepository = "hclcr.io/uno" }}
        {{- else -}}
          {{ $imagesRepository = "hclcr.io/wa" }}
        {{- end -}}
    {{- else if eq $root.Values.global.hclImageRegistry "gcr.io/blackjack-209019" -}}
        {{- if contains "/uno" $images.registry -}}
            {{ $imagesRepository = "gcr.io/blackjack-209019/services/uno"}}
        {{- else if contains "/wa" $images.registry -}}
            {{ $imagesRepository = "gcr.io/blackjack-209019/services/workload-automation"}}
        {{- else -}}
            {{ $imagesRepository = "gcr.io/blackjack-209019/services"}}
        {{- end -}}
    {{- else if $root.Values.global.hclImageRegistry  -}}
    {{ $imagesRepository = print $root.Values.global.hclImageRegistry }}
    {{- else -}}
    {{ $imagesRepository = print $images.registry }}
    {{- end -}}
    {{- $completeImage := printf "%s/%s" $imagesRepository $images.name  -}}
    {{- $imagesList = append $imagesList $completeImage -}}
  {{- end -}}
  {{- toJson $imagesList -}}
{{- end -}}

{{- define "uno.eventmanager.plugins" -}}
{{- if .Values.config.eventmanager.plugins.gcp.baseServicePath }}
- name: UNO_EVENTMANAGER_GCP_BASESERVICEACCOUNTPATH
  value: {{ .Values.eventmanager.plugins.gcp.baseServicePath | quote}}
{{- end }}
{{- end -}}

{{- define "uno.plugins.max.size" -}}
{{- if .Values.config.plugins.maxSize }}
- name: QUARKUS_HTTP_LIMITS_MAX_BODY_SIZE
  value: {{ .Values.config.plugins.maxSize | quote}}
{{- end }}
{{- end -}}

{{- define "uno.genai.env.configuration" -}}
{{- /* Default model configuration (provider-agnostic) - new values take precedence */ -}}
- name: UNO_GENAI_ADMINKEY
  valueFrom:
    secretKeyRef:
      name: {{ .Release.Name }}-uno-secret
      key: ADMIN_KEY
      optional: true
{{- if .Values.config.genai.defaultModel }}
- name: UNO_GENAI_DEFAULT_MODEL
  value: {{ .Values.config.genai.defaultModel | quote }}
{{- else if and .Values.config.genai .Values.config.genai.defaultVertexAiModel }}
- name: UNO_GENAI_DEFAULT_MODEL
  value: {{ .Values.config.genai.defaultVertexAiModel | quote }}
{{- end }}
{{- /* Active models per provider for AI Agent selection */ -}}
{{- range $provider, $providerConfig := .Values.config.genai.providers }}
{{- if $providerConfig.activeModels }}
- name: UNO_GENAI_PLATFORM_{{ upper $provider | replace "." "_" }}_MODELS_ACTIVE
  value: {{ join "," $providerConfig.activeModels | quote }}
{{- end }}
{{- end }}
{{- /* Backward compatibility for old agentModels structure */ -}}
{{- if and .Values.config.genai .Values.config.genai.agentModels .Values.config.genai.agentModels.vertexAiModels (not .Values.config.genai.providers.vertexai.activeModels) (not .Values.config.genai.providers.vertexai.models) }}
- name: UNO_GENAI_PLATFORM_VERTEXAI_MODELS_ACTIVE
  value: {{ .Values.config.genai.agentModels.vertexAiModels | quote }}
{{- end }}
{{- if and .Values.config.genai .Values.config.genai.agentModels .Values.config.genai.agentModels.openAiModels (not .Values.config.genai.providers.openai.activeModels) (not .Values.config.genai.providers.openai.models) }}
- name: UNO_GENAI_PLATFORM_OPENAI_MODELS_ACTIVE
  value: {{ .Values.config.genai.agentModels.openAiModels | quote }}
{{- end }}
{{- if and .Values.config.genai .Values.config.genai.agentModels .Values.config.genai.agentModels.bedrockModels (not .Values.config.genai.providers.bedrock.activeModels) (not .Values.config.genai.providers.bedrock.models) }}
- name: UNO_GENAI_PLATFORM_BEDROCK_MODELS_ACTIVE
  value: {{ .Values.config.genai.agentModels.bedrockModels | quote }}
{{- end }}
{{- if and .Values.config.genai .Values.config.genai.agentModels .Values.config.genai.agentModels.ollamaModels (not .Values.config.genai.providers.ollama.activeModels) (not .Values.config.genai.providers.ollama.models) }}
- name: UNO_GENAI_PLATFORM_OLLAMA_MODELS_ACTIVE
  value: {{ .Values.config.genai.agentModels.ollamaModels | quote }}
{{- end }}
- name: UNO_GENAI_METERED
  value: {{ .Values.config.genai.metered | quote }}
{{- /* Service configuration with estimated tokens */ -}}
{{- if .Values.config.genai.serviceConfig }}
{{- /* Backward compatibility: support old internalAgentsModel */ -}}
{{- $defaultBackwardModel := .Values.config.genai.internalAgentsModel | default .Values.config.genai.defaultVertexAiModel }}
{{- range $service, $config := .Values.config.genai.serviceConfig }}
{{- if ne $service "defaultModel" }}
{{- if $config.model }}
- name: UNO_GENAI_SERVICE_CONFIG_{{ upper $service }}_MODEL
  value: {{ $config.model | quote }}
{{- else if $defaultBackwardModel }}
- name: UNO_GENAI_SERVICE_CONFIG_{{ upper $service }}_MODEL
  value: {{ $defaultBackwardModel | quote }}
{{- end }}
{{- if $config.estimatedInputTokens }}
- name: UNO_GENAI_SERVICE_CONFIG_{{ upper $service }}_ESTIMATED_INPUT_TOKENS
  value: {{ $config.estimatedInputTokens | quote }}
{{- end }}
{{- if $config.estimatedOutputTokens }}
- name: UNO_GENAI_SERVICE_CONFIG_{{ upper $service }}_ESTIMATED_OUTPUT_TOKENS
  value: {{ $config.estimatedOutputTokens | quote }}
{{- end }}
{{- end }}
{{- end }}
{{- end }}
{{- /* Model list and cost configuration */ -}}
{{- range $provider, $providerConfig := .Values.config.genai.providers }}
{{- if $providerConfig.models }}
{{- $modelNames := list }}
{{- range $model := $providerConfig.models }}
{{- $modelNames = append $modelNames $model.name }}
{{- if $model.inputCost }}
- name: UNO_GENAI_PLATFORM_{{ upper $provider | replace "." "_" }}_COST_{{ $model.name | upper | replace "." "_" | replace "-" "_" }}_INPUT
  value: {{ printf "%.10g" $model.inputCost | quote }}
{{- end }}
{{- if $model.outputCost }}
- name: UNO_GENAI_PLATFORM_{{ upper $provider | replace "." "_" }}_COST_{{ $model.name | upper | replace "." "_" | replace "-" "_" }}_OUTPUT
  value: {{ printf "%.10g" $model.outputCost | quote }}
{{- end }}
{{- if $model.divider }}
- name: UNO_GENAI_PLATFORM_{{ upper $provider | replace "." "_" }}_COST_{{ $model.name | upper | replace "." "_" | replace "-" "_" }}_DIVIDER
  value: {{ printf "%.0f" $model.divider | quote }}
{{- end }}
{{ end }}
{{- /* Generate comma-separated list of model names for this provider */ -}}
- name: UNO_GENAI_PLATFORM_{{ upper $provider | replace "." "_" }}_MODELS
  value: {{ join "," $modelNames | quote }}
{{- end }}
{{- end }}
{{- if .Values.config.genai.maxUserPrompts }}
- name: UNO_GENAI_AGENT_MAX_USER_PROMPT_FOR_CONTEXT
  value: {{ .Values.config.genai.maxUserPrompts | quote }}
{{- end }}
{{- if .Values.config.genai.maxActionPerConversation }}
- name: UNO_GENAI_AGENT_MAX_ACTION
  value: {{ .Values.config.genai.maxActionPerConversation | quote }}
{{- end }}
{{- if .Values.config.genai.maxUnattendedActions }}
- name: UNO_GENAI_AGENT_MAX_UNATTENDED
  value: {{ .Values.config.genai.maxUnattendedActions | quote }}
{{- end }}
{{- if .Values.global.cloudCredentials.gcp.serviceFile }}
- name: GOOGLE_APPLICATION_CREDENTIALS
  value: /security/credentials/gcp-vertexai-svc.json
{{- end }}
{{- /* Backward compatibility: new values take precedence */ -}}
{{- if .Values.global.cloudCredentials.gcp.location }}
- name: UNO_GENAI_PLATFORM_VERTEXAI_LOCATION
  value: {{ .Values.global.cloudCredentials.gcp.location | quote }}
{{- else if and .Values.config.genai .Values.config.genai.vertexAiModelsLocation }}
- name: UNO_GENAI_PLATFORM_VERTEXAI_LOCATION
  value: {{ .Values.config.genai.vertexAiModelsLocation | quote }}
{{- else }}
- name: UNO_GENAI_PLATFORM_VERTEXAI_LOCATION
  value: "global"
{{- end }}
{{- if .Values.config.genai.timeout }}
- name: UNO_GENAI_ENDPOINT_TIMEOUT
  value: {{ .Values.config.genai.timeout | quote }}
{{- end }}
{{- if .Values.global.cloudCredentials.gcp.projectId }}
- name: UNO_GENAI_PLATFORM_VERTEXAI_PROJECT_ID
  value: {{ .Values.global.cloudCredentials.gcp.projectId | quote }}
{{- end }}
{{- if .Values.global.cloudCredentials.aws.accessKeyId }}
- name: UNO_GENAI_PLATFORM_BEDROCK_ACCESSKEY
  value: {{ .Values.global.cloudCredentials.aws.accessKeyId | quote }}
{{- end }}
- name: UNO_GENAI_PLATFORM_BEDROCK_SECRET
  valueFrom:
    secretKeyRef:
      {{- if kindIs "map" .Values.global.cloudCredentials.aws.secretAccessKey }}
      {{- include "uno.credential.secretKeyRef" .Values.global.cloudCredentials.aws.secretAccessKey | nindent 6 }}
      {{- else }}
      name: {{ .Release.Name }}-cloud-credentials
      key: AWS_SECRET_KEY
      {{- end }}
      optional: true
{{- if .Values.global.cloudCredentials.aws.region }}
- name: UNO_GENAI_PLATFORM_BEDROCK_LOCATION
  value: {{ .Values.global.cloudCredentials.aws.region | quote }}
{{- end }}
{{- if .Values.global.cloudCredentials.aws.roleArn }}
- name: UNO_GENAI_PLATFORM_BEDROCK_ROLE
  value: {{ .Values.global.cloudCredentials.aws.roleArn | quote }}
{{- end }}
{{- if .Values.global.cloudCredentials.azure.serviceUrl }}
- name: UNO_GENAI_PLATFORM_AZUREOPENAI_URL
  value: {{ .Values.global.cloudCredentials.azure.serviceUrl | quote }}
{{- end }}
- name: UNO_GENAI_PLATFORM_AZUREOPENAI_API_KEY
  valueFrom:
    secretKeyRef:
      {{- if kindIs "map" .Values.global.cloudCredentials.azure.apiKey }}
      {{- include "uno.credential.secretKeyRef" .Values.global.cloudCredentials.azure.apiKey | nindent 6 }}
      {{- else }}
      name: {{ .Release.Name }}-cloud-credentials
      key: AZURE_AI_SERVICE_APIKEY
      {{- end }}
      optional: true
{{- if .Values.global.cloudCredentials.openai.baseUrl }}
- name: UNO_GENAI_PLATFORM_OPENAI_BASE_URL
  value: {{ .Values.global.cloudCredentials.openai.baseUrl | quote }}
{{- end }}
{{- if and .Values.global.cloudCredentials.openai.baseUrl .Values.global.cloudCredentials.openai.genaiUri }}
- name: UNO_GENAI_PLATFORM_OPENAI_URL
  value: {{ printf "%s%s" .Values.global.cloudCredentials.openai.baseUrl .Values.global.cloudCredentials.openai.genaiUri | quote}}
{{- end }}
- name: UNO_GENAI_PLATFORM_OPENAI_API_KEY
  valueFrom:
    secretKeyRef:
      {{- if kindIs "map" .Values.global.cloudCredentials.openai.apiKey }}
      {{- include "uno.credential.secretKeyRef" .Values.global.cloudCredentials.openai.apiKey | nindent 6 }}
      {{- else }}
      name: {{ .Release.Name }}-cloud-credentials
      key: OPEN_AI_SERVICE_APIKEY
      {{- end }}
      optional: true
{{- if .Values.global.cloudCredentials.ollama.baseUrl }}
- name: UNO_GENAI_PLATFORM_OLLAMA_BASE_URL
  value: {{ .Values.global.cloudCredentials.ollama.baseUrl | quote }}
{{- end }}
{{- if .Values.global.cloudCredentials.ollama.authType }}
- name: UNO_GENAI_PLATFORM_OLLAMA_AUTH_TYPE
  value: {{ .Values.global.cloudCredentials.ollama.authType | quote }}
{{- end }}
{{- if .Values.global.cloudCredentials.ollama.basicAuthUsername }}
- name: UNO_GENAI_PLATFORM_OLLAMA_AUTH_BASIC_USERNAME
  value: {{ .Values.global.cloudCredentials.ollama.basicAuthUsername | quote }}
{{- end }}
{{- if .Values.global.cloudCredentials.ollama.basicAuthPassword }}
- name: UNO_GENAI_PLATFORM_OLLAMA_AUTH_BASIC_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ .Release.Name }}-cloud-credentials
      key: OLLAMA_BASIC_AUTH_PASSWORD
      optional: false
{{- end }}
{{- if .Values.global.cloudCredentials.ollama.bearerToken }}
- name: UNO_GENAI_PLATFORM_OLLAMA_AUTH_BEARER_TOKEN
  valueFrom:
    secretKeyRef:
      name: {{ .Release.Name }}-cloud-credentials
      key: OLLAMA_BEARER_TOKEN
      optional: false
{{- end }}
{{- end -}}
{{/*
URL of the AI gateway, from the single source of truth agenticFabric.config.aiGateway.

Args: root context (.).
Returns: "<schema>://<host>:<port>" (each part tpl-rendered).
Raises: fail via `required` when schema/host/port is missing.
*/}}
{{- define "uno.agenticFabricAIGatewayURL" -}}
{{- $gw := required "agenticFabric.config.aiGateway is required when global.enableAgenticFabric=true" .Values.agenticFabric.config.aiGateway -}}
{{- $schema := required "agenticFabric.config.aiGateway.schema is required" $gw.schema -}}
{{- $host := required "agenticFabric.config.aiGateway.host is required" $gw.host -}}
{{- $port := required "agenticFabric.config.aiGateway.port is required" $gw.port -}}
{{- printf "%s://%s:%s" (tpl (toString $schema) .) (tpl (toString $host) .) (tpl (toString $port) .) -}}
{{- end -}}

{{/*
In-cluster URL of one Agentic Fabric service, derived from what the fabric subchart renders.

Args: (list $root "<key under agenticFabric>"), e.g. (list . "frontendBFF"). The key must name a
fabric service block with `name` and `port` (policyManager, guardrail, memory, eval, frontendBFF).
Returns: "<scheme>://<fabric fullname>-<svc.name>:<svc.port>".
- name:   fabric helper agenticFabric.fullname, so nameOverride/fullnameOverride are honoured.
- scheme: https unless agenticFabric.certificates.enabled is false (then http); the Service port
          itself does not change, only the listener behind the named targetPort does.
- port:   agenticFabric.<key>.port.
Raises: fail via `required` when the service block or its name/port is missing.

Why not the previous hard-coded "https://<fullName>-agenticfabric-<name>:<port>": it ignored
certificates.enabled and any fullnameOverride, so it could silently diverge from the Service.
The subchart context is built exactly as in uno.agenticFabricTLSSecretName. `dig ... true` and
`required` are used instead of relying on subchart defaults being merged into .Values.agenticFabric.
Thread-safety: pure function, no shared state.
*/}}
{{- define "uno.agenticFabricInternalURL" -}}
{{- $root := index . 0 -}}
{{- $key := index . 1 -}}
{{- $fabric := $root.Values.agenticFabric | default dict -}}
{{- $svc := required (printf "agenticFabric.%s is required" $key) (index $fabric $key) -}}
{{- $ctx := dict "Values" $fabric "Chart" (dict "Name" "agenticFabric") "Release" $root.Release "Template" $root.Template "Capabilities" $root.Capabilities -}}
{{- $scheme := ternary "https" "http" (dig "certificates" "enabled" true $fabric) -}}
{{- $name := required (printf "agenticFabric.%s.name is required" $key) $svc.name -}}
{{- $port := required (printf "agenticFabric.%s.port is required" $key) $svc.port -}}
{{- printf "%s://%s-%s:%s" $scheme (include "agenticFabric.fullname" $ctx) $name (toString $port) -}}
{{- end -}}

{{/*
Name of the Agentic Fabric internal TLS leaf Secret (tls.crt, tls.key, ca.crt), so the
engine can trust the fabric services' HTTPS endpoints.

Delegates to the fabric subchart's own "agenticFabric.tls.cert.name" helper, so the name
always matches what the subchart creates (fullnameOverride, nameOverride,
certificates.certSecretName/useCustomizedCert are all honoured). The subchart helper reads
.Values/.Chart/.Release from its context, so a subchart-shaped context is built here:
.Values.agenticFabric is the subchart's values (defaults included) and the Chart.Name is
the dependency alias "agenticFabric", which is what Helm gives the subchart.

Args: root context (.).
Returns: the Secret name, or "" when global.enableAgenticFabric is false or
agenticFabric.certificates.enabled is false (no Secret exists then).
*/}}
{{- define "uno.agenticFabricTLSSecretName" -}}
{{- $global := .Values.global | default dict -}}
{{- $fabric := .Values.agenticFabric | default dict -}}
{{- $certs := $fabric.certificates | default dict -}}
{{- if and (eq (toString ($global.enableAgenticFabric | default false)) "true") $certs.enabled -}}
{{- $ctx := dict "Values" $fabric "Chart" (dict "Name" "agenticFabric") "Release" .Release "Template" .Template "Capabilities" .Capabilities -}}
{{- include "agenticFabric.tls.cert.name" $ctx -}}
{{- end -}}
{{- end -}}

{{/*
Guard for the builder <-> bundled Langfuse telemetry auto-wiring. Renders nothing.

Args: root context (.).
Returns: nothing.
Raises: fail when
  (i) agenticAIBuilder.telemetry.autoconfigureLangfuseWithFabric=true but
      agenticFabric.langfuse.enabled=false: the builder would be auto-wired to a Service that does
      not exist; or
  (ii) the builder's hard-coded auto-default host/Secret name differ from what the fabric
      derives (custom langfuse.fullnameOverride / web port).
Active only when global.enableAgenticFabric and global.enableAgenticAIBuilder are true AND
agenticAIBuilder.telemetry.autoconfigureLangfuseWithFabric is true (bool or string) AND both
agenticAIBuilder.telemetry.inferenceEndpoint and telemetryBaseUrl are empty, i.e. exactly when the
builder would auto-wire. User-set endpoints win, so the guard is then inactive. Both subcharts must
render because only then are both template sets loaded; this uses the builder subchart condition
from Chart.yaml, not the enableAgenticAIBuilder helper (which also treats fabric-on as builder-on).

Why a guard instead of deriving: sibling subcharts cannot read each other's values and Helm cannot
derive one value from another, so the builder keeps a literal constant and this check turns drift
into a render error with the fix in the message.
✅ fails loudly at render time. ❌ the opposite case (flag false, Langfuse on) is the default and
is deliberately NOT rejected.
Thread-safety: pure function, no shared state.
*/}}
{{- define "uno.agenticFabricLangfuse.validate" -}}
{{- $global := .Values.global | default dict -}}
{{- $fabric := .Values.agenticFabric | default dict -}}
{{- $builder := .Values.agenticAIBuilder | default dict -}}
{{- if and (eq (toString (get $global "enableAgenticFabric")) "true") (eq (toString (get $global "enableAgenticAIBuilder")) "true") (eq (toString (dig "telemetry" "autoconfigureLangfuseWithFabric" "" $builder)) "true") (empty (toString (dig "telemetry" "inferenceEndpoint" "" $builder))) (empty (toString (dig "telemetry" "telemetryBaseUrl" "" $builder))) -}}
{{- if not (dig "langfuse" "enabled" false $fabric) -}}
{{- fail "agenticAIBuilder.telemetry.autoconfigureLangfuseWithFabric is true but agenticFabric.langfuse.enabled is false: the Agentic AI Builder telemetry would be auto-wired to a Langfuse that is not deployed. Set agenticFabric.langfuse.enabled=true, or set agenticAIBuilder.telemetry.autoconfigureLangfuseWithFabric=false." -}}
{{- end -}}
{{- $ctx := dict "Values" $fabric "Chart" (dict "Name" "agenticFabric") "Release" .Release "Template" .Template "Capabilities" .Capabilities -}}
{{- $fabricHost := include "agenticFabric.langfuse.host" $ctx -}}
{{- $builderHost := include "agenticbuilder.telemetry.langfuseHost" . -}}
{{- if ne $fabricHost $builderHost -}}
{{- fail (printf "agenticFabric.langfuse.fullnameOverride/web port resolve to %s but the builder auto-default is %s; set agenticAIBuilder.telemetry.inferenceEndpoint and telemetryBaseUrl explicitly" $fabricHost $builderHost) -}}
{{- end -}}
{{- $fabricSecret := include "agenticFabric.langfuse.secretName" $ctx -}}
{{- $builderSecret := include "agenticbuilder.telemetry.langfuseSecretName" . -}}
{{- if ne $fabricSecret $builderSecret -}}
{{- fail (printf "agenticFabric.langfuse secret name resolves to %s but the builder auto-default is %s; set agenticAIBuilder.telemetry.inferenceEndpoint and telemetryBaseUrl explicitly" $fabricSecret $builderSecret) -}}
{{- end -}}
{{- end -}}
{{- end -}}
