variable "vboxmanage_path" {
  description = "Ruta a VBoxManage.exe en el host Windows."
  type        = string
  default     = "C:/Program Files/Oracle/VirtualBox/VBoxManage.exe"
}

variable "vm_name" {
  description = "Nombre de la VM en VirtualBox."
  type        = string
  default     = "grupo3-pin-monitoring"
}

variable "cpus" {
  description = "Cantidad de vCPU de la VM."
  type        = number
  default     = 2
}

variable "memory_mb" {
  description = "Memoria RAM de la VM en MB."
  type        = number
  default     = 4096
}

# Imagen oficial de Ubuntu 22.04 (formato Vagrant box: OVF + VMDK).
# Canonical solo conserva algunas compilaciones fechadas: si la URL da 404,
# elegí una carpeta más nueva en https://cloud-images.ubuntu.com/jammy/
# y copiá el hash de su archivo SHA256SUMS.
variable "box_url" {
  description = "URL de la imagen base (Vagrant box de Ubuntu 22.04)."
  type        = string
  default     = "https://cloud-images.ubuntu.com/jammy/20261109/jammy-server-cloudimg-amd64-vagrant.box"
}

variable "box_sha256" {
  description = "SHA-256 esperado de la imagen base."
  type        = string
  default     = "e49acde608371878e2ad542affdbcbff2ee467b0232d8d3cc166195a9e716c10"
}

variable "ssh_host_port" {
  description = "Puerto del host que se reenvía al SSH (22) de la VM."
  type        = number
  default     = 2222
}

variable "forwarded_ports" {
  description = "Puertos TCP reenviados del host a la VM (mismo número en ambos lados)."
  type        = map(number)
  default = {
    prometheus = 9090
    grafana    = 3000
    app        = 8080
  }
}

variable "host_bind_ip" {
  description = "IP del host donde escuchan los reenvíos. 127.0.0.1 = solo esta PC."
  type        = string
  default     = "127.0.0.1"
}

# --- Despliegue del stack de monitoreo (monitoring.tf) ---

variable "app_image" {
  description = "Imagen de la app publicada por el CI en GHCR, por ejemplo ghcr.io/facundocoroneldev/grupo3-pin-api:<sha>."
  type        = string

  validation {
    condition     = can(regex("^ghcr\\.io/[a-z0-9._/-]+(:[A-Za-z0-9._-]+|@sha256:[a-f0-9]{64})$", var.app_image))
    error_message = "app_image tiene que ser una imagen de GHCR con tag o digest, en minúsculas (ghcr.io/<dueño>/grupo3-pin-api:<sha>)."
  }
}

variable "ghcr_username" {
  description = "Usuario de GitHub para descargar la imagen si el paquete de GHCR es privado."
  type        = string
  default     = ""
}

variable "ghcr_token" {
  description = "Token de GitHub con permiso read:packages. Vacío = la imagen es pública y no hace falta login."
  type        = string
  default     = ""
  sensitive   = true
}
