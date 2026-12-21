{{- /*
Resolve ioc-instance.usbDevices for one IOC in the group, returned as JSON.

Every IOC shares the one ioc-instance block, so each usbDevices entry is a
template instantiated once per IOC: a {{ VAR }} placeholder in any string
value is replaced with that IOC's variable VAR from its iocs entry, e.g.

  usbDevices:
    - name: "mff-{{ NAME }}"
      vendor: "0403"
      product: "faf0"
      serial: "{{ SERIAL }}"

Fails for:
  - a placeholder naming a variable this IOC does not define
  - two IOCs whose resolved device has identical selector attributes (every
    key except name), which would compete for one device - usually a device
    with no per IOC placeholder

Arguments (a dict):
  devices - the shared ioc-instance.usbDevices list
  vars    - this IOC's entry from iocs
  name    - this IOC's NAME
  owners  - a dict shared across IOCs, recording which IOC owns each selector
*/ -}}
{{- define "ioc-group.usbDevices" -}}
{{- $resolved := list -}}
{{- range $index, $device := .devices | default list -}}
  {{- $out := dict -}}
  {{- range $key, $value := $device -}}
    {{- if kindIs "string" $value -}}
      {{- range $var, $sub := $.vars -}}
        {{- $pattern := printf "\\{\\{\\s*%s\\s*\\}\\}" (regexQuoteMeta $var) -}}
        {{- $value = regexReplaceAllLiteral $pattern $value (toString $sub) -}}
      {{- end -}}
      {{- $left := regexFind "\\{\\{[^}]*\\}\\}" $value -}}
      {{- if $left -}}
        {{- fail (printf "ERROR - usbDevices[%d] %s: '%s' has no matching variable in the iocs entry for NAME '%s'" $index $key $left $.name) -}}
      {{- end -}}
    {{- end -}}
    {{- $_ := set $out $key $value -}}
  {{- end -}}
  {{- $resolved = append $resolved $out -}}

  {{- /*
    duplicate selectors across IOCs: build a canonical key from the sorted
    selector attributes. A device with no selectors is left for ioc-instance
    to report.
  */ -}}
  {{- $attrs := list -}}
  {{- range $key := without (keys $out | sortAlpha) "name" -}}
    {{- $attrs = append $attrs (printf "%s=%s" $key (toString (index $out $key))) -}}
  {{- end -}}
  {{- if $attrs -}}
    {{- $selector := join ", " $attrs -}}
    {{- $owner := get $.owners $selector -}}
    {{- if and $owner (ne $owner $.name) -}}
      {{- fail (printf "ERROR - usbDevices[%d] resolves to identical selectors [%s] for IOCs '%s' and '%s', which would compete for one device - use a {{ VAR }} placeholder to give each IOC a distinguishing attribute." $index $selector $owner $.name) -}}
    {{- end -}}
    {{- $_ := set $.owners $selector $.name -}}
  {{- end -}}
{{- end -}} {{- /* end range .devices */ -}}
{{- toJson $resolved -}}
{{- end -}} {{- /* end define ioc-group.usbDevices */ -}}
