#!/bin/bash
# Run on the DevStack host after each reboot
set -e
ip addr show br-ex | grep -q 172.24.4.1 || sudo ip addr add 172.24.4.1/24 dev br-ex
sudo ip link set br-ex up
systemctl is-active --quiet apt-cacher-ng || sudo systemctl start apt-cacher-ng
echo "br-ex: $(ip -4 -br addr show br-ex)"
