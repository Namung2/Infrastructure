locals {
  name = "${var.cluster_name}-server-1-${var.name_suffix}"

  user_data = templatefile("${path.module}/../../templates/cloud-init-server.tftpl", {
    hostname       = local.name
    cluster_name   = var.cluster_name
    ssh_public_key = var.ssh_public_key
    k3s_token      = var.k3s_token
    k3s_version    = var.k3s_version
    k3s_channel    = var.k3s_channel
  })
}

resource "cloudstack_instance" "server" {
  name             = local.name
  display_name     = local.name
  service_offering = var.offering_id
  network_id       = var.network_id
  template         = var.template_id
  zone             = var.zone
  root_disk_size   = var.root_disk_size
  expunge          = true
  user_data        = local.user_data
}
