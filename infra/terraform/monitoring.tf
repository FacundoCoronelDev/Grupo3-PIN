locals {
  monitoring_dir = abspath("${path.module}/../../monitoring")

  # Archivos del stack (sin el .env local, que lo genera Terraform).
  monitoring_files = sort([
    for f in fileset(local.monitoring_dir, "**") : f if f != ".env"
  ])

  # Hash de todo el contenido: si cambia cualquier archivo, se vuelve a desplegar.
  monitoring_hash = sha256(join("", [
    for f in local.monitoring_files : "${f}:${filesha256("${local.monitoring_dir}/${f}")}"
  ]))

  vm_connection = {
    host        = "127.0.0.1"
    port        = var.ssh_host_port
    user        = "vagrant"
    private_key = tls_private_key.vm.private_key_openssh
  }
}

# Contraseña de admin de Grafana: se genera y queda solo en el estado de Terraform.
# Verla con: terraform output -raw grafana_admin_password
resource "random_password" "grafana_admin" {
  length  = 20
  special = false
}

# 5a. (Opcional) Login en GHCR dentro de la VM, solo si el paquete de la imagen es privado.
resource "terraform_data" "ghcr_login" {
  # nonsensitive: Terraform no deja usar un valor sensible en count; acá solo se expone "hay token o no".
  count            = nonsensitive(var.ghcr_token != "") ? 1 : 0
  triggers_replace = [terraform_data.docker.id, var.ghcr_username, sha256(var.ghcr_token)]

  connection {
    type        = "ssh"
    host        = local.vm_connection.host
    port        = local.vm_connection.port
    user        = local.vm_connection.user
    private_key = local.vm_connection.private_key
    timeout     = "5m"
  }

  # El token viaja como archivo para que no aparezca en la línea de comandos ni en la salida.
  provisioner "file" {
    content     = var.ghcr_token
    destination = "/tmp/ghcr-token"
  }

  provisioner "remote-exec" {
    inline = [
      "sudo docker login ghcr.io --username '${var.ghcr_username}' --password-stdin < /tmp/ghcr-token",
      "rm -f /tmp/ghcr-token",
    ]
  }
}

# 5b. Copia la carpeta monitoring/ a la VM y levanta el stack con Docker Compose.
resource "terraform_data" "monitoring" {
  triggers_replace = [
    terraform_data.docker.id,
    local.monitoring_hash,
    var.app_image,
  ]

  depends_on = [terraform_data.ghcr_login]

  connection {
    type        = "ssh"
    host        = local.vm_connection.host
    port        = local.vm_connection.port
    user        = local.vm_connection.user
    private_key = local.vm_connection.private_key
    timeout     = "5m"
  }

  # Borra la copia anterior para no dejar archivos viejos (los datos están en volúmenes de Docker).
  provisioner "remote-exec" {
    inline = [
      "rm -rf ~/monitoring",
      "mkdir -p ~/monitoring",
    ]
  }

  # La barra final copia el contenido de la carpeta dentro de ~/monitoring.
  provisioner "file" {
    source      = "${local.monitoring_dir}/"
    destination = "/home/vagrant/monitoring"
  }

  # .env con la imagen de la app y la contraseña de Grafana (no está en el repo).
  provisioner "file" {
    content     = <<-EOT
      APP_IMAGE=${var.app_image}
      GRAFANA_ADMIN_USER=admin
      GRAFANA_ADMIN_PASSWORD=${random_password.grafana_admin.result}
    EOT
    destination = "/home/vagrant/monitoring/.env"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod 600 ~/monitoring/.env",
      "cd ~/monitoring",
      "sudo docker compose pull --quiet",
      # --force-recreate: los contenedores vuelven a leer prometheus.yml y el provisioning de Grafana.
      "sudo docker compose up -d --force-recreate --remove-orphans",
      "sudo docker compose ps",
    ]
  }
}
