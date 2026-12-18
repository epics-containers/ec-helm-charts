{{- /*
Validate ioc-instance.usbDevices for the whole group before rendering any IOC.

Every IOC shares the one ioc-instance block, so each device must carry an ioc
key naming the IOC that owns it.

Fails for:
  - a device with no ioc tag
  - a device whose ioc tag matches no NAME in iocs
  - two devices tagged to different IOCs with identical selector attributes
    (every key except name and ioc), which would compete for one device
*/ -}}
{{- define "ioc-group.validateUsbDevices" -}}

{{- /*
  Collect the valid NAMEs. A malformed iocs entry is reported by the main loop
  in "ioc-group", so skip the device checks rather than report a misleading
  unknown tag first.
*/ -}}
{{- $names := list -}}
{{- $iocsValid := true -}}
{{- range $vars := .Values.iocs | default list -}}
  {{- if and (kindIs "map" $vars) $vars.NAME -}}
    {{- $names = append $names (toString $vars.NAME) -}}
  {{- else -}}
    {{- $iocsValid = false -}}
  {{- end -}}
{{- end -}}

{{- $instance := get .Values "ioc-instance" -}}
{{- if and $iocsValid (kindIs "map" $instance) -}}
  {{- $validNames := printf "\"%s\"" (join "\", \"" $names) -}}
  {{- $selectorOwners := dict -}}
  {{- range $index, $device := $instance.usbDevices | default list -}}
    {{- $label := printf "usbDevices[%d] '%s'" $index (toString ($device.name | default "")) -}}

    {{- /* untagged device */ -}}
    {{- if or (not (hasKey $device "ioc")) (kindIs "invalid" $device.ioc) -}}
      {{- fail (printf "ERROR - %s has no 'ioc' tag. Every device in an ioc-group must be tagged with the NAME of the IOC that owns it." $label) -}}
    {{- end -}}

    {{- /* unknown tag */ -}}
    {{- $tag := toString $device.ioc -}}
    {{- if not (has $tag $names) -}}
      {{- fail (printf "ERROR - %s is tagged ioc: '%s', which matches no NAME in iocs. Valid NAMEs: %s." $label $tag $validNames) -}}
    {{- end -}}

    {{- /*
      duplicate selectors across IOCs: build a canonical key from the sorted
      selector attributes. A device with no selectors is left for ioc-instance
      to report.
    */ -}}
    {{- $attrs := list -}}
    {{- range $key := without (keys $device | sortAlpha) "name" "ioc" -}}
      {{- $attrs = append $attrs (printf "%s=%s" $key (toString (index $device $key))) -}}
    {{- end -}}
    {{- if $attrs -}}
      {{- $selector := join ", " $attrs -}}
      {{- $owner := get $selectorOwners $selector -}}
      {{- if and $owner (ne $owner.ioc $tag) -}}
        {{- fail (printf "ERROR - %s (IOC '%s') and %s (IOC '%s') have identical selectors [%s] - give each device a distinguishing attribute." $owner.label $owner.ioc $label $tag $selector) -}}
      {{- end -}}
      {{- if not $owner -}}
        {{- $_ := set $selectorOwners $selector (dict "ioc" $tag "label" $label) -}}
      {{- end -}}
    {{- end -}}

  {{- end -}} {{- /* end range usbDevices */ -}}
{{- end -}} {{- /* end if $iocsValid */ -}}
{{- end -}} {{- /* end define ioc-group.validateUsbDevices */ -}}
