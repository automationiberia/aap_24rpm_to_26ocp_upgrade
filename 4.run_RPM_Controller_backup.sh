#!/usr/bin/env bash

virtctl -n aap24vms ssh root@rhel8-aap24-controller --identity-file=~/.ssh/demoredhat -c "cd ~/ansible-automation-platform-setup-bundle-2.4-13.4-x86_64 && ./setup.sh -b"

