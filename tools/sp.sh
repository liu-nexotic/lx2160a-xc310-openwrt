#!/bin/bash
export http_proxy=http://10.1.0.36:2092 https_proxy=http://10.1.0.36:2092
DEBIAN_FRONTEND=noninteractive apt-get -y -qq install sshpass >/dev/null 2>&1
which sshpass
