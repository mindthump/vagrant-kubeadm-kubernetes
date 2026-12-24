# Install Kubernetes with `kubeadm`

Updated from the original notes. Version numbers below are placeholders — before a study session, check [kubernetes.io/releases](https://kubernetes.io/releases/) and the current CKA exam curriculum page for the version the exam actually targets, and set `KUBERNETES_VERSION` / `CRIO_VERSION` accordingly.

## All Nodes

### Pre-flight Checks

* Disable swap. `kubeadm init`/`join` fail on nodes with active swap unless the cluster is explicitly configured for it, which the CKA curriculum does not assume.

```
sudo swapoff -a
sudo sed -i '/ swap / s/^/#/' /etc/fstab
```

* Confirm unique hostname, MAC address, and `product_uuid` per node. This bites people constantly on cloned Vagrant/VM images.

```
hostnamectl
ip link
sudo cat /sys/class/dmi/id/product_uuid
```

* Open the required ports if a firewall is active. Control plane needs 6443, 2379-2380, 10250-10252; workers need 10250 and the NodePort range 30000-32767.

### Kernel Prep

From the "Container Runtimes" page.

* Load kernel modules and bridge networking.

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

CRI-O's packaging moved off the old `devel:kubic:libcontainers` OpenSUSE Build Service project. It now lives under `isv:/cri-o:/stable:/$CRIO_VERSION` on the same host, and installs alongside the `pkgs.k8s.io` Kubernetes repo rather than a separate `libcontainers` keyring. Match `CRIO_VERSION` to `KUBERNETES_VERSION`'s minor release.

* Set environment variables.

```
KUBERNETES_VERSION=v1.34
CRIO_VERSION=v1.34
OS=xUbuntu_24.04
```

* Add the Kubernetes and CRI-O repos.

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

* Install and start CRI-O.

```
sudo apt-get update
sudo apt-get install -y cri-o
sudo systemctl daemon-reload
sudo systemctl enable crio --now
```

### Install Kubernetes

From the "Installing kubeadm" page, "Installing kubeadm, kubelet and kubectl" section.

Note: Copy code from page, but edit out the non-node instructions.

```
sudo apt-get update
sudo apt-get install -y apt-transport-https ca-certificates curl
sudo apt-get install -y kubelet kubeadm kubectl
sudo apt-mark hold kubelet kubeadm kubectl
```

The keyring/repo setup for this is already done above, shared with the CRI-O step — no need to repeat it.

### Configure crictl

Useful once you're troubleshooting pods directly against the CRI instead of through `kubectl`, and it's a skill the exam expects.

```
cat <<EOF | sudo tee /etc/crictl.yaml
runtime-endpoint: unix:///var/run/crio/crio.sock
image-endpoint: unix:///var/run/crio/crio.sock
timeout: 10
debug: false
EOF
```

## Control Plane Only

### Create a Cluster

From "Creating a cluster with kubeadm" page.

* First, get the control plane's IP address.

```
ip addr
```

* Use the IP address in the `--apiserver-advertise-address` argument. The `--pod-network-cidr` depends on which CNI you choose — see the Pod Network notes below for the right value.

```
sudo kubeadm init --apiserver-advertise-address=1.2.3.4 --pod-network-cidr=192.168.0.0/16
```

* Set up the control plane's kubeconfig; this is at the end of the `kubeadm init` output. Note that `/etc/kubernetes/admin.conf` is a serious _super-user_.

```
mkdir -p $HOME/.kube
sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config
```

## Each Worker Node

* Join the worker nodes. The exact code is at the end of the `kubeadm init` output. The join token expires after 24 hours by default; if it's gone stale, regenerate it from the control plane rather than reusing an old one.

```
kubeadm join 192.168.56.2:6443 --token rqcmcw.977q2qwkx73ihj1p \
        --discovery-token-ca-cert-hash sha256:428e4eab0b607d66ddf30154a723fa2cc6c920a7c5fe4b059d8e4b13be689503
```

```
# on the control plane, if the token has expired
kubeadm token create --print-join-command
```

## Notes

For me, using Vagrant has had some pitfalls.

### kubelet

`kubelet` needs a little extra pre-setup because it assumes `eth0` is the correct interface, but Vagrant sets this to the common host interface, so it needs to use `eth1`. This is how VKK does it, but it needs `jq` installed.

```
local_ip="$(ip --json a s | jq -r '.[] | if .ifname == "eth1" then .addr_info[] | if .family == "inet" then .local else empty end else empty end')"
cat > /etc/default/kubelet << EOF
KUBELET_EXTRA_ARGS=--node-ip=$local_ip
${ENVIRONMENT}
EOF
```

Udemy uses a simpler method.

```
ADDRESS="$(ip -4 addr show $IFNAME | grep "inet" | head -1 |awk '{print $2}' | cut -d/ -f1)"
```

### DNS

Using the Udemy setup had DNS problems, apparently (unproven) it involves Flannel and CoreDNS being set up before the pod network. The CoreDNS pods start in the original kube CIDR (?) but then workers have trouble seeing the DNS. Restarting the `kube-dns` deployment seems to clear this up, but it would be nice to know how this is going wrong and take preventitive measures. VKK does not have this problem, but they use Calico.

### containerd

Udemy (and many others) use `containerd` as the container runtime. My problem with this is it does not play nice with `systemd` based OSes. You need to monkey with `/etc/containerd/config.toml`, and even that seems to have problems.

Today, that's just stupid. I think they're fixing that in the latest but all the demos are behind. Udemy replaces just part of the config but that seems to cause other trouble. The right way seems to be to put in the default config then turn on the SystemdCgroup flag.

```
containerd config default > /etc/containerd/config.toml
# ... or just edit this by hand (but that means not doing it all in one go)
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
systemctl restart containerd
```

I have just been going with `cri-o` (the approved solution).

### Pod Network

What a pain in the ass.

There are at least a dozen and they all have quirks. I get that they each do different things but frankly I just want something to install with minimal work.

* Weave was my former pick, but Weaveworks shut down in 2024 and Weave Net is now unmaintained/archived. Don't start a new cluster on it.

* Flannel is still simple and still maintained, uses CIDR `10.244.0.0/16` by default. Good default choice for a study lab.

* Calico is powerful and still actively developed, uses CIDR `192.168.0.0/16` by default. VKK uses it; docs are more involved but it's worth knowing since it's common in production and shows up conceptually on the exam (NetworkPolicy support in particular — Flannel alone doesn't enforce NetworkPolicy).

* Cilium is increasingly the real-world default (eBPF-based, strong NetworkPolicy/observability story) and worth a look even though it's not the traditional CKA-lab choice.
