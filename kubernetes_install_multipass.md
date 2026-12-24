# Install Kubernetes with `kubeadm` on Multipass

Adapted from the general kubeadm/CRI-O notes for a [Multipass](https://multipass.run/) VM lab. Multipass launches real VMs (QEMU/hyperkit/vz/Hyper-V depending on host), so the actual `kubeadm`/CRI-O mechanics are unchanged from a bare-metal or Vagrant install — the differences here are all in provisioning and networking.

Version numbers are placeholders — check [kubernetes.io/releases](https://kubernetes.io/releases/) and the current CKA exam curriculum page before a study session, and set `KUBERNETES_VERSION` / `CRIO_VERSION` accordingly.

## Provision the VMs (host machine)

Run these from your Mac, not inside a VM.

* Pick an Ubuntu image and launch one instance per node. Multipass's default allocation (often 1 CPU / 1GB RAM) is below `kubeadm`'s preflight minimum of 2 CPUs / 2GB RAM per node, so size up explicitly.

```
multipass launch --name k8s-cp --cpus 2 --memory 2G --disk 10G 24.04
multipass launch --name k8s-worker1 --cpus 2 --memory 2G --disk 10G 24.04
multipass launch --name k8s-worker2 --cpus 2 --memory 2G --disk 10G 24.04
```

* Confirm they're up and note their IPs. Nodes on Multipass's default private network can already reach each other — no bridging needed for the cluster itself.

```
multipass list
```

* Only bridge to your Mac's LAN if you want the VMs reachable from other machines on your network (e.g. to hit a NodePort from your phone). Not required for the cluster to function.

```
multipass networks
multipass set local.bridged-network=en0
multipass set local.k8s-cp.bridged=true
```

* Shell into a node for the rest of the steps.

```
multipass shell k8s-cp
```

## All Nodes

Run inside each VM (`multipass shell <name>`), or push a script via `multipass exec <name> -- bash -c '...'`.

### Pre-flight Checks

* Swap. Multipass's stock Ubuntu images ship with no swap configured, so this is usually a no-op — keep it anyway as a safety net in case the image changes.

```
sudo swapoff -a
sudo sed -i '/ swap / s/^/#/' /etc/fstab
```

* Hostname and IP. Multipass auto-generates a unique hostname and machine-id per instance at launch, so the manual "check for cloned-VM collisions" step from a Vagrant-based lab isn't needed here. Just confirm the interface name and IP — Multipass VMs typically present a single NIC named `ens3` or `enp0s1`, not `eth0`/`eth1`, so there's no NAT-vs-host-only interface split to work around.

```
hostnamectl
ip addr
```

* Firewall. Multipass's stock images ship with `ufw` inactive, so this is usually moot, but confirm:

```
sudo ufw status
```

### Kernel Prep

From the "Container Runtimes" page.

```
cat <<EOF | sudo tee /etc/modules-load.d/k8s.conf
overlay
br_netfilter
EOF

sudo modprobe overlay
sudo modprobe br_netfilter

cat <<EOF | sudo tee /etc/sysctl.d/k8s.conf
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF

sudo sysctl --system
```

### Install CRI-O

Match `OS` to whichever Ubuntu image tag you actually launched (`multipass launch ... 24.04` → `xUbuntu_24.04`), and match `CRIO_VERSION` to `KUBERNETES_VERSION`'s minor release.

```
KUBERNETES_VERSION=v1.34
CRIO_VERSION=v1.34
OS=xUbuntu_24.04
```

```
sudo mkdir -p -m 755 /etc/apt/keyrings

curl -fsSL https://pkgs.k8s.io/core:/stable:/$KUBERNETES_VERSION/deb/Release.key | \
  sudo gpg --batch --yes --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/$KUBERNETES_VERSION/deb/ /" | \
  sudo tee /etc/apt/sources.list.d/kubernetes.list

curl -fsSL https://download.opensuse.org/repositories/isv:/cri-o:/stable:/$CRIO_VERSION/deb/Release.key | \
  sudo gpg --batch --yes --dearmor -o /etc/apt/keyrings/cri-o-apt-keyring.gpg
echo "deb [signed-by=/etc/apt/keyrings/cri-o-apt-keyring.gpg] https://download.opensuse.org/repositories/isv:/cri-o:/stable:/$CRIO_VERSION/deb/ /" | \
  sudo tee /etc/apt/sources.list.d/cri-o.list
```

```
sudo apt-get update
sudo apt-get install -y cri-o
sudo systemctl daemon-reload
sudo systemctl enable crio --now
```

### Install Kubernetes

The keyring/repo setup is already done above, shared with the CRI-O step.

```
sudo apt-get update
sudo apt-get install -y apt-transport-https ca-certificates curl
sudo apt-get install -y kubelet kubeadm kubectl
sudo apt-mark hold kubelet kubeadm kubectl
```

### Configure crictl

```
cat <<EOF | sudo tee /etc/crictl.yaml
runtime-endpoint: unix:///var/run/crio/crio.sock
image-endpoint: unix:///var/run/crio/crio.sock
timeout: 10
debug: false
EOF
```

## Control Plane Only (`k8s-cp`)

* Get the control plane's IP — either from inside the VM, or from the host with `multipass info k8s-cp`. Multipass assigns this via DHCP on its internal network; it can change across host reboots unless pinned, so re-check it before rejoining a stopped cluster rather than reusing a stale address.

```
ip addr
```

* Init the cluster. `--pod-network-cidr` depends on the CNI you pick — see Pod Network below.

```
sudo kubeadm init --apiserver-advertise-address=<k8s-cp IP> --pod-network-cidr=192.168.0.0/16
```

* Set up kubeconfig.

```
mkdir -p $HOME/.kube
sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config
```

## Each Worker Node

* Join using the command printed at the end of `kubeadm init`. Tokens expire after 24 hours; regenerate from the control plane if it's gone stale.

```
kubeadm join <k8s-cp IP>:6443 --token <token> \
        --discovery-token-ca-cert-hash sha256:<hash>
```

```
# on the control plane, if the token has expired
kubeadm token create --print-join-command
```

## Pod Network

* Weave is defunct (Weaveworks shut down in 2024); don't use it for a new cluster.
* Flannel — simple, maintained, default CIDR `10.244.0.0/16`. Good default for a study lab.
* Calico — more capable, actively developed, default CIDR `192.168.0.0/16`. Worth it if you want to practice NetworkPolicy, since Flannel alone doesn't enforce it.
* Cilium — the increasingly common real-world default (eBPF-based); worth knowing conceptually even if you go with Flannel or Calico for the lab itself.

## Multipass-specific gotchas

* Snapshots — Multipass supports instance snapshots (`multipass snapshot <name>`), which is a fast way to checkpoint a working cluster state before practicing a risky exam scenario, then restore instead of rebuilding from scratch.
* Stopping/starting — `multipass stop`/`multipass start` suspend and resume the VMs; IPs can shift on start, so re-verify with `multipass list` before assuming the old advertise-address and worker `/etc/kubernetes/kubelet.conf` entries are still valid. If they've drifted, it's usually simplest to just re-`kubeadm join` the affected workers.
* Shared folders — `multipass mount` can share a host directory into a VM if you want to edit manifests from your Mac in your usual editor and apply them from inside the VM.
* Architecture — if you're ever on Apple Silicon rather than Intel, confirm the CRI-O OBS repo has arm64 builds for your chosen `CRIO_VERSION` before relying on it; coverage occasionally lags behind amd64.
