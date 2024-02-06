#!/bin/bash
#
# Setup for Node servers

set -euxo pipefail

config_path="/vagrant/configs"

# For local path provisioners
sudo mkdir -p /data
sudo chown -R 1000:1000 /data
sudo chmod -R 775 /data
