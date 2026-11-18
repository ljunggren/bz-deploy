#!/bin/bash
cd "$(dirname "$0")/.."
ansible-playbook -i inventories/commander-bh commander.yml --tags=deploy "$@"
