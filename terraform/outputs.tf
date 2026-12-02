output "server_ip" {
  description = "k3s 서버(컨트롤 플레인) 사설 IP"
  value       = module.k3s_server.ip
}

output "server_name" {
  description = "k3s 서버 VM 이름 (= 노드 이름)"
  value       = module.k3s_server.name
}

output "agent_ips" {
  description = "k3s 에이전트 사설 IP 목록"
  value       = module.k3s_agent.ips
}

output "agent_names" {
  description = "k3s 에이전트 VM 이름 목록 (= 노드 이름)"
  value       = module.k3s_agent.names
}

output "k3s_token" {
  description = "k3s 조인 토큰 (state 에만 저장, 출력은 가림)"
  value       = random_password.k3s_token.result
  sensitive   = true
}

output "kubeconfig_command" {
  description = "VPN 연결 후 맥북에서 kubeconfig 를 가져오는 명령"
  value       = "../config/scripts/fetch-kubeconfig.sh ${module.k3s_server.ip}"
}

# Ansible 인벤토리 형식. terraform output -raw ansible_inventory > inventory.ini
output "ansible_inventory" {
  description = "Ansible 인벤토리 (ini)"
  value       = <<-EOT
    [k3s_server]
    ${module.k3s_server.ip}

    [k3s_agent]
    %{for ip in module.k3s_agent.ips~}
    ${ip}
    %{endfor~}

    [k3s_cluster:children]
    k3s_server
    k3s_agent

    [all:vars]
    ansible_user=ubuntu
  EOT
}
