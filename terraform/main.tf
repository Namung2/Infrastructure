# 루트 모듈은 공통 값을 만들고 모듈을 호출하는 일만 한다.

# k3s 조인 토큰. state에만 저장되고 output은 sensitive 로 가린다.
resource "random_password" "k3s_token" {
  length  = 48
  special = false

  # 시크릿 유출 대응(S4): var.k3s_token_rotation 을 바꾸면 토큰을 재생성한다
  keepers = {
    rotation = var.k3s_token_rotation
  }
}

locals {
  common = {
    name_suffix    = var.name_suffix
    cluster_name   = var.cluster_name
    network_id     = var.shared_network_id
    zone           = data.cloudstack_zone.this.name
    template_id    = data.cloudstack_template.ubuntu.id
    root_disk_size = var.root_disk_size
    ssh_public_key = var.ssh_public_key
    k3s_token      = random_password.k3s_token.result
    k3s_version    = var.k3s_version
    k3s_channel    = var.k3s_channel
  }
}

# 컨트롤 플레인 1대 (Medium). Prometheus·Grafana 를 여기에 고정한다.
module "k3s_server" {
  source = "./modules/k3s-server"

  name_suffix    = local.common.name_suffix
  cluster_name   = local.common.cluster_name
  network_id     = local.common.network_id
  zone           = local.common.zone
  template_id    = local.common.template_id
  offering_id    = data.cloudstack_service_offering.medium.id
  root_disk_size = local.common.root_disk_size
  ssh_public_key = local.common.ssh_public_key
  k3s_token      = local.common.k3s_token
  k3s_version    = local.common.k3s_version
  k3s_channel    = local.common.k3s_channel
}

# 워커 N대 (Small). 서버 IP를 받아 cloud-init 에서 자동 조인한다.
module "k3s_agent" {
  source = "./modules/k3s-agent"

  instance_count = var.agent_count
  name_suffix    = local.common.name_suffix
  cluster_name   = local.common.cluster_name
  network_id     = local.common.network_id
  zone           = local.common.zone
  template_id    = local.common.template_id
  offering_id    = data.cloudstack_service_offering.small.id
  root_disk_size = local.common.root_disk_size
  ssh_public_key = local.common.ssh_public_key
  k3s_token      = local.common.k3s_token
  k3s_version    = local.common.k3s_version
  k3s_channel    = local.common.k3s_channel
  server_ip      = module.k3s_server.ip
}
