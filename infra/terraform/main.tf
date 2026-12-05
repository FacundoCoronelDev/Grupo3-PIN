locals {
  cache_dir  = abspath("${path.module}/.cache")
  powershell = ["PowerShell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command"]

  # Reglas de NAT con formato de VBoxManage: nombre,protocolo,ip_host,puerto_host,ip_guest,puerto_guest
  port_forwarding_rules = concat(
    ["ssh,tcp,${var.host_bind_ip},${var.ssh_host_port},,22"],
    [for name, port in var.forwarded_ports : "${name},tcp,${var.host_bind_ip},${port},,${port}"],
  )
}

# Clave pública "insegura" de Vagrant: la imagen base solo acepta esta clave
# para el primer acceso. Se reemplaza enseguida por una clave propia.
data "http" "vagrant_insecure_key" {
  url = "https://raw.githubusercontent.com/hashicorp/vagrant/main/keys/vagrant"
}

# Clave SSH propia de la VM.
resource "tls_private_key" "vm" {
  algorithm = "ED25519"
}

resource "local_sensitive_file" "vm_private_key" {
  filename        = "${local.cache_dir}/id_ed25519"
  content         = tls_private_key.vm.private_key_openssh
  file_permission = "0600"
}

# 1. Descarga la imagen base, verifica su hash y la extrae (se cachea en .cache/).
resource "terraform_data" "base_image" {
  triggers_replace = [var.box_url, var.box_sha256]

  provisioner "local-exec" {
    interpreter = local.powershell
    command     = "& '${path.module}/scripts/get-box.ps1'"
    environment = {
      CACHE_DIR  = local.cache_dir
      BOX_URL    = var.box_url
      BOX_SHA256 = var.box_sha256
    }
  }
}

# 2. Crea la VM con VBoxManage (import + CPU/RAM + NAT con reenvío de puertos) y la arranca.
resource "terraform_data" "vm" {
  triggers_replace = [
    terraform_data.base_image.id,
    var.vm_name,
    var.cpus,
    var.memory_mb,
    local.port_forwarding_rules,
  ]

  # Lo guarda en el estado para poder borrar la VM en "terraform destroy".
  input = {
    vboxmanage     = var.vboxmanage_path
    vm_name        = var.vm_name
    destroy_script = abspath("${path.module}/scripts/destroy-vm.ps1")
  }

  provisioner "local-exec" {
    interpreter = local.powershell
    command     = "& '${path.module}/scripts/create-vm.ps1'"
    environment = {
      VBOXMANAGE = var.vboxmanage_path
      VM_NAME    = var.vm_name
      CACHE_DIR  = local.cache_dir
      CPUS       = tostring(var.cpus)
      MEMORY_MB  = tostring(var.memory_mb)
      NAT_RULES  = join(";", local.port_forwarding_rules)
    }
  }

  provisioner "local-exec" {
    when        = destroy
    interpreter = ["PowerShell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command"]
    command     = "& '${self.input.destroy_script}'"
    environment = {
      VBOXMANAGE = self.input.vboxmanage
      VM_NAME    = self.input.vm_name
    }
  }
}

# 3. Primer acceso con la clave de Vagrant: instala la clave propia y quita la insegura.
resource "terraform_data" "ssh_key" {
  triggers_replace = [terraform_data.vm.id, tls_private_key.vm.public_key_openssh]

  connection {
    type        = "ssh"
    host        = "127.0.0.1"
    port        = var.ssh_host_port
    user        = "vagrant"
    private_key = data.http.vagrant_insecure_key.response_body
    timeout     = "10m"
  }

  provisioner "remote-exec" {
    inline = [
      "printf '%s\\n' '${trimspace(tls_private_key.vm.public_key_openssh)}' > ~/.ssh/authorized_keys",
      "chmod 600 ~/.ssh/authorized_keys",
    ]
  }
}

# 4. Instala Docker Engine y el plugin de Compose dentro de la VM.
resource "terraform_data" "docker" {
  triggers_replace = [terraform_data.ssh_key.id, filesha256("${path.module}/scripts/install-docker.sh")]

  connection {
    type        = "ssh"
    host        = "127.0.0.1"
    port        = var.ssh_host_port
    user        = "vagrant"
    private_key = tls_private_key.vm.private_key_openssh
    timeout     = "10m"
  }

  provisioner "file" {
    source      = "${path.module}/scripts/install-docker.sh"
    destination = "/tmp/install-docker.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "sed -i 's/\\r$//' /tmp/install-docker.sh",
      "sudo bash /tmp/install-docker.sh",
    ]
  }
}
