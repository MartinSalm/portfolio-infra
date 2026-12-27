variable "server_type" {
  description = "Hetzner server type. CAX = ARM (Ampere)."
  type        = string
  default     = "cax11"
}

variable "location" {
  description = "Hetzner data centre: nbg1 (Nuremberg), fsn1 (Falkenstein) or hel1 (Helsinki)."
  type        = string
  default     = "hel1"
}

variable "ssh_public_key_path" {
  description = "Public key allowed to log in as root."
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "k3s_version" {
  description = "k3s release installed on the first boot. Changing it later doesn't upgrade a running server."
  type        = string
  default     = "v1.37.4+k3s1"
}
