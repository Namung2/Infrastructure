# 이미 있는 값을 읽어 온다 (조회 전용). 네트워크만 data source가 없어 var.shared_network_id 로 받는다.
data "cloudstack_zone" "this" {
  filter {
    name  = "name"
    value = var.zone_name
  }
}

data "cloudstack_template" "ubuntu" {
  template_filter = "featured"

  filter {
    name  = "name"
    value = var.template_name_regex
  }
}

# 오퍼링 이름은 정책(policy/plan/offering.rego)이 상수로 검사하므로 변수화하지 않는다.
data "cloudstack_service_offering" "small" {
  filter {
    name  = "name"
    value = "Small"
  }
}

data "cloudstack_service_offering" "medium" {
  filter {
    name  = "name"
    value = "Medium"
  }
}
