output "ipv4_address" {
  value = hcloud_server.portfolio.ipv4_address
}

output "ssh_command" {
  value = "ssh root@${hcloud_server.portfolio.ipv4_address}"
}
