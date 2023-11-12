# Upgrade Kubernetes

## CONTROL PLANE NODE

##### Unhold packages; install `kubeadm`; upgrade cluster; drain master; install and restart `kubelet`; hold packages

<pre>
apt <span style=color:red>update</span>
<span style=color:red>apt-mark unhold</span> kubeadm kubelet kubectl
apt <span style=color:red>install</span> -y kubeadm=1.28.2-00
kubeadm <span style=color:red>upgrade apply</span> v1.28.2  <span style=color:green><<== Note the 'v' !!</span>
kubectl <span style=color:red>drain</span> master--ignore-daemonsets <span style=color:blue>[ --delete-emptydir-data ] [--force]</span>
apt <span style=color:red>update</span>
apt <span style=color:red>install</span> -y kubelet=1.28.2-00 kubectl=1.28.2-00
systemctl <span style=color:red>daemon-reload</span>
systemctl <span style=color:red>restart kubelet</span>
<span style=color:red>apt-mark hold</span> kubeadm kubelet kubectl
</pre>

##### Uncordon master; <span style=color:green>untaint master;</span> drain workers (each before upgrade)
<pre>
kubectl <span style=color:red>uncordon</span> master
kubectl taint master node-role.kubernetes.io/control-plane:NoSchedule-  <span style=color:green><<== Untaint only if instructed</span>
kubectl <span style=color:red>drain</span> node01 --ignore-daemonsets <span style=color:blue>[ --delete-emptydir-data ] [--force]</span>
</pre>

## WORKER NODES (EACH)

##### Unhold packages; install `kubeadm`; upgrade node; install and restart `kubelet`; hold packages

<pre>
ssh worker-node01
apt update
<span style=color:red>apt-mark unhold</span> kubeadm kubelet kubectl
apt <span style=color:red>install</span> -y kubeadm=1.28.2-00
kubeadm <span style=color:red>upgrade node</span>
apt <span style=color:red>install</span> -y kubelet=1.28.2-00 kubectl=1.28.2-00
systemctl <span style=color:red>daemon-reload</span>
systemctl <span style=color:red>restart kubelet</span>
<span style=color:red>apt-mark hold</span> kubeadm kubelet kubectl
</pre>

#### uncordon workers on master
<pre>
kubectl <span style=color:red>uncordon</span> node01
</pre>
