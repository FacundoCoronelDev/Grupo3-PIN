output "vm_name" {
  value = var.vm_name
}

output "ssh_command" {
  description = "Comando para entrar a la VM por SSH."
  value       = "ssh -i \"${local_sensitive_file.vm_private_key.filename}\" -p ${var.ssh_host_port} vagrant@127.0.0.1"
}

output "urls" {
  description = "Servicios accesibles desde el host (una vez levantados en la VM)."
  value = {
    for name, port in var.forwarded_ports : name => "http://${var.host_bind_ip}:${port}"
  }
}

output "grafana_admin_password" {
  description = "Contraseña del usuario admin de Grafana. Verla con: terraform output -raw grafana_admin_password"
  value       = random_password.grafana_admin.result
  sensitive   = true
}
