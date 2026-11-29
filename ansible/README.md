# Ansible

Playbooks that set up a machine and deploy Pulse. They run against this computer by default
(`inventory.ini`); point the inventory at a server to configure that instead.

| Playbook | What it does |
|---|---|
| `docker.yml` | Installs Docker (apt, pacman or dnf) and adds you to the `docker` group. Needs sudo. |
| `kubernetes.yml` | Installs kubectl, kind and helm into `~/.local/bin` (checksum-verified). |
| `config.yml` | Writes a PATH/KUBECONFIG file from a template and raises inotify limits. |
| `deploy.yml` | Runs Terraform to build the cluster and platform, then waits for ArgoCD to report Synced/Healthy. |

```sh
cd ansible
ansible-galaxy collection install community.general   # for the pacman module
ansible-playbook docker.yml -K          # -K asks for your sudo password
ansible-playbook kubernetes.yml
ansible-playbook config.yml -K
ansible-playbook deploy.yml
```
Every playbook is idempotent: a second run reports `changed=0`. Check a playbook without changing anything with `--check --diff`.
