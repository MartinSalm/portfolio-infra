resource "hcloud_ssh_key" "admin" {
  name       = "portfolio-admin"
  public_key = file(pathexpand(var.ssh_public_key_path))
}

resource "hcloud_firewall" "portfolio" {
  name = "portfolio"

  rule {
    description = "SSH"
    direction   = "in"
    protocol    = "tcp"
    port        = "22"
    source_ips  = ["0.0.0.0/0", "::/0"]
  }

  rule {
    description = "HTTP"
    direction   = "in"
    protocol    = "tcp"
    port        = "80"
    source_ips  = ["0.0.0.0/0", "::/0"]
  }

  rule {
    description = "HTTPS"
    direction   = "in"
    protocol    = "tcp"
    port        = "443"
    source_ips  = ["0.0.0.0/0", "::/0"]
  }

  rule {
    description = "Ping"
    direction   = "in"
    protocol    = "icmp"
    source_ips  = ["0.0.0.0/0", "::/0"]
  }
}

resource "hcloud_server" "portfolio" {
  name         = "portfolio"
  server_type  = var.server_type
  location     = var.location
  image        = "ubuntu-26.04"
  ssh_keys     = [hcloud_ssh_key.admin.id]
  firewall_ids = [hcloud_firewall.portfolio.id]
  user_data    = templatefile("${path.module}/cloud-init.yaml", { k3s_version = var.k3s_version })

  public_net {
    ipv4_enabled = true
    ipv6_enabled = true
  }
}
