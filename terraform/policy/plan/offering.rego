package main

import rego.v1

offering_data contains r if {
	some r in input.configuration.root_module.resources
	r.mode == "data"
	r.type == "cloudstack_service_offering"
}

# P2-a: 오퍼링 data 블록의 이름 필터는 상수여야 하고 허용 목록 안에 있어야 한다
deny contains msg if {
	some r in offering_data
	some f in r.expressions.filter
	f.name.constant_value == "name"
	not f.value.constant_value in allowed_offerings
	msg := sprintf("P2 offering: %s 의 오퍼링 %q 은(는) 허용 목록 %v 에 없다 (Large 이상 금지)", [r.address, f.value.constant_value, allowed_offerings])
}

deny contains msg if {
	some r in offering_data
	some f in r.expressions.filter
	f.name.constant_value == "name"
	not f.value.constant_value
	msg := sprintf("P2 offering: %s 의 오퍼링 이름 필터는 상수여야 한다 (변수·표현식 금지)", [r.address])
}

# P2-b: 모듈에 넘기는 offering_id 는 반드시 data.cloudstack_service_offering.* 를 참조해야 한다 (ID 하드코딩 금지)
deny contains msg if {
	some name, mc in input.configuration.root_module.module_calls
	refs := object.get(mc.expressions.offering_id, "references", [])
	not any_offering_ref(refs)
	msg := sprintf("P2 offering: module.%s 의 offering_id 는 data.cloudstack_service_offering.* 를 참조해야 한다", [name])
}

any_offering_ref(refs) if {
	some ref in refs
	startswith(ref, "data.cloudstack_service_offering.")
}
