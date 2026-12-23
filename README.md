# Three-tier application on a private OpenStack cloud, built with Terraform

A private cloud (OpenStack, installed with DevStack) runs inside a single Ubuntu VM on a laptop. Terraform describes and builds a complete three-tier infrastructure on it: one network per tier, a router, security groups that isolate each tier, three instances, a floating IP and the application itself (Nginx, a Python API and PostgreSQL), installed at boot with cloud-init.

The whole stack can be destroyed and rebuilt with one command: 33 resources are recreated in about 22 seconds, and the application answers once cloud-init has finished on the three instances.

![The application running on OpenStack](docs/screenshots/app.png)

## Contents

- [Goals and results](#goals-and-results)
- [Architecture](#architecture)
- [Lab environment](#lab-environment)
- [Manual walkthrough in Horizon](#manual-walkthrough-in-horizon)
- [Repository layout](#repository-layout)
- [Prerequisites](#prerequisites-on-the-devstack-host)
- [Deployment](#deployment)
- [Tests performed](#tests-performed)
- [Design choices](#design-choices)
- [Problems met and how they were solved](#problems-met-and-how-they-were-solved)
- [Limitations and next steps](#limitations-and-next-steps)

## Goals and results

| Goal | Result |
| --- | --- |
| Run OpenStack (DevStack) in a VM, with the Horizon dashboard | Done: DevStack `stable/2026.2` on Ubuntu 24.04, KVM acceleration |
| Describe the full infrastructure in Terraform | Done: networks, subnets, router, security groups, flavor, key pair, ports, instances, floating IP |
| Deploy a three-tier application on it | Done: Nginx (web), Flask API (app), PostgreSQL (db) |
| `terraform destroy` then `terraform apply` rebuilds everything | Done: 33 resources in 22 s, application working again with an empty database |
| Isolate each tier from the others | Done: each tier only accepts traffic from the tier in front of it (tested) |

## Architecture

```mermaid
flowchart TB
    users["Users<br/>HTTP 80"] --> fip
    admin["Admin on the DevStack host<br/>172.24.4.1, SSH 22"] --> fip
    subgraph public["public network 172.24.4.0/24"]
        fip["Floating IP"]
    end
    fip --> router["three-tier-router"]
    router --> web
    subgraph webnet["web-net 10.0.1.0/24, web-sg"]
        web["web-vm 10.0.1.10<br/>Nginx"]
    end
    subgraph appnet["app-net 10.0.2.0/24, app-sg"]
        app["app-vm 10.0.2.10<br/>Flask API on port 5000"]
    end
    subgraph dbnet["db-net 10.0.3.0/24, db-sg"]
        db["db-vm 10.0.3.10<br/>PostgreSQL on port 5432"]
    end
    web -- "/api/ to port 5000" --> app
    app -- "port 5432" --> db
```

The networks and the router as Horizon shows them after `terraform apply`:

![Network topology created by Terraform](docs/screenshots/terraform-topology.png)

| Tier | Network | Instance | Software | Inbound rules (security group) |
| --- | --- | --- | --- | --- |
| web | `web-net` 10.0.1.0/24 | `web-vm` 10.0.1.10 + floating IP | Nginx: static page, `/api/` forwarded to app | HTTP 80 from anywhere; SSH 22 and ICMP from the admin host only |
| app | `app-net` 10.0.2.0/24 | `app-vm` 10.0.2.10 | Flask API run by Gunicorn | Port 5000, SSH 22 and ICMP from `web-sg` only |
| db | `db-net` 10.0.3.0/24 | `db-vm` 10.0.3.10 | PostgreSQL | Port 5432, SSH 22 and ICMP from `app-sg` only |

Path of a request: browser, floating IP, router, Nginx on `web-vm`, API on `app-vm`, PostgreSQL on `db-vm`, then back. Each call to `/api/visits` inserts a row and returns the total count.

Only `web-vm` has a public address. `app-vm` and `db-vm` are reached for administration through `web-vm`, used as a bastion (`ssh -J`).

## Lab environment

| Layer | Details |
| --- | --- |
| Host | Windows laptop, Intel i7-7700HQ, 16 GB RAM, VMware Workstation Pro |
| DevStack VM | Ubuntu Server 24.04.5, 8 GB RAM, 4 vCPUs, nested virtualisation (KVM) |
| OpenStack | DevStack `stable/2026.2`: Keystone, Nova, Neutron (OVN), Glance, Placement, Horizon. Cinder and Tempest disabled to save RAM |
| Terraform | 1.17.3, providers `terraform-provider-openstack/openstack` 3.6.0 and `hashicorp/random` 3.9.1 |
| Instances | Ubuntu 24.04 minimal cloud image, flavor `tier-small` (1 vCPU, 512 MB RAM, 8 GB disk) |

OpenStack components used and their Azure equivalents:

| OpenStack | Role | Azure equivalent |
| --- | --- | --- |
| Keystone | Identity, projects, tokens | Entra ID, RBAC |
| Nova | Virtual machines | Virtual Machines |
| Neutron (OVN) | Networks, routers, security groups, floating IPs | VNet, NSG, public IP |
| Glance | VM images | VM images |
| Horizon | Web dashboard | Azure portal |

## Manual walkthrough in Horizon

Before writing any Terraform, the same building blocks were created by hand in Horizon: a network and subnet, a router to the public network, security group rules, then a CirrOS instance with a floating IP. The instance answered ping and SSH through its floating IP (`172.24.4.156` to `10.10.0.171`), and everything was deleted afterwards. Each step below became a Terraform resource.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/manual/01-create-network.png" alt="Create network"><br><b>1. Network</b> <code>test-net</code><br>Terraform: <code>openstack_networking_network_v2</code></td>
    <td width="50%"><img src="docs/screenshots/manual/02-create-subnet.png" alt="Create subnet"><br><b>2. Subnet</b> <code>10.10.0.0/24</code>, DHCP on<br>Terraform: <code>openstack_networking_subnet_v2</code></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/manual/03-rule-icmp.png" alt="ICMP rule"><br><b>3. Security group rule</b>: ping (ICMP) inbound<br>Terraform: <code>openstack_networking_secgroup_rule_v2</code></td>
    <td width="50%"><img src="docs/screenshots/manual/04-rule-ssh.png" alt="SSH rule"><br><b>4. Security group rule</b>: SSH inbound<br>Terraform: <code>openstack_networking_secgroup_rule_v2</code></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/manual/05-create-router.png" alt="Create router"><br><b>5. Router</b> <code>test-router</code>, external network <code>public</code>, SNAT on<br>Terraform: <code>openstack_networking_router_v2</code></td>
    <td width="50%"><img src="docs/screenshots/manual/06-topology.png" alt="Manual topology"><br><b>6. Result</b>: <code>test-vm</code> (10.10.0.171) on <code>test-net</code>, behind the router<br>Terraform: <code>openstack_compute_instance_v2</code></td>
  </tr>
</table>

## Repository layout

```
.
├── versions.tf           Terraform and provider versions, connection to OpenStack (clouds.yaml)
├── variables.tf          CIDRs, fixed IPs, instance size, image, proxy, author
├── network.tf            One network and subnet per tier, router and router interfaces
├── security.tf           Three security groups and their nine rules, defined in one table
├── compute.tf            Flavor, key pair, ports with fixed IPs, instances, floating IP
├── app.tf                Generated database password and the values shared by the cloud-init scripts
├── outputs.tf            Application URL, floating IP, private IPs, subnets
├── templates/
│   ├── web.yaml.tftpl    cloud-init: Nginx and the web page
│   ├── app.yaml.tftpl    cloud-init: Flask API as a systemd service
│   └── db.yaml.tftpl     cloud-init: PostgreSQL, database, user and table
└── scripts/
    └── host-network.sh   Restores the public network address on the DevStack host after a reboot
```

## Prerequisites (on the DevStack host)

1. DevStack running, with `/etc/openstack/clouds.yaml` containing the `devstack-admin` cloud.
2. The Ubuntu minimal image uploaded to Glance:
   ```
   wget -O ~/images/ubuntu-24.04-minimal.img https://cloud-images.ubuntu.com/minimal/releases/noble/release/ubuntu-24.04-minimal-cloudimg-amd64.img
   source ~/devstack/openrc admin admin
   openstack image create ubuntu-24.04-minimal --file ~/images/ubuntu-24.04-minimal.img --disk-format qcow2 --container-format bare --public
   ```
3. A package proxy on the host, used by the instances to install software (see the problems section):
   ```
   sudo apt -y install apt-cacher-ng
   ```
4. An SSH key: `ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519`.
5. After each reboot of the host: `./scripts/host-network.sh`.

## Deployment

```
terraform init
terraform plan
terraform apply
```

Then wait for cloud-init to finish on the three instances and test the application:

```
FIP=$(terraform output -raw web_floating_ip)
ssh -J ubuntu@$FIP,ubuntu@10.0.2.10 ubuntu@10.0.3.10 "cloud-init status --wait"
curl http://$FIP/api/visits
```

Expected answer: `{"app_host":"app-vm","db_host":"10.0.3.10","visits":1}`.

To open the page from Windows, through the DevStack VM:

```
ssh -p 2222 -L 8081:<floating IP>:80 technobox@127.0.0.1
```

then browse to `http://127.0.0.1:8081`.

To remove everything: `terraform destroy`.

## Tests performed

| Test | Method | Result |
| --- | --- | --- |
| Full rebuild | `terraform destroy`, then `time terraform apply` | 33 resources created in 22 s; application answering after cloud-init |
| Application end to end | `curl http://<floating IP>/api/visits`, twice | `visits` goes from 1 to 2 |
| Web tier replaced alone | Change the web page, `terraform apply` | Only `web-vm` replaced; the visit count is kept, since the data lives on `db-vm` |
| web cannot reach db | From `web-vm`: `timeout 5 bash -c '</dev/tcp/10.0.3.10/22'` | Blocked |
| app can reach db | Same command from `app-vm` | Open |
| Bastion access | `ssh -J` through `web-vm` to `app-vm` and `db-vm` | Works |

Full rebuild, end of `time terraform apply` after a `terraform destroy`:

```
Apply complete! Resources: 33 added, 0 changed, 0 destroyed.

Outputs:

app_url = "http://172.24.4.123"
private_ips = tomap({
  "app" = "10.0.2.10"
  "db" = "10.0.3.10"
  "web" = "10.0.1.10"
})
web_floating_ip = "172.24.4.123"

real    0m21.780s
```

Then, once cloud-init has finished:

```
$ curl http://172.24.4.123/api/visits
{"app_host":"app-vm","db_host":"10.0.3.10","visits":1}
```

Isolation test, the same command from two tiers:

```
ubuntu@web-vm:~$ timeout 5 bash -c '</dev/tcp/10.0.3.10/22' && echo OPEN || echo BLOCKED
BLOCKED
ubuntu@app-vm:~$ timeout 5 bash -c '</dev/tcp/10.0.3.10/22' && echo OPEN || echo BLOCKED
OPEN
```

## Design choices

- **One network per tier.** Traffic between tiers has to go through the router and the security groups.
- **Security groups that reference other groups.** `db-sg` accepts port 5432 from members of `app-sg`, not from an IP address. The rule stays valid if instances are replaced.
- **Ports with fixed IPs.** Each instance is attached to a port created separately. Replacing an instance keeps its IP and the floating IP, so the application configuration does not change.
- **Image managed outside Terraform.** The image is a platform resource, uploaded once. `destroy` and `apply` do not re-upload 233 MB each time.
- **Generated database password.** `random_password` creates it and passes it to `db-vm` and `app-vm`. It is not written in the code, and the Terraform state is excluded from Git.
- **cloud-init for the application.** Each instance installs and configures its software at first boot; nobody logs in to set it up.

## Problems met and how they were solved

| Problem | Cause | Solution |
| --- | --- | --- |
| "Intel VT-x not supported" in VMware | Windows Hyper-V and virtualisation-based security kept VT-x | Hyper-V turned off (`bcdedit /set hypervisorlaunchtype off`), Memory integrity off |
| Laptop freezing | VM with 10 GB RAM plus Windows went past 16 GB | VM reduced to 8 GB, VM never suspended |
| Internal hard disk failed | Hardware fault under heavy disk load | Project moved to an external disk |
| No SSH from Windows to the VM | VMware VMnet8 host adapter missing | NAT port forwarding: 2222 to 22, 8888 to 80 |
| VMware NAT service would not start | Port 8080 already used by Apache on Windows | Horizon forward moved to port 8888 |
| Floating IPs unreachable after a reboot | `br-ex` loses its `172.24.4.1` address | `scripts/host-network.sh` |
| Instances could not download packages | Three NAT layers (OpenStack router, Ubuntu, VMware): connections opened but transfers stalled. A NAT rule, a lower MTU, GRO off, MSS clamping and looser connection tracking did not fix it | `apt-cacher-ng` on the host as a package proxy; the instances reach it directly on the public network, set by cloud-init |
| Error 500 just after deployment | `db-vm` was still installing PostgreSQL | None needed: the API connects on each request and recovers once the database is ready |
| Floating IP changed after a full rebuild | `destroy` releases the address | Read it from `terraform output` instead of typing it |

## Limitations and next steps

- DevStack is a single-node lab installation, not a production deployment.
- Terraform uses the `devstack-admin` credentials. A real setup would use a dedicated project and application credentials.
- The database password reaches the instances through their metadata. A secrets service (Barbican, Vault) would be the next step.
- No HTTPS on the web tier.
- Next: split the code into modules (network, security, compute), add a CI pipeline with `terraform fmt`, `validate` and `tflint`, and store the state remotely.

## Author

Wassim Khalifa
