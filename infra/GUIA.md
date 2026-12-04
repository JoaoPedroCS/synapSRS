# Guia: Terraform + Google Cloud (VM do SRS)

Como provisionar, com Terraform, a VM pequena que hospeda o site. As decisões e os motivos estão no [ADR 0004](../docs/adr/0004-hospedagem-google-cloud.md). Preços e limites mudam: confira nas páginas oficiais.

---

## Progresso (atualizado em 04/12/2026)

Você está aqui: **a rede e a VM `vm-srs` (`e2-micro`, com IP estático) estão no ar, o SSH funciona e o `cloud-init` terminou sem erro.** O domínio `synapsrs.me` já aponta para a VM e o Caddy responde em HTTP. O próximo passo é escrever o `Caddyfile` com o domínio (HTTPS) e seguir para o repositório (0.B).

- [x] Conta de faturamento criada no **teste grátis** (US$ 300, ~R$ 1.830, expira em 28/02/2027) e projeto criado pelo próprio teste.
- [x] Orçamento `Srs-5dol` criado: R$ 30 por mês (~US$ 5), alertas em 50%, 90% e 100%, sem descontar créditos (seção 2, passo 2).
- [x] Perfil no Google Developer Program e crédito do AI Pro resgatado (R$ 61,02, validade até 28/11/2027), com "Always use this billing account" marcado (seção 2, passo 3).
- [x] Billing → Credits conferido: o escopo do crédito inclui todo o Google Cloud, então cobre o IPv4.
- [ ] Seção 0: preparar o Arch (pacotes, Rust, Docker, Git/GitHub, `gcloud` e os dois logins).
- [x] Seção 2, passo 4: ligar a API do Compute Engine.
- [x] Seção 4: criar o `terraform.tfvars`, rodar `init`, `validate` e `plan`, e aplicar a rede: VPC, sub-rede e 2 regras de firewall, 4 recursos criados (feito em 04/12/2026).
- [x] Seções 6 e 7: criar o `vm.tf`, o `outputs.tf` e o `cloud-init.yaml` (feito em 04/12/2026).
- [x] Chave SSH `id_ecdsa_gcp` (ECDSA P-384, com passphrase) gerada no PC (feito em 04/12/2026).
- [x] Seção 7: `terraform plan` e `apply` da VM: 6 recursos no estado, `vm-srs` em `us-east1-b` `RUNNING` (feito em 04/12/2026).
- [x] Seção 7.3: SSH com a chave ECDSA funcionou; `cloud-init status: done`, `x86_64`, swap de 2 GB, `ufw` com 22/80/443, Docker 29.1.3 e Caddy v2.11.9 ativo (feito em 04/12/2026).
- [x] Domínio `synapsrs.me` registrado, `A` na raiz para a VM e `CNAME` de `www`; `curl -I http://synapsrs.me` devolve `200` do Caddy (feito em 04/12/2026).
- [x] DNS: os 4 registros `A` do GitHub Pages foram apagados; `getent ahostsv4 synapsrs.me` devolve só o IP da VM (feito em 04/12/2026).
- [x] `Caddyfile` com `synapsrs.me, www.synapsrs.me`: HTTPS funcionando, HTTP redireciona com `308` (feito em 04/12/2026). `Caddyfile` ainda só na VM; versionar em `deploy/` no 0.G.
- [x] Backup do `terraform.tfstate` fora do repositório, em `~/Projects/synapSRS-infra/` (idêntico ao original; refazer após cada `apply` e guardar uma segunda cópia fora do disco) (feito em 04/12/2026).
- [ ] Conferir em Billing → Reports que só o IPv4 é cobrado (algumas horas após o `apply`).
- [ ] **Prazo:** fazer o Upgrade para conta paga antes de 28/02/2027 (ver seção 2, passo 1).

---

## 1. Visão geral

- **Google Cloud** é a nuvem; a **VM** é o servidor; o **Terraform** cria os recursos descritos nos arquivos `.tf`.
- VM `e2-micro` (x86_64, 1 GB, CPU compartilhada) em `us-east1`, a região do free tier mais próxima do Brasil.

---

## 0. Preparar a máquina (Arch Linux)

Faça uma vez em cada computador novo, na ordem. Cada passo termina com um comando para **conferir** que deu certo. Só vá para o próximo se a conferência passar.

### 0.1 Atualizar o sistema e instalar os pacotes

No Arch, o sistema é *rolling release* (sempre atualizado). Por isso, instalar pacotes sem atualizar antes pode quebrar bibliotecas. O `-Syu` faz as duas coisas juntas.

```bash
sudo pacman -Syu --needed base-devel git github-cli rustup \
    docker docker-buildx docker-compose \
    sqlx-cli cargo-audit cargo-deny cargo-watch \
    terraform postgresql-libs
```

- `--needed`: pula o que já está instalado.
- `base-devel`: compilador C e ferramentas de build (algumas crates do Rust precisam).
- `rustup`: instalador do Rust. Use ele, não o pacote `rust`, para ter a mesma versão do CI.
- `docker-buildx`: build de imagens. `docker-compose`: subir o Postgres local.
- `sqlx-cli`, `cargo-audit`, `cargo-deny`, `cargo-watch`: ferramentas do projeto (migrações, auditoria de dependências, recompilação automática).
- `terraform`: infraestrutura (este guia). O `gcloud` é instalado na seção 0.5.
- `postgresql-libs`: traz o `psql`, para abrir o banco pelo terminal.

Conferir:

```bash
git --version && gh --version && terraform -v
```

**Se o `-Syu` atualizou o kernel, reinicie antes de seguir.** O `pacman` apaga os módulos do kernel antigo, mas o computador continua rodando o antigo até o reboot. Aí qualquer coisa que precise carregar um módulo novo (o Docker, por exemplo, precisa do firewall `nf_tables`) falha. Para saber se precisa reiniciar:

```bash
uname -r                 # kernel em uso
pacman -Q linux          # kernel instalado
```

Se as versões forem diferentes (ex.: `7.3.4-arch1-2` e `7.3.5.arch1-1`), rode `reboot`.

### 0.2 Rust

```bash
rustup default stable
rustup component add clippy rustfmt
```

- `default stable`: baixa e ativa a versão estável mais recente.
- `clippy` (linter) e `rustfmt` (formatador) são exigidos pelo CI.

Conferir:

```bash
rustc -V && cargo -V && cargo clippy -V && cargo fmt --version
sqlx --version && cargo audit --version && cargo deny --version
```

Para atualizar no futuro: `rustup update`.

### 0.3 Docker

```bash
sudo systemctl enable --now docker.service
sudo usermod -aG docker "$USER"
```

- `enable --now`: liga o serviço agora e em todo boot.
- `usermod -aG docker`: coloca você no grupo `docker`, para não precisar de `sudo` a cada comando. **Saia da sessão e entre de novo** (ou reinicie) para valer.

Atenção: estar no grupo `docker` equivale a ter acesso de root na máquina. Tudo bem num computador pessoal; não faça isso num servidor compartilhado.

Se o `systemctl` responder `Job for docker.service failed`, veja o motivo com:

```bash
journalctl -u docker.service -b --no-pager | grep -i "failed to start daemon"
```

Se a mensagem citar `iptables` ou `nf_tables` (ex.: `Could not fetch rule set generation id: Invalid argument`), quase sempre é o kernel atualizado sem reboot (ver o aviso da seção 0.1). Reinicie e rode `sudo systemctl start docker.service`.

Conferir (depois de entrar de novo):

```bash
groups                       # deve listar "docker"
docker run --rm hello-world  # deve imprimir "Hello from Docker!"
docker buildx version
docker compose version
```

### 0.4 Git e GitHub

Se o Git ainda não tiver nome e e-mail configurados:

```bash
git config --global user.name  "Seu Nome"
git config --global user.email "seu-email@exemplo.com"
git config --global init.defaultBranch main
```

Chave SSH para o GitHub (diferente da chave da VM, que é criada na seção 7.1):

```bash
ssh-keygen -t ed25519 -C "github-arch"
```

Aceite o caminho padrão (`~/.ssh/id_ed25519`) e defina uma *passphrase*. Depois, faça login no GitHub e envie a chave pública:

```bash
gh auth login
```

- Escolha `GitHub.com`, protocolo `SSH`, e deixe ele enviar `~/.ssh/id_ed25519.pub`.
- Faça login pelo navegador.

Conferir:

```bash
gh auth status
ssh -T git@github.com        # "Hi <usuário>! You've successfully authenticated"
cd ~/Projects/synapSRS && git fetch
```

### 0.5 gcloud

O `gcloud` não está nos repositórios oficiais do Arch; vem do AUR (`google-cloud-cli`). Leia o `PKGBUILD` antes de compilar.

```bash
git clone https://aur.archlinux.org/google-cloud-cli.git
cd google-cloud-cli
less PKGBUILD
makepkg -si
```

Abra um terminal novo e faça os dois logins:

```bash
gcloud auth login                       # para os comandos gcloud
gcloud auth application-default login   # credencial que o Terraform usa
```

Conferir: `gcloud --version && gcloud auth list`.

### 0.6 State do Terraform

O `terraform.tfstate` registra o que o Terraform criou. Ele não vai para o Git. Numa máquina nova, copie-o por um meio privado ou use `terraform import`; sem ele, o Terraform tenta criar tudo de novo. Um state antigo da Azure não serve aqui: guarde-o fora de `infra/`.

---

## 2. Preparar o Google Cloud

Tudo isto vem **antes** do primeiro `apply`.

1. Criar o projeto e ligá-lo a uma conta de faturamento (o free tier exige uma). A conta nova começa no [teste grátis](https://docs.cloud.google.com/free/docs/free-cloud-features) (US$ 300 por 90 dias). Se ele acabar sem o **Upgrade** para conta paga, os recursos são parados e, depois de 30 dias de carência, apagados. Com o Upgrade, os recursos continuam, o crédito que sobrar vale até o fim do prazo original e o free tier permanece; o que passar disso vai para o cartão, então mantenha o orçamento.
   ```bash
   gcloud projects create <PROJECT_ID>
   gcloud config set project <PROJECT_ID>
   gcloud billing accounts list
   gcloud billing projects link <PROJECT_ID> --billing-account <BILLING_ACCOUNT_ID>
   gcloud auth application-default set-quota-project <PROJECT_ID>
   ```
2. **Orçamento** (Billing → Budgets & alerts), logo depois de ligar o cartão: US$ 5 por mês, alertas em 50%, 90% e 100%. Desmarque os créditos no cálculo; senão o crédito esconde o gasto. O alerta só avisa.
3. **Crédito do AI Pro (sem pagamento de US$ 5):**
   - Não é preciso pagar nada para resgatar o crédito. O pré-pagamento mínimo de US$ 5 da [documentação de faturamento da Gemini API](https://ai.google.dev/gemini-api/docs/billing) vale só para usar a Gemini API (AI Studio): o saldo não paga o Compute Engine nem é exigido pelo free tier. Confirmado na prática em 29/11/2026, quando o crédito foi resgatado sem esse pagamento. Só faça o pré-pagamento se for usar a Gemini API.
   - Criar o perfil no Google Developer Program, resgatar o crédito na página de [benefícios](https://developers.google.com/profile/help/benefits) e marcar "Always use this billing account" (senão o resgate é manual todo mês). Cada parcela vence em 1 ano.
   - Em Billing → Credits, conferir o escopo. Em 29/11/2026 ele aparecia como "all of Google Cloud Platform and Google Maps APIs", o que inclui o Compute Engine (as páginas do programa não o citam pelo nome, por isso vale conferir na sua conta). Com dois créditos na conta (teste grátis e AI Pro), a ordem de consumo não está documentada: veja em Credits qual saldo diminui.
4. Ligar a API:
   ```bash
   gcloud services enable compute.googleapis.com
   ```

---

## 3. Custos e free tier

| Item | Custo |
|---|---|
| Horas de uma `e2-micro` por mês em `us-west1`, `us-central1` ou `us-east1` | Grátis. Uma segunda VM divide as mesmas horas |
| Disco `pd-standard`, até 30 GB no total | Grátis |
| Saída de rede: 1 GB/mês a partir da América do Norte (exceto China e Austrália) | Grátis; o excedente é cobrado |
| Entrada de rede | Grátis |
| IPv4 público em uso | US$ 0,005/h, ~US$ 3,65/mês |
| IP reservado sem uso | Tarifa maior: não deixe sobrar |
| `pd-balanced`/SSD e snapshots | Fora do free tier descrito acima |

Fontes: [free tier](https://docs.cloud.google.com/free/docs/free-cloud-features) e [preço de rede](https://cloud.google.com/vpc/network-pricing). Um guia antigo do Google diz que o IP externo não é cobrado no free tier: confira o primeiro relatório de faturamento.

---

## 4. Terraform

| Arquivo | Conteúdo |
|---|---|
| `main.tf` | Versão do provider `google` e projeto, região e zona |
| `variables.tf` | Entradas. `allowed_ssh_cidr` não tem default e só aceita `/32` |
| `network.tf` | VPC, sub-rede e firewall |

Crie o `terraform.tfvars` (ignorado pelo Git):

```hcl
project_id       = "<PROJECT_ID>"
allowed_ssh_cidr = "203.0.113.10/32" # o seu IP público
```

```bash
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply   # só depois de ler o plan
```

`validate` não acessa a nuvem. No `plan`, `+` cria, `~` altera, `-` apaga e `-/+` destrói e recria. Versione o `.terraform.lock.hcl`.

---

## 5. Rede

- **VPC** (`google_compute_network`): a rede privada. `auto_create_subnetworks = false` evita criar uma sub-rede em cada região.
- **Sub-rede** `10.0.1.0/24`: a faixa de endereços privados em `us-east1`. Em `/24`, os 24 primeiros bits são fixos.
- **Firewall:** numa VPC criada por você, toda entrada é bloqueada, exceto o que uma regra `allow` liberar. `allow-ssh` libera a porta 22 só para o seu IP; `allow-web` libera 80 e 443 para todos.
- **`target_tags = ["web"]`:** as regras só valem para VMs com a tag `web`. A VM precisa dela.
- Um projeto novo pode vir com uma rede `default`, com SSH aberto ao mundo. A VM não a usa; confira em VPC networks e apague-a se não for usada.
- Se o seu IP mudar, atualize o `terraform.tfvars` e aplique de novo.

---

## 6. IP público

O IP estático é criado no `vm.tf`, junto com a VM, para não ficar reservado sem uso. Se apagar a VM e não for recriá-la, libere o IP também.

---

## 7. Máquina virtual

### 7.1 Chave SSH

```bash
ssh-keygen -t ecdsa -b 384 -f ~/.ssh/id_ecdsa_gcp -C "srs-pc"
```

A chave privada fica só na sua máquina; a pública vai para a VM. Defina uma *passphrase*. Use uma chave por aparelho (troque o comentário `-C`, por exemplo `srs-laptop`). O projeto usa ECDSA P-384 por escolha do dono (alinhado aos padrões CNSA); Ed25519 também seria uma opção segura.

### 7.2 `vm.tf` e `outputs.tf`

```hcl
resource "google_compute_address" "ip" {
  name   = "ip-srs"
  region = var.region
}

resource "google_compute_instance" "vm" {
  name         = "vm-srs"
  machine_type = "e2-micro"
  zone         = var.zone
  tags         = ["web"]

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
      size  = 30
      type  = "pd-standard"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.subnet.id

    access_config {
      nat_ip = google_compute_address.ip.address
    }
  }

  metadata = {
    ssh-keys               = "deploy:${file(pathexpand("~/.ssh/id_ecdsa_gcp.pub"))}"
    block-project-ssh-keys = "TRUE"
    enable-oslogin         = "FALSE"
    user-data              = file("${path.module}/cloud-init.yaml")
  }

  lifecycle {
    ignore_changes = [boot_disk[0].initialize_params[0].image]
  }
}
```

E o `outputs.tf`:

```hcl
output "public_ip" {
  description = "IPv4 público da VM (usar no DNS e no SSH)."
  value       = google_compute_address.ip.address
}
```

- `access_config` dá à VM o IPv4 público.
- A VM não tem bloco `service_account`: o app não precisa acessar APIs do Google.
- `ignore_changes` impede que uma imagem mais nova do Ubuntu recrie a VM.
- O `cloud-init.yaml` (em `infra/`) cria o swap, liga o `ufw` (22, 80, 443), ativa `unattended-upgrades` e instala Docker e Caddy.

### 7.3 Conectar e conferir

```bash
ssh -i ~/.ssh/id_ecdsa_gcp deploy@$(terraform output -raw public_ip)
uname -m              # x86_64
swapon --show
sudo ufw status
```

### 7.4 Acessar de outro aparelho ou outra rede

- **IP novo:** o firewall `allow-ssh` só aceita o IP de `allowed_ssh_cidr`. Em outra rede, rode `curl -4 ifconfig.me`, atualize o `terraform.tfvars` e faça `terraform apply` (altera só a regra, não recria a VM). Alternativas: `gcloud compute firewall-rules update` ou o console (deixam o estado do Terraform desatualizado). IPs de redes públicas são compartilhados: volte ao IP de casa depois.
- **Chave por aparelho:** gere a chave no laptop (`ssh-keygen -t ecdsa -b 384 -f ~/.ssh/id_ecdsa_gcp -C "srs-laptop"`), traga só a `.pub` para o PC e coloque uma linha por chave no `ssh-keys` do `vm.tf` (`join("\n", [...])`). Mudar o `ssh-keys` não recria a VM. Se um aparelho for perdido, remova a `.pub` dele e rode `terraform apply`.
- **IAP (avaliado, não adotado):** `gcloud compute ssh --tunnel-through-iap` troca a checagem de IP pela da conta Google, mas a chave SSH continua obrigatória e a regra contraria o `AGENTS.md`. Decidir se valer a pena viajando com frequência.
- A conta Google é a raiz de tudo (console, firewall, faturamento): ative a verificação em duas etapas, de preferência com chave de segurança ou passkey.

### 7.5 Operação

```bash
gcloud compute instances stop  vm-srs --zone us-east1-b
gcloud compute instances start vm-srs --zone us-east1-b
```

Com a VM parada, o disco e o IP reservado continuam existindo, e o IP sem uso paga tarifa maior. Como as horas da VM são grátis, deixe-a ligada.

---

## 8. Latência

`us-east1` foi escolhida por geografia; a latência não foi medida. Depois do deploy, meça do Brasil (`ping <ip>` não funciona com o firewall atual, que bloqueia ICMP; use `curl -o /dev/null -s -w '%{time_total}\n' https://<domínio>/health`). O banco deve ficar perto da VM.

---

## 9. Problemas comuns

| Problema | O que conferir |
|---|---|
| `API has not been used` / `SERVICE_DISABLED` | Ligar a API (seção 2) |
| Erro de credenciais no Terraform | `gcloud auth application-default login` |
| `No value for required variable` | Criar o `terraform.tfvars` |
| SSH com timeout | Seu IP mudou, ou a VM está sem a tag `web` |
| `Permission denied (publickey)` | Chave com `-i` e usuário `deploy` |
| Zona sem capacidade | Trocar `zone` por outra de `us-east1` |
| 80/443 sem resposta | Firewall, `ufw` e se o Caddy está rodando |
