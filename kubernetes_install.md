# Install Kubernetes with `kubeadm`

## All Nodes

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

From the CRI-O GitHub page, "APT based operating systems" section.

* Set environment variables.

```
VERSION=1.28
OS=xUbuntu_22.04
```

* Install `cri-o` and `cri-o-runc`.

```
echo "deb [signed-by=/usr/share/keyrings/libcontainers-archive-keyring.gpg] https://download.opensuse.org/repositories/devel:/kubic:/libcontainers:/stable/$OS/ /" > /etc/apt/sources.list.d/devel:kubic:libcontainers:stable.list
echo "deb [signed-by=/usr/share/keyrings/libcontainers-crio-archive-keyring.gpg] https://download.opensuse.org/repositories/devel:/kubic:/libcontainers:/stable:/cri-o:/$VERSION/$OS/ /" > /etc/apt/sources.list.d/devel:kubic:libcontainers:stable:cri-o:$VERSION.list

mkdir -p /usr/share/keyrings
curl -L https://download.opensuse.org/repositories/devel:/kubic:/libcontainers:/stable/$OS/Release.key | gpg --dearmor -o /usr/share/keyrings/libcontainers-archive-keyring.gpg
curl -L https://download.opensuse.org/repositories/devel:/kubic:/libcontainers:/stable:/cri-o:/$VERSION/$OS/Release.key | gpg --dearmor -o /usr/share/keyrings/libcontainers-crio-archive-keyring.gpg

apt-get update
apt-get install cri-o cri-o-runc
```

* Start the crio service:

```
systemctl daemon-reload
systemctl enable crio --now
```

### Install Kubernetes

From the "Installing kubeadm" page, "Installing kubeadm, kubelet and kubectl" section

**Note: Copy code from page, but edit out the non-node instructions!**

```
sudo apt-get update
sudo apt-get install -y apt-transport-https ca-certificates curl
curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.28/deb/Release.key | sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.28/deb/ /' | sudo tee /etc/apt/sources.list.d/kubernetes.list
sudo apt-get update
sudo apt-get install -y kubelet kubeadm kubectl
sudo apt-mark hold kubelet kubeadm kubectl
```

## Control Plane Only

### Create a Cluster

From "Creating a cluster with kubeadm" page.

* First, get the control plane's IP address.

```
ip addr
```

* Use the IP address in the `--apiserver-advertise-address` argument, and the `--pod-network-cidr` is (sort of) determined by which networking solution provider you choose. Weave uses `10.32.0.0/12` and that seems to work. Flannel likes `10.244.0.0/16`.

```
kubeadm init --apiserver-advertise-address=1.2.3.4 --pod-network-cidr=10.32.0.0/12
```

* Set up the control plane's kubeconfig; this is at the end of the `kubeadm init` output. Note that `/etc/kubernetes/admin.conf` is a serious _super-user_!!

```
mkdir -p $HOME/.kube
sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config
```

## Each Worker Node

* Join the worker nodes. The exact code is at the end of the `kubeadm init` output.

```
kubeadm join 192.168.56.2:6443 --token rqcmcw.977q2qwkx73ihj1p \
        --discovery-token-ca-cert-hash sha256:428e4eab0b607d66ddf30154a723fa2cc6c920a7c5fe4b059d8e4b13be689503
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

* Weave is popular but needs to have the YAML file's `weave` container jiggered with an envvar IPALLOC_RANGE set to the pod network CIDR if it's not `10.32.0.0.12`. I now like this best... but who knows.

* Flannel seems to be a good bet but it may be causing CoreDNS problems.

* Calico seems really powerful. VKK uses it but I haven't investigated it because the docs are complicated.
