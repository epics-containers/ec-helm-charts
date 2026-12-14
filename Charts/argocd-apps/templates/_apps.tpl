{{- define "ec-helm-charts.argocd-apps" -}}
{{- range $service, $settings := .Values.services }}
{{- /* Make sure settings is an empty dict if it is currently nil */ -}}
{{ $settings := default dict $settings -}}
{{ $settingsDestination := default dict $settings.destination -}}
{{ if ne $settings.removed true }}
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: {{ $service }}
  {{- /* A service that overrides destination.namespace moves its Application
         and project there too, as namespaces and projects map 1:1. */}}
  namespace: {{ coalesce $settings.appNamespace $settingsDestination.namespace $.Release.Namespace }}
  {{- with $settings.description }}
  annotations:
    epics-containers.github.io/description: {{ . | quote }}
  {{- end }}
  labels:
    {{- if eq $settings.enabled false }}
    STOPPED: "1"
    {{- end }}
  finalizers:
    - resources-finalizer.argocd.argoproj.io
spec:
  project: {{ coalesce $settings.project $settingsDestination.namespace $.Values.project $.Release.Namespace }}
  destination:
    namespace: {{ default $.Values.destination.namespace $settingsDestination.namespace }}
    name: {{ default $.Values.destination.name $settingsDestination.name }}
  source:
    repoURL: {{ default $.Values.source.repoURL $settings.repoURL }}
    path: services/{{ default $service $settings.serviceChart }}
    {{- /* Resolution order: this service's own targetRevision, then its
           group's entry in .Values.versions, then source.targetRevision.
           A group that has no matching versions entry fails the render, so
           a typo cannot silently leave a service out of a cutover. */ -}}
    {{- $groupRevision := $.Values.source.targetRevision }}
    {{- if not $settings.targetRevision }}
    {{- with $settings.group }}
    {{- $versions := default dict $.Values.versions }}
    {{- if not (hasKey $versions .) }}
    {{- fail (printf "services.%s.group %q has no matching entry in .Values.versions" $service .) }}
    {{- end }}
    {{- $groupRevision = index $versions . }}
    {{- end }}
    {{- end }}
    targetRevision: {{ default $groupRevision $settings.targetRevision }}
    helm:
      version: v3
      parameters:
        - name: global.enabled
          value: {{ eq $settings.enabled false | ternary false true | quote }}
        # pass the synced commit hash as a global value
        - name: global.commitHash
          value: $ARGOCD_APP_REVISION_SHORT
        - name: global.sourceRepo
          value: $ARGOCD_APP_SOURCE_REPO_URL
        - name: global.sourcePath
          value: $ARGOCD_APP_SOURCE_PATH
      {{- /* Merge labels into valuesObject.global.labels. Rendering the two
             separately would emit two sibling global: keys and YAML would
             silently keep only the last. The dedicated labels key wins on a
             clash: it is the narrower, schema-validated setting, like a
             parameter overriding valuesObject. */ -}}
      {{- $valuesObject := deepCopy (default dict $settings.valuesObject) }}
      {{- with $settings.labels }}
      {{- $valuesObject = mergeOverwrite $valuesObject (dict "global" (dict "labels" .)) }}
      {{- end }}
      {{- with $valuesObject }}
      valuesObject:
      {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with $settings.valuesFiles }}
      valueFiles:
      {{- toYaml . | nindent 8 }}
      {{- else }}
      valueFiles:
        - ../values.yaml
        - values.yaml
      {{- end }}
  syncPolicy:
    automated:

      prune: true
      selfHeal: true
    {{- /* Resolution order: this service's own syncOptions, then the
           root-level syncOptions, then the defaults below. The defaults live
           here rather than in values.yaml because this is a library chart,
           whose values never reach the including chart. Only a list replaces
           the level below: an empty list renders no syncOptions at all, while
           a null (a bare key, or one whose items are all commented out) falls
           through, so it cannot silently drop ApplyOutOfSyncOnly.

           RespectIgnoreDifferences=true is not a default: these Applications
           set no ignoreDifferences, and on Argo CD 3.6 it fails syncs that
           include some custom resources with "Failed to normalize target
           resources: expected kind, but got map" (argoproj/argo-cd#30675). */ -}}
    {{- $syncOptions := list "ApplyOutOfSyncOnly=true" }}
    {{- if kindIs "slice" (index $.Values "syncOptions") }}
    {{- $syncOptions = $.Values.syncOptions }}
    {{- end }}
    {{- if kindIs "slice" (index $settings "syncOptions") }}
    {{- $syncOptions = $settings.syncOptions }}
    {{- end }}
    {{- with $syncOptions }}
    syncOptions:
      {{- toYaml . | nindent 6 }}
    {{- end }}
---
{{- end -}}
{{- end -}}
{{- end -}}
