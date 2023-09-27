# Upgrade Kubernetes

<!--TOC-->

## CONTROL PLANE NODES

### Prep control plane

<pre>
sudo apt <span style=color:red>update</span>
sudo <span style=color:red>apt-cache madison</span> kubeadm  <span style=color:green># get version numbers</span>
</pre>

### kubeadm

#### install
<pre>
sudo <span style=color:red>apt-mark unhold</span> kubeadm
apt <span style=color:red>update</span>
sudo apt <span style=color:red>install</span> -y kubeadm=1.28.2-00
sudo <span style=color:red>apt-mark hold</span> kubeadm
</pre>
<!--BREAK-->
#### upgrade plan/apply
<pre>
sudo kubeadm <span style=color:red>upgrade plan</span>
sudo kubeadm <span style=color:red>upgrade apply</span> v1.28.2  <span style=color:green><<== Note the 'v' !!</span>
</pre>
<span style=color:green>_Checkpoint: `kubectl version`_</span>

### kubelet & kubectl

#### drain
<pre>
kubectl <span style=color:red>drain</span> master-node --ignore-daemonsets <span style=color:blue>[ --delete-emptydir-data ]</span>
</pre>
#### install
<pre>
sudo <span style=color:red>apt-mark unhold</span> kubelet kubectl
apt <span style=color:red>update</span>
sudo apt <span style=color:red>install</span> -y kubelet=1.28.2-00 kubectl=1.28.2-00
sudo <span style=color:red>apt-mark hold</span> kubelet kubectl
</pre>
#### restart
<pre>
sudo systemctl <span style=color:red>daemon-reload</span>
sudo systemctl <span style=color:red>restart kubelet</span>
</pre>
#### uncordon
<pre>
kubectl <span style=color:red>uncordon</span> master-node
</pre>
<span style=color:green>_checkpoint: `kubectl get nodes`_</span>

## WORKER NODES

<pre>
ssh worker-node01
sudo apt update
</pre>

<!--BREAK-->
### kubeadm

#### install
<pre>
sudo <span style=color:red>apt-mark unhold</span> kubeadm
apt <span style=color:red>update</span>
sudo apt <span style=color:red>install</span> -y kubeadm=1.28.2-00
sudo <span style=color:red>apt-mark hold</span> kubeadm
</pre>
#### upgrade
<pre>
sudo kubeadm <span style=color:red>upgrade node</span>
</pre>

### kubelet & kubectl

#### drain
<pre>
kubectl <span style=color:red>drain</span> master-node --ignore-daemonsets <span style=color:blue>[ --delete-emptydir-data ]</span>
</pre>
#### install
<pre>
sudo <span style=color:red>apt-mark unhold</span> kubelet kubectl
apt <span style=color:red>update</span>
sudo apt <span style=color:red>install</span> -y kubelet=1.28.2-00 kubectl=1.28.2-00
sudo <span style=color:red>apt-mark hold</span> kubelet kubectl
</pre>
#### restart
<pre>
sudo systemctl <span style=color:red>daemon-reload</span>
sudo systemctl <span style=color:red>restart kubelet</span>
</pre>
#### uncordon
<pre>
kubectl <span style=color:red>uncordon</span> master-node
</pre>
<span style=color:green>_checkpoint: `kubectl get nodes`_</span>
