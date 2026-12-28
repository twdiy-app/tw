{{- define "server.tenantDatabaseEnv" -}}
- name: DATABASE_HOST
  value: {{ .Values.database.host | quote }}
- name: DATABASE_PORT
  value: {{ .Values.database.port | quote }}
- name: DATABASE_NAME
  value: {{ .Values.database.name | quote }}
- name: DATABASE_TENANT_USERNAME
  value: tw_tenant
- name: DATABASE_TENANT_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ .Values.database.existingSecret | quote }}
      key: DATABASE_TENANT_PASSWORD
{{- end -}}
