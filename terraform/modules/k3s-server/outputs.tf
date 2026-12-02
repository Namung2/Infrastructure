output "ip" {
  description = "서버 사설 IP"
  value       = cloudstack_instance.server.ip_address
}

output "name" {
  description = "서버 VM 이름"
  value       = cloudstack_instance.server.name
}

output "id" {
  description = "서버 VM ID"
  value       = cloudstack_instance.server.id
}
