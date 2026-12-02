package main

import rego.v1

inst(name) := {
	"address": sprintf("module.x.cloudstack_instance.%s", [name]),
	"type": "cloudstack_instance",
	"change": {"actions": ["create"], "after": {"name": name}},
}

off(addr, value) := {
	"address": addr, "mode": "data", "type": "cloudstack_service_offering",
	"expressions": {"filter": [{"name": {"constant_value": "name"}, "value": {"constant_value": value}}]},
}

good_input := {
	"resource_changes": [inst("d2house-server-1-32224332"), inst("d2house-agent-1-32224332")],
	"configuration": {"root_module": {
		"resources": [off("data.cloudstack_service_offering.small", "Small")],
		"module_calls": {"k3s_server": {"expressions": {"offering_id": {"references": ["data.cloudstack_service_offering.medium.id", "data.cloudstack_service_offering.medium"]}}}},
	}},
}

test_good_plan_passes if {
	count(deny) == 0 with input as good_input
}

test_name_without_student_id_denied if {
	bad := json.patch(good_input, [{"op": "add", "path": "/resource_changes/-", "value": inst("web-1")}])
	some msg in deny with input as bad
	startswith(msg, "P1 naming")
}

test_large_offering_denied if {
	bad := json.patch(good_input, [{"op": "add", "path": "/configuration/root_module/resources/-", "value": off("data.cloudstack_service_offering.large", "Large")}])
	some msg in deny with input as bad
	startswith(msg, "P2 offering")
}

test_hardcoded_offering_id_denied if {
	bad := json.patch(good_input, [{"op": "replace", "path": "/configuration/root_module/module_calls/k3s_server/expressions/offering_id", "value": {"constant_value": "1234-abcd"}}])
	some msg in deny with input as bad
	startswith(msg, "P2 offering")
}

test_too_many_instances_denied if {
	bad := json.patch(good_input, [{"op": "replace", "path": "/resource_changes", "value": [inst("a-1-32224332"), inst("a-2-32224332"), inst("a-3-32224332"), inst("a-4-32224332"), inst("a-5-32224332"), inst("a-6-32224332")]}])
	some msg in deny with input as bad
	startswith(msg, "P3 quota")
}

test_delete_not_counted if {
	del := {"address": "x", "type": "cloudstack_instance", "change": {"actions": ["delete"], "before": {"name": "old"}}}
	count(deny) == 0 with input as json.patch(good_input, [{"op": "add", "path": "/resource_changes/-", "value": del}])
}
