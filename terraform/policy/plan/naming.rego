package main

import rego.v1

# P1: VM 이름에 학번 접미사 필수
deny contains msg if {
	some rc in instances
	name := rc.change.after.name
	not endswith(name, sprintf("-%s", [student_id]))
	msg := sprintf("P1 naming: %s 의 name=%q 은(는) '-%s'(학번)으로 끝나야 한다", [rc.address, name, student_id])
}
