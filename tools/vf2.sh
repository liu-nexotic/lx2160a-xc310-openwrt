#!/bin/sh
ubus -S call network.device status | grep -o "bridge-members...[^]]*]"
ip -br link | grep -E "eth|br-lan"
