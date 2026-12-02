locals {
  names = [for i in range(var.instance_count) : "${var.cluster_name}-agent-${i + 1}-${var.name_suffix}"]
}

resource "cloudstack_instance" "agent" {
  count = var.instance_count

  name             = local.names[count.index]
  display_name     = local.names[count.index]
  service_offering = var.offering_id
  network_id       = var.network_id
  template         = var.template_id
  zone             = var.zone
  root_disk_size   = var.root_disk_size
  expunge          = true

  user_data = templatefile("${path.module}/../../templates/cloud-init-agent.tftpl", {
    hostname       = local.names[count.index]
    cluster_name   = var.cluster_name
    ssh_public_key = var.ssh_public_key
    k3s_token      = var.k3s_token
    k3s_version    = var.k3s_version
    k3s_channel    = var.k3s_channel
    server_ip      = var.server_ip
  })
}
