output "ips" {
  description = "에이전트 사설 IP 목록"
  value       = cloudstack_instance.agent[*].ip_address
}

output "names" {
  description = "에이전트 VM 이름 목록"
  value       = cloudstack_instance.agent[*].name
}

output "ids" {
  description = "에이전트 VM ID 목록"
  value       = cloudstack_instance.agent[*].id
}
