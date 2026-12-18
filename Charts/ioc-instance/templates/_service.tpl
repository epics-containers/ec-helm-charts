{{- define "ioc-instance.service" -}}

{{/*
  Use with to access ioc-instance key.
  Required because .ioc-instance is illegal because of the hyphen.
*/}}
{{ with get .Values "ioc-instance" }}

# when not using hostNetwork, create a service with a cluster-assigned IP
# TODO - we could introduce this service to hostNetwork IOCs too: for review.
{{- if not .hostNetwork }}
apiVersion: v1
kind: Service
metadata:
  name: {{ $.Release.Name }}
  labels:
    app: {{ $.Release.Name }}
    location: {{ $.Values.global.location }}
    domain: {{ $.Values.global.domain }}
    ioc: "true"
spec:
  selector:
    app: {{ $.Release.Name }}
  type: ClusterIP
  ports:
    - name: ca-server-tcp
      port: {{ .caServerPort | default 5064 }}
      targetPort: {{ .caServerPort | default 5064 }}
      protocol: TCP
    - name: ca-server-udp
      port: {{ .caServerPort | default 5064 }}
      targetPort: {{ .caServerPort | default 5064 }}
      protocol: UDP
    - name: ca-repeater-tcp
      port: {{ add1 (.caServerPort | default 5064) }}
      targetPort: {{ add1 (.caServerPort | default 5064) }}
      protocol: TCP
    - name: ca-repeater-udp
      port: {{ add1 (.caServerPort | default 5064) }}
      targetPort: {{ add1 (.caServerPort | default 5064) }}
      protocol: UDP
    - name: pva-server-tcp
      port: {{ .pvaServerPort | default 5075 }}
      targetPort: {{ .pvaServerPort | default 5075 }}
      protocol: TCP
    - name: pva-server-udp
      port: {{ .pvaServerPort | default 5075 }}
      targetPort: {{ .pvaServerPort | default 5075 }}
      protocol: UDP
    - name: pva-broadcast-tcp
      port: {{ add1 (.pvaServerPort | default 5075) }}
      targetPort: {{ add1 (.pvaServerPort | default 5075) }}
      protocol: TCP
    - name: pva-broadcast-udp
      port: {{ add1 (.pvaServerPort | default 5075) }}
      targetPort: {{ add1 (.pvaServerPort | default 5075) }}
      protocol: UDP
{{- end }} {{/* end if not .hostNetwork */}}

{{/*
  A LoadBalancer Service for extra TCP ports, e.g. an ffmpegServer MJPEG
  stream, rendered with or without hostNetwork. It gives clients an address
  that follows the pod across nodes. Many IOCs can share one MetalLB IP when
  they set the same sharedIP key and use distinct ports. MetalLB only shares an
  IP between pods on different nodes when externalTrafficPolicy is Cluster.
  The loadBalancerIPs annotation exists from MetalLB 0.13. Its
  metallb.universe.tf prefix is deprecated since 0.14.9 but still accepted;
  it is used so that clusters older than 0.14.9 work. MetalLB needs no
  NodePorts, so none are allocated.

  A port item gives its number as port, or as env: the name of a variable in
  this instance's env list. In an ioc-group that list includes the IOC's own
  variables, so each IOC in the group gets its own port.
*/}}
{{- $hostNetwork := .hostNetwork }}
{{- $env := .env | default list }}
{{- with .loadBalancer }}
{{- if and .ip .ports }}
{{- if not $hostNetwork }}
---
{{- end }}
apiVersion: v1
kind: Service
metadata:
  name: {{ $.Release.Name }}-lb
  labels:
    app: {{ $.Release.Name }}
    location: {{ $.Values.global.location }}
    domain: {{ $.Values.global.domain }}
    ioc: "true"
  annotations:
    metallb.universe.tf/loadBalancerIPs: {{ .ip | quote }}
    {{- with .sharedIP }}
    metallb.universe.tf/allow-shared-ip: {{ . | quote }}
    {{- end }}
spec:
  selector:
    app: {{ $.Release.Name }}
  type: LoadBalancer
  externalTrafficPolicy: Cluster
  allocateLoadBalancerNodePorts: false
  ports:
    {{- range .ports }}
    {{- if eq (hasKey . "port") (hasKey . "env") }}
    {{- fail (printf "ERROR - %s: loadBalancer port %q must set exactly one of port or env" $.Release.Name (toString .name)) }}
    {{- end }}
    {{- $port := .port }}
    {{- if hasKey . "env" }}
    {{- $var := toString .env }}
    {{- $value := "" }}
    {{- $found := false }}
    {{- range $env }}
    {{- if eq .name $var }}
    {{- if hasKey . "valueFrom" }}
    {{- fail (printf "ERROR - %s: loadBalancer port env %s is set by valueFrom; it needs a literal value" $.Release.Name $var) }}
    {{- end }}
    {{- $value = toString .value }}
    {{- $found = true }}
    {{- end }}
    {{- end }}
    {{- if not $found }}
    {{- fail (printf "ERROR - %s: loadBalancer port env %s is not in the instance's env list" $.Release.Name $var) }}
    {{- end }}
    {{- if or (not (regexMatch "^[0-9]+$" $value)) (lt (atoi $value) 1) (gt (atoi $value) 65535) }}
    {{- fail (printf "ERROR - %s: loadBalancer port env %s is %q, not an integer from 1 to 65535" $.Release.Name $var $value) }}
    {{- end }}
    {{- $port = atoi $value }}
    {{- end }}
    - name: {{ .name }}
      port: {{ $port }}
      targetPort: {{ $port }}
      protocol: {{ .protocol | default "TCP" }}
    {{- end }}
{{- end }} {{/* end if .ip and .ports */}}
{{- end }} {{/* end with .loadBalancer */}}

{{- end }} {{/* end with .ioc-instance */}}
{{- end }} {{/* end define "statefulset" */}}
