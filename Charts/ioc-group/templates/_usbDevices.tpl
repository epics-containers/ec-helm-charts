{{- /*
Return (as JSON) the usbDevices for one IOC, with {{ VAR }} in string values
replaced by that IOC's variable VAR.

Fails if a VAR is undefined for the IOC, or if two IOCs end up with identical
selectors (they would compete for one device).

Args: devices (usbDevices list), vars (the iocs entry), name (its NAME),
owners (dict of selector -> IOC NAME, shared across IOCs).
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

  {{- /* key on sorted selectors; no selectors is reported by ioc-instance */ -}}
  {{- $attrs := list -}}
  {{- range $key := without (keys $out | sortAlpha) "name" -}}
    {{- $attrs = append $attrs (printf "%s=%s" $key (toString (index $out $key))) -}}
  {{- end -}}
  {{- if $attrs -}}
    {{- $selector := join ", " $attrs -}}
    {{- $owner := get $.owners $selector -}}
    {{- if and $owner (ne $owner $.name) -}}
      {{- fail (printf "ERROR - usbDevices[%d] resolves to identical selectors [%s] for IOCs '%s' and '%s' - use a {{ VAR }} to make them differ." $index $selector $owner $.name) -}}
    {{- end -}}
    {{- $_ := set $.owners $selector $.name -}}
  {{- end -}}
{{- end -}} {{- /* end range .devices */ -}}
{{- toJson $resolved -}}
{{- end -}} {{- /* end define ioc-group.usbDevices */ -}}
