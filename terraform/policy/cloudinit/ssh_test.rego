package main

import rego.v1

good := {
	"ssh_pwauth": false, "disable_root": true,
	"users": [{"name": "ubuntu", "lock_passwd": true, "ssh_authorized_keys": ["ssh-ed25519 AAAA"]}],
}

test_good_cloudinit if {
	count(deny) == 0 with input as good
}

test_pwauth_true_denied if {
	some msg in deny with input as object.union(good, {"ssh_pwauth": true})
	contains(msg, "ssh_pwauth")
}

test_password_denied if {
	some msg in deny with input as object.union(good, {"password": "ubuntu"})
	contains(msg, "password")
}

test_unlocked_user_denied if {
	some msg in deny with input as object.union(good, {"users": [{"name": "ubuntu", "lock_passwd": false, "ssh_authorized_keys": ["k"]}]})
	contains(msg, "lock_passwd")
}
