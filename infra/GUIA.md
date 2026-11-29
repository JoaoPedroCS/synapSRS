# Guia: Terraform + Azure (VM para um projeto de portfólio)

Guia geral de como provisionar infraestrutura no Azure com Terraform, usando como exemplo uma VM Linux pequena para hospedar um site, numa assinatura Azure for Students.

---

## 1. Visão geral

- **Azure** é a nuvem onde a infraestrutura é criada.
- **VM (máquina virtual)** é o servidor que hospeda o site e fica ligada continuamente.
- **Terraform** é uma ferramenta de infraestrutura como código: você descreve em arquivos `.tf` os recursos desejados (grupo de recursos, rede, VM) e ele chama a API do Azure para criá-los.
- Vantagens sobre criar tudo pelo portal: a configuração fica versionada no Git, é reproduzível e pode ser alterada ou refeita com um comando.

**Pré-requisitos:**
- Uma assinatura Azure ativa (o ID dela é o *subscription ID*).
- Azure CLI (`az`) instalada e logada (`az login`). O Terraform reutiliza essa sessão.
- Terraform instalado.

A seção 0 mostra como deixar tudo isso pronto numa máquina nova.

---

## 0. Preparar a máquina (Arch Linux)

Faça uma vez em cada computador novo, na ordem. Cada passo termina com um comando para **conferir** que deu certo. Só vá para o próximo se a conferência passar.

### 0.1 Atualizar o sistema e instalar os pacotes

No Arch, o sistema é *rolling release* (sempre atualizado). Por isso, instalar pacotes sem atualizar antes pode quebrar bibliotecas. O `-Syu` faz as duas coisas juntas.

```bash
sudo pacman -Syu --needed base-devel git github-cli rustup \
    docker docker-buildx docker-compose \
    sqlx-cli cargo-audit cargo-deny cargo-watch \
    terraform azure-cli postgresql-libs
```

- `--needed`: pula o que já está instalado.
- `base-devel`: compilador C e ferramentas de build (algumas crates do Rust precisam).
- `rustup`: instalador do Rust. Use ele, não o pacote `rust`, para ter a mesma versão do CI.
- `docker-buildx`: build de imagens multi-arch. `docker-compose`: subir o Postgres local.
- `sqlx-cli`, `cargo-audit`, `cargo-deny`, `cargo-watch`: ferramentas do projeto (migrações, auditoria de dependências, recompilação automática).
- `terraform` e `azure-cli`: infraestrutura (este guia).
- `postgresql-libs`: traz o `psql`, para abrir o banco pelo terminal.

Conferir:

```bash
git --version && gh --version && terraform -v && az version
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
cd ~/Projects/SRS && git fetch
```

### 0.5 Azure

```bash
az login
az account show -o table
```

- `az login` abre o navegador. Se a conta tiver mais de uma assinatura, escolha a do **Azure for Students**.
- Confira no `az account show` que o `SubscriptionId` é o mesmo do `main.tf`. Se não for:

```bash
az account set --subscription <SUBSCRIPTION_ID>
```

### 0.6 Recuperar o state do Terraform

O state (`terraform.tfstate`) é o "caderno" em que o Terraform anota o que já criou na Azure. Ele **não vai para o Git** (está no `.gitignore`), então só existe na máquina onde você rodou o `apply`. Numa máquina nova, a pasta `infra/` não tem state. Se você rodar `plan` assim, o Terraform acha que nada existe e tenta criar tudo de novo. O `apply` falharia, porque o resource group `rg-portfolio` já existe.

Primeiro, veja o que existe de verdade na Azure:

```bash
az group show -n rg-portfolio -o table
az resource list -g rg-portfolio -o table
```

Depois, escolha **uma** das opções:

**Opção A: copiar o state da máquina antiga** (se ainda tiver acesso a ela). Copie `infra/terraform.tfstate` (e o `terraform.tfvars`, se existir) para `~/Projects/SRS/infra/`, por pendrive, `scp` ou outro meio privado. Não envie por e-mail, chat nem Git: o state pode conter dados sensíveis.

**Opção B: importar o que já existe.** O `import` lê um recurso que já está na Azure e o registra no state, sem alterar nada.

```bash
cd ~/Projects/SRS/infra
terraform init
terraform import azurerm_resource_group.rg \
  /subscriptions/<SUBSCRIPTION_ID>/resourceGroups/rg-portfolio
```

Se o `az resource list` mostrou outros recursos (rede, IP, NSG), importe cada um da mesma forma, usando o nome do recurso no código (ex.: `azurerm_virtual_network.vnet`) e o `id` dele (`az resource list -g rg-portfolio --query "[].id" -o tsv`). Se a lista veio vazia, só o resource group precisa de import.

O `terraform.tfvars` só tem o seu IP. Recrie ele seguindo a seção 8.2.

### 0.7 Conferir o Terraform

```bash
cd ~/Projects/SRS/infra
terraform init
terraform validate
terraform plan
```

- O `init` baixa o provider na versão fixada pelo `.terraform.lock.hcl`.
- Com o state recuperado, o `plan` **não pode** propor criar nem destruir o resource group. Ele só deve listar o que ainda falta criar (a rede, se ainda não foi aplicada). Se aparecer `rg-portfolio` com `+` ou `-/+`, pare e volte para a seção 0.6.

### 0.8 Checklist da máquina

- [ ] `pacman -Syu` com todos os pacotes
- [ ] `rustc`, `cargo clippy`, `cargo fmt`, `sqlx`, `cargo audit` e `cargo deny` respondem
- [ ] `docker run --rm hello-world` funciona sem `sudo`
- [ ] Git configurado, `ssh -T git@github.com` autentica, `gh auth status` ok
- [ ] `az account show` mostra a assinatura certa
- [ ] State recuperado (cópia ou `import`) e `terraform plan` sem surpresas

---

## 2. Planejamento: orçamento, região e tamanho

### 2.1 Orçamento

O Azure for Students dá cerca de US$100 de crédito por 12 meses, mas o valor pode variar por conta. Confira o saldo real no portal. Como exemplo, com um crédito de US$538 em 12 meses:

- US$538 / 12 ≈ **US$44 por mês** para tudo: VM, disco (~US$2–5) e IP público (~US$3–4).
- Sobra para a VM: **no máximo ~US$35/mês**.

### 2.2 Região e tamanho (SKU)

- **Região**: localização do datacenter (ex.: `westus2`, oeste dos EUA).
- **Tamanho (SKU)**: define CPU e memória. Ex.: `Standard_B2pls_v2` = 2 vCPUs, 4 GB de RAM, Arm64.
- Assinaturas Student têm restrições: nem toda combinação região/tamanho está liberada. Para ver o que está disponível:

```bash
az vm list-skus --location westus2 --size Standard_B2 --output table
```

Preços de tabela (pay-as-you-go) para comparar, no exemplo:

| Opção | RAM | VM / mês | Total est. / mês | 12 meses |
|---|---|---|---|---|
| **westus2 `Standard_B2pls_v2`** (Arm64) ← escolha | 4 GB | ~US$24,53 | ~US$31–32 | ~US$375 |
| swedencentral `Standard_B2pls_v2` (Arm64) | 4 GB | ~US$25,11 | ~US$32 | ~US$385 |
| swedencentral `Standard_B2als_v2` (x64) ← plano B | 4 GB | ~US$28,40 | ~US$35–36 | ~US$425 |
| chilecentral `Standard_B2als_v2` (x64) | 4 GB | ~US$38,40 | ~US$45 | ~US$540 (estoura) |
| `B2ps_v2`, `B2as_v2` (8 GB) | 8 GB | US$49–77 | estoura | estoura |

**Escolha do exemplo: westus2 + `Standard_B2pls_v2`** (2 vCPUs, 4 GB, Arm64), a opção mais barata dentro do orçamento.

**Arm64 vs x64:** são arquiteturas de CPU diferentes, e um binário compilado para uma não roda na outra. Se a máquina de desenvolvimento é x64 e o servidor é Arm64, o binário de produção precisa ser compilado para `aarch64` (por exemplo, pelo CI). Em troca, as VMs Arm costumam ser mais baratas.

Observações sobre custo:
- Um mesmo tamanho pode aparecer com dois preços na API (Linux e Windows, por exemplo). Confirme na tela de criação ou na fatura.
- O valor real gasto está em **Cost Management → Cost analysis**.
- Desalocar a VM (*deallocate*) para a cobrança de computação. Disco e IP público continuam cobrando.

---

## 3. Preparar a assinatura

### 3.1 Registrar resource providers

O Azure divide seus serviços em *resource providers* (`Microsoft.Compute` para VMs, `Microsoft.Network` para redes). Uma assinatura nova pode não ter todos habilitados. Sem o registro, criar VMs e redes falha, e `az vm list-usage` volta vazio.

```bash
az provider register -n Microsoft.Compute --wait
az provider register -n Microsoft.Network --wait
```

- `-n`: nome do provider.
- `--wait`: só retorna quando o registro termina (1–2 minutos).

Para conferir:

```bash
az provider show -n Microsoft.Compute --query registrationState -o tsv
az provider show -n Microsoft.Network --query registrationState -o tsv
```

O resultado esperado é `Registered`. `Registering` significa que ainda está em andamento; `NotRegistered` significa que o registro precisa ser feito.

### 3.2 Verificar a cota de vCPUs

```bash
az vm list-usage --location westus2 -o table | head -20
```

Procure:
- **Total Regional vCPUs**: `Limit` de pelo menos o número de vCPUs da VM (2 no exemplo).
- A **família do tamanho escolhido** (ex.: Bpsv2 para Arm): `Limit` de pelo menos 2.

Se algum limite for 0, a criação falha. Escolha outra região ou tamanho, ou peça aumento de cota.

---

## 4. Primeira configuração Terraform

Crie uma pasta (ex.: `infra/`) com dois arquivos.

**`.gitignore`**

```
.terraform/
*.tfstate
*.tfstate.*
*.tfvars
crash.log
*.pem
```

- `.terraform/`: plugins baixados pelo `init`. Grandes e recriáveis.
- `*.tfstate`, `*.tfstate.*`: state e backups. Podem conter segredos.
- `*.tfvars`: valores de variáveis, possivelmente sensíveis.
- `crash.log`: log gerado quando o Terraform falha.
- `*.pem`: chaves privadas. Nunca devem ir para o Git.

**`main.tf`**

```hcl
terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}
  subscription_id = "<SUBSCRIPTION_ID>"
}

resource "azurerm_resource_group" "rg" {
  name     = "rg-portfolio"
  location = "westus2"
}
```

> Ao copiar de um bloco Markdown, a etiqueta da primeira linha (` ```hcl `) não faz parte do arquivo. O `main.tf` deve começar com `terraform {`.

### Explicação, bloco por bloco

**`terraform { required_providers { ... } }`**
- Configura o próprio Terraform, não cria recurso.
- O Terraform não conhece o Azure por si só; usa um **provider** (plugin). O `terraform init` baixa o plugin.
- `source = "hashicorp/azurerm"`: plugin do Terraform Registry, publicado pela HashiCorp.
- `version = "~> 4.0"`: aceita `>= 4.0` e `< 5.0`. Atualizações 4.x entram; a 5.0, que pode trazer mudanças incompatíveis, não.

**`provider "azurerm" { ... }`**
- Configura como o plugin se conecta ao Azure.
- `features {}`: bloco obrigatório, mesmo vazio. Serve para ajustar comportamentos opcionais.
- `subscription_id`: obrigatório desde a versão 4.0 do provider. Define em qual assinatura os recursos são criados e cobrados.
- Não há credenciais no arquivo: o provider usa a sessão do `az login`.
- O subscription ID é um identificador, não um segredo. Para não deixá-lo no repositório, use a variável de ambiente `ARM_SUBSCRIPTION_ID`.

**`resource "azurerm_resource_group" "rg" { ... }`**
- Formato: `resource "TIPO" "NOME_INTERNO"`. O tipo vem do provider. `rg` é só o nome usado no código para referenciar o recurso (ex.: `azurerm_resource_group.rg.name`); não aparece no Azure.
- **Resource group**: contêiner lógico. Todo recurso (VM, rede, disco) pertence a um. Apagar o grupo apaga tudo dentro dele.
- `location`: região onde os metadados do grupo ficam.
- Não tem custo.

### Comandos

```bash
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply
```

| Comando | O que faz |
|---|---|
| `init` | Baixa o provider, cria `.terraform/` e o `.terraform.lock.hcl`, que fixa a versão exata do provider (**versione esse arquivo no Git**). |
| `fmt` | Padroniza a formatação dos `.tf`. Com `-check`, só verifica (útil no CI). |
| `validate` | Checa sintaxe e consistência, sem acessar a nuvem. Precisa do `init` antes. |
| `plan` | Compara o código com o state e mostra o que seria feito, sem alterar nada. |
| `apply` | Mostra o plano de novo e pede confirmação (`yes`). Cria ou altera os recursos e grava o state. |
| `destroy` | Apaga tudo que está no state. Use só para desmontar o ambiente. |

Observações:
- `fmt` e `validate` não detectam problemas reais da nuvem (nome já em uso, região sem capacidade, falta de permissão). Isso só aparece no `plan` ou no `apply`.
- Na primeira execução, o `plan` pode demorar alguns minutos sem mostrar nada: o provider `azurerm` 4.x registra resource providers na assinatura.
- Sempre leia o `plan` antes do `apply`.

---

## 5. Conceitos

- **Declarativo**: você descreve o estado final desejado, e o Terraform calcula o que criar, alterar ou apagar. Se o recurso já existe como descrito, nada é feito.
- **Provider**: plugin que traduz a configuração em chamadas à API de uma nuvem. Trocar de nuvem exige trocar o provider e reescrever os recursos, porque tipos e argumentos mudam.
- **Resource**: `resource "TIPO" "NOME_INTERNO" { ... }`. O nome interno permite que um recurso referencie outro.
- **State** (`terraform.tfstate`): registra o que o Terraform criou e os IDs reais. É comparado ao código a cada `plan`.
  - Não vai para o Git (pode conter segredos).
  - **Não apague** após o `apply`. Sem ele, o Terraform não sabe que o recurso existe, tenta criá-lo de novo e falha porque o nome já está em uso.
  - Em equipe ou em automação, o state vai para um **backend remoto** (com lock).
- **Variáveis e outputs**: variáveis são parâmetros de entrada (região, tamanho); outputs são valores de saída (IP da VM).
- **Autenticação**: o provider usa o login do `az login`. Nenhuma senha fica em arquivo. Em automação (CI), usa-se um *service principal*.

### Recursos necessários para uma VM

Uma VM depende de vários recursos encadeados:

| Recurso | Função |
|---|---|
| Resource group | Contêiner de todos os recursos |
| Rede virtual (VNet) | Rede privada onde a VM fica |
| Sub-rede | Faixa de endereços dentro da VNet |
| IP público | Endereço acessível pela internet |
| NSG (Network Security Group) | Firewall: define quais portas aceitam tráfego (SSH, 80, 443) |
| NIC (placa de rede) | Liga a VM à sub-rede, ao IP público e ao NSG |
| VM | O servidor em si, com disco e imagem do sistema |

### Custo

O Terraform não mostra preço. Para estimar:
- API de preços do Azure;
- calculadora do Azure;
- **Infracost**, que lê o `.tf` e estima o custo.

Para acompanhar o gasto real: **Cost analysis** e **Budgets**. Dá para criar um orçamento com alerta pelo próprio Terraform.

### Fim do crédito

O crédito Student vale por 12 meses. Depois disso a VM é desativada, a menos que a assinatura seja convertida para paga ou renovada. Planeje a migração (por exemplo, para o Google Cloud com a e2-micro gratuita) antes do vencimento. Com tudo em Terraform, a migração é mais simples.

---

## 6. Rede

Uma VM não flutua sozinha na nuvem: ela precisa de um "endereço", de uma "porta de entrada" e de um "porteiro". Esta seção monta tudo isso antes de criar a VM.

O Terraform lê **todos** os arquivos `.tf` da pasta como se fossem um só. Por isso dá para separar por assunto (`network.tf`, `vm.tf`, `variables.tf`, `outputs.tf`) só por organização. O nome dos arquivos não importa para o Terraform.

### 6.0 A analogia do condomínio

| Recurso | Na analogia |
|---|---|
| VNet | O terreno do condomínio, cercado por um muro |
| Sub-rede | Um bloco dentro do condomínio |
| VM | O apartamento onde mora o seu servidor |
| NIC | A tomada de rede do apartamento |
| IP público | O endereço de rua, que o mundo todo consegue achar |
| NSG | O porteiro, com a lista de quem pode entrar e por qual porta |

```
Internet
   │
   ▼
IP público ──► [NSG: porteiro] ──► NIC ──► VM
                                    │
                       Sub-rede 10.0.1.0/24 (dentro da VNet 10.0.0.0/16)
```

### 6.1 Endereçamento (CIDR)

A notação `10.0.0.0/16` se chama **CIDR**. O número depois da barra diz **quantos bits do começo são fixos**. Os bits restantes variam e formam os endereços da rede.

| CIDR | Parte fixa | Endereços possíveis |
|---|---|---|
| `10.0.0.0/16` | `10.0` | 65.536 (`10.0.0.0` até `10.0.255.255`) |
| `10.0.1.0/24` | `10.0.1` | 256 (`10.0.1.0` até `10.0.1.255`) |
| `203.0.113.10/32` | os 4 números | 1 (só esse IP) |

- **VNet** (`/16`): a rede privada inteira. Escolhemos a faixa `10.x.x.x`, reservada para redes privadas.
- **Sub-rede** (`/24`): uma fatia da VNet. Dos 256 endereços, o Azure reserva 5 para uso interno, então sobram **251 utilizáveis**. É muito mais do que um servidor precisa.
- Esses endereços são **privados**: só valem dentro do Azure. Quem está na internet chega pelo IP público.
- A sub-rede tem que caber **dentro** da VNet. `10.0.1.0/24` cabe em `10.0.0.0/16`, porque começa com `10.0`.

### 6.2 `network.tf`

```hcl
resource "azurerm_virtual_network" "vnet" {
  name                = "vnet-portfolio"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  address_space       = ["10.0.0.0/16"]
}

resource "azurerm_subnet" "subnet" {
  name                 = "snet-app"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_public_ip" "pip" {
  name                = "pip-portfolio"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_network_security_group" "nsg" {
  name                = "nsg-portfolio"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  security_rule {
    name                       = "allow-ssh"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = var.allowed_ssh_cidr
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "allow-http"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "allow-https"
    priority                   = 120
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_network_interface" "nic" {
  name                = "nic-portfolio"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.subnet.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.pip.id
  }
}

resource "azurerm_network_interface_security_group_association" "nic_nsg" {
  network_interface_id      = azurerm_network_interface.nic.id
  network_security_group_id = azurerm_network_security_group.nsg.id
}
```

### 6.3 Explicação, recurso por recurso

**Referências entre recursos (o conceito mais importante do arquivo).**
`azurerm_resource_group.rg.name` e `azurerm_subnet.subnet.id` não são texto fixo. Cada uma lê um valor de **outro recurso**. O formato é `TIPO.NOME_INTERNO.ATRIBUTO`.

Por causa dessas referências, o Terraform monta um **grafo de dependências** e cria tudo na ordem certa, em paralelo quando possível:

```
resource group ─► VNet ─► sub-rede ─► NIC ─► VM
                 IP público ────────────┘
                 NSG ──► associação ────┘
```

Você não declara a ordem. Ela sai das referências. Na hora de apagar (`destroy`), a ordem é a inversa.

**VNet e sub-rede.** Veja a seção 6.1. A sub-rede aponta para a VNet com `virtual_network_name = azurerm_virtual_network.vnet.name`, e isso cria a dependência.

**IP público.**
- `allocation_method = "Static"`: o IP não muda se a VM for desligada. Isso é necessário porque o DNS do domínio vai apontar para ele. Com IP dinâmico, o site cairia a cada mudança.
- `sku = "Standard"`: o SKU Basic está sendo descontinuado. O Standard é **fechado por padrão**: sem uma regra no NSG liberando a porta, nada entra.
- Custa ~US$3–4 por mês, mesmo com a VM desligada, porque o IP fica reservado para você.

**NSG (firewall).** Cada `security_rule` é uma linha na lista do porteiro:

| Campo | Significado |
|---|---|
| `priority` | Ordem de avaliação, de 100 a 4096. **Menor número é avaliado primeiro.** |
| `direction = "Inbound"` | Tráfego **entrando** na VM. |
| `access = "Allow"` | Deixa passar. |
| `protocol = "Tcp"` | Tipo de conexão (SSH, HTTP e HTTPS usam TCP). |
| `source_address_prefix` | **De onde** o tráfego pode vir. `*` significa qualquer lugar. |
| `source_port_range = "*"` | Porta de origem. Fica em `*` porque o cliente escolhe uma porta aleatória. |
| `destination_port_range` | A porta **da VM** que a pessoa quer acessar. |
| `destination_address_prefix = "*"` | Qualquer endereço de destino dentro da rede. |

As três regras do arquivo:
- **22 (SSH):** só para o seu IP (`var.allowed_ssh_cidr`, por exemplo `203.0.113.10/32`). Uma porta 22 aberta ao mundo recebe varreduras e tentativas de login automáticas em poucos minutos.
- **80 (HTTP) e 443 (HTTPS):** abertas para todos, porque o site é público.

O que não casa com nenhuma regra `Allow` é bloqueado pelas regras padrão do Azure. Por isso não existe uma regra "negar tudo".

Cuidados com o SSH:
- Se o seu IP residencial muda, você perde o acesso. Atualize a variável e rode `terraform apply` de novo.
- Se um deploy automático (GitHub Actions) precisar entrar por SSH, os IPs dos runners são muitos e mudam. Alternativas: abrir a 22 temporariamente durante o deploy, usar Azure Bastion ou uma VPN, ou fazer o servidor *puxar* a imagem em vez de o CI empurrar.

**NIC (placa de rede).** Conecta as outras peças:
- `subnet_id`: em qual sub-rede ela fica.
- `private_ip_address_allocation = "Dynamic"`: o Azure escolhe o IP privado dentro da sub-rede (por exemplo, `10.0.1.4`).
- `public_ip_address_id`: qual IP público está ligado a ela.

A VM acaba com dois endereços: o privado, usado dentro do Azure, e o público, que o mundo vê.

**Associação NIC ↔ NSG.** Criar o NSG não protege nada sozinho: ele é só uma lista de regras solta. Este recurso liga o NSG à NIC, ou seja, coloca o porteiro na porta. Sem ele, as regras existem mas não valem para a VM.

### 6.4 O caminho de uma requisição

1. Alguém digita o seu domínio. O DNS devolve o **IP público**.
2. O pacote chega e o **NSG** confere: "porta 443? Regra `allow-https`, pode passar".
3. A **NIC** entrega o pacote ao IP privado da VM, dentro da sub-rede.
4. O servidor web na VM (por exemplo, o Caddy) responde.

Se alguém tentar a porta 22 a partir de outro IP, o NSG barra no passo 2 e a VM nem fica sabendo.

---

## 7. Máquina virtual

Com a rede pronta, falta o servidor em si. Ele tem três ingredientes: **como você entra** (chave SSH), **qual sistema roda** (imagem) e **onde ele mora** (a NIC da seção 6).

### 7.1 Chave SSH

A VM usa **só chave SSH**, sem senha. Uma senha pode ser adivinhada por tentativa e erro. Uma chave ed25519 não pode, na prática.

A chave vem em **par**:
- **Privada:** fica só na sua máquina. Nunca vai para o Git, para o Terraform nem para ninguém.
- **Pública:** pode ser distribuída. É a que vai para a VM, como um "cadeado" que só a sua chave privada abre.

```bash
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519_azure -C "azure-portfolio"
```

- `-t ed25519`: algoritmo moderno, curto e seguro.
- `-f`: arquivo de saída. Gera `id_ed25519_azure` (privada) e `id_ed25519_azure.pub` (pública).
- `-C`: um comentário, só para você reconhecer a chave depois.
- Defina uma senha (*passphrase*) quando perguntado. Ela protege a chave privada caso o arquivo vaze.

### 7.2 Imagem do sistema

A imagem é o "instalador pronto" do sistema operacional. Como a VM é Arm64, a imagem precisa ser Arm64. Para listar as imagens da Canonical (a empresa do Ubuntu) disponíveis na região:

```bash
az vm image list-skus --location westus2 --publisher Canonical --offer ubuntu-24_04-lts -o table
```

Procure o SKU `server-arm64`. A imagem para x64 seria `server`. Escolher a arquitetura errada faz a criação falhar.

A imagem é identificada por quatro campos: `publisher` (quem publica), `offer` (o produto), `sku` (a variante) e `version`.

### 7.3 `vm.tf`

```hcl
resource "azurerm_linux_virtual_machine" "vm" {
  name                = "vm-portfolio"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  size                = var.vm_size
  admin_username      = var.admin_username

  network_interface_ids = [azurerm_network_interface.nic.id]

  disable_password_authentication = true

  admin_ssh_key {
    username   = var.admin_username
    public_key = file(var.ssh_public_key_path)
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
    disk_size_gb         = 30
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server-arm64"
    version   = "latest"
  }
}
```

### 7.4 Explicação, campo por campo

- `size`: o tamanho (SKU) escolhido na seção 2. Vem de `var.vm_size` (seção 8).
- `admin_username`: o usuário criado na VM. Não existe `root` por SSH; você entra com esse usuário e usa `sudo`.
- `network_interface_ids`: liga a VM à NIC. É uma **lista** (`[...]`) porque uma VM pode ter várias placas de rede.
- `disable_password_authentication = true`: desliga o login por senha. Só entra quem tem a chave privada.
- `admin_ssh_key`: instala a chave pública no usuário administrador. `file(...)` lê o arquivo local na hora do `plan`.
- `os_disk`: o disco do sistema.
  - `caching = "ReadWrite"`: usa cache para acelerar leitura e escrita. É o recomendado para disco de sistema.
  - `StandardSSD_LRS`: SSD comum, boa relação custo/desempenho. O HDD `Standard_LRS` é um pouco mais barato, mas lento. `LRS` quer dizer que há cópias só dentro de um datacenter.
  - `disk_size_gb = 30`: suficiente para sistema, Docker e imagens. Aumentar depois é possível; diminuir não.
- `source_image_reference`: a imagem do sistema. `version = "latest"` pega a mais recente **na criação**. Depois disso, a VM não troca sozinha de imagem.
- Não há `admin_password`: não existe senha.

---

## 8. Variáveis e outputs

Até aqui, valores como o tamanho da VM e o seu IP estavam "chumbados" no código. Variáveis separam **o que muda** (valores) **do que é estrutura** (recursos). Outputs fazem o caminho contrário: devolvem a você informações que só existem depois de criar a infraestrutura.

### 8.1 `variables.tf`

```hcl
variable "location" {
  type    = string
  default = "westus2"
}

variable "vm_size" {
  type    = string
  default = "Standard_B2pls_v2"
}

variable "admin_username" {
  type    = string
  default = "azureuser"
}

variable "ssh_public_key_path" {
  type    = string
  default = "~/.ssh/id_ed25519_azure.pub"
}

variable "allowed_ssh_cidr" {
  type        = string
  description = "IP (ou faixa) autorizado a acessar a porta 22, em CIDR. Ex.: 203.0.113.10/32"
}
```

- `type`: o tipo do valor (`string`, `number`, `bool`...). O Terraform recusa valores do tipo errado.
- Variáveis com `default` são opcionais.
- `allowed_ssh_cidr` **não tem default** de propósito: o Terraform exige que você informe, para que a 22 nunca fique aberta por esquecimento.
- Para usar uma variável no código, escreva `var.NOME` (por exemplo, `var.vm_size`).
- Se quiser usar `var.location` no resource group, troque `location = "westus2"` por `location = var.location` no `main.tf`.

### 8.2 `terraform.tfvars`

É o arquivo onde você dá valor às variáveis. O Terraform o lê automaticamente. Ele já está no `.gitignore`, porque pode conter dados pessoais (como o seu IP):

```hcl
allowed_ssh_cidr = "203.0.113.10/32"
```

Troque pelo seu IP público (qualquer site "qual o meu IP" mostra). O `/32` significa "somente este endereço".

Outras formas de informar uma variável: `-var 'allowed_ssh_cidr=IP/32'` na linha de comando, ou uma variável de ambiente `TF_VAR_allowed_ssh_cidr`.

### 8.3 `outputs.tf`

```hcl
output "public_ip" {
  value = azurerm_public_ip.pip.ip_address
}

output "ssh_command" {
  value = "ssh -i ~/.ssh/id_ed25519_azure ${var.admin_username}@${azurerm_public_ip.pip.ip_address}"
}
```

- O IP público só é conhecido **depois** do `apply`. O output o exibe sem você precisar procurar no portal.
- `${...}` dentro de um texto insere o valor de uma variável ou recurso.
- Os outputs aparecem ao final do `apply` e podem ser consultados depois com `terraform output`.

---

## 9. Criar e acessar a VM

### 9.1 O ciclo de trabalho

```bash
terraform fmt
terraform validate
terraform plan
terraform apply
```

- `fmt` e `validate` checam o código localmente.
- O `plan` deve mostrar **7 recursos a criar** (VNet, sub-rede, IP público, NSG, NIC, associação NIC–NSG e VM), sem mudança no resource group.
- **Leia o plano** antes de digitar `yes`. Confirme o tamanho, a região e a regra de SSH com o seu IP.
- No `plan`, `+` significa criar, `~` alterar e `-` apagar. Um `-/+` significa **destruir e recriar**, e merece atenção redobrada.
- A criação leva alguns minutos.

### 9.2 Conectar

```bash
terraform output ssh_command
# copie e execute o comando mostrado
```

Na primeira conexão, o SSH pergunta se confia no *fingerprint* do servidor. É a impressão digital da VM, guardada para detectar se alguém se passar por ela no futuro. Responda `yes`.

### 9.3 Conferir

```bash
uname -m              # aarch64
cat /etc/os-release   # Ubuntu 24.04
```

`aarch64` é o nome do Arm64 no Linux. Se aparecer `x86_64`, a imagem ou o tamanho estão trocados.

---

## 10. Operação e custo da VM

Criar a VM é só o começo. Esta seção reúne o que você faz no dia a dia.

- **Parar sem cobrar computação.** Desligar pelo sistema (`shutdown`) **não** basta: o Azure continua reservando a máquina e cobrando. É preciso *desalocar*:

  ```bash
  az vm deallocate -g rg-portfolio -n vm-portfolio
  az vm start      -g rg-portfolio -n vm-portfolio
  ```

  Desalocada, a VM não cobra computação, mas **disco e IP público continuam cobrando**.
- **Desmontar tudo.** `terraform destroy` apaga os recursos do state. O `plan` mostra o que será apagado. Com o resource group isolado, é a forma segura de zerar o custo.
- **Mudar o tamanho** (`vm_size`): o `apply` reinicia a VM.
- **Deriva (*drift*).** Se alguém alterar um recurso pelo portal, o próximo `plan` mostra a diferença em relação ao código. A fonte da verdade deve ser sempre o Terraform.
- **Atualizações do sistema.** A VM não se atualiza sozinha. Rode `sudo apt update && sudo apt upgrade` periodicamente, ou ative `unattended-upgrades` para as atualizações de segurança serem automáticas.

---

## 11. Próximas etapas

Em ordem sugerida, da mais urgente para a mais opcional:

1. **Budget** com alerta de gasto, no Terraform (`azurerm_consumption_budget_resource_group`). É a proteção contra surpresas na conta.
2. **Instalar Docker** e configurar o servidor: manualmente no início, depois com **cloud-init** (`custom_data` na VM) ou **Ansible**, para a configuração também ser reproduzível.
3. **DNS**: apontar o domínio para o IP público e emitir o certificado HTTPS (por exemplo, com Caddy).
4. **Infracost** para estimar o custo antes de cada mudança.
5. **GitHub Actions** para rodar `fmt`, `validate` e `plan` no CI.
6. Mover o state para um **backend remoto** (Azure Storage), com lock. Assim o state não depende do seu computador.

---

## 12. Problemas comuns

| Problema | Causa | Solução |
|---|---|---|
| `NotAvailableForSubscription` ao criar a VM | Tamanho ou região bloqueados na assinatura | Escolher um tamanho liberado (`az vm list-skus`) |
| `az vm list-usage` volta vazio | Provider `Microsoft.Compute` não registrado | `az provider register -n Microsoft.Compute --wait` |
| Erro de cota (`QuotaExceeded`) | Limite de vCPUs da região ou da família é 0 ou insuficiente | Mudar de região/tamanho ou pedir aumento de cota |
| `plan` demora minutos na primeira vez | O provider registra resource providers | Aguardar; se passar de ~10 min, `TF_LOG=INFO terraform plan` |
| Erro de lock do state após interromper um comando | Lock ficou preso | `terraform force-unlock <ID>` (o ID está no arquivo `.terraform.tfstate.lock.info`) |
| Nome do recurso já em uso após apagar o state | O state foi perdido e o recurso continua existindo no Azure | Restaurar o state ou usar `terraform import` |
| `No value for required variable` | `allowed_ssh_cidr` não tem default | Criar o `terraform.tfvars` ou usar `-var 'allowed_ssh_cidr=IP/32'` |
| `Connection timed out` no SSH | O seu IP mudou, ou a regra do NSG não casa | Conferir o IP atual e atualizar `allowed_ssh_cidr` |
| `Permission denied (publickey)` | Chave errada, ou usuário diferente de `admin_username` | Usar `-i` com a chave privada correspondente à `.pub` enviada, e o usuário certo |
| Erro de imagem ou "Gen2" ao criar a VM | Imagem x64 em tamanho Arm (ou o contrário) | Usar o SKU `server-arm64` para tamanhos `p` (Arm) |
| Site não responde nas portas 80/443 | NSG sem regra, ou firewall local da VM bloqueando | Conferir as regras do NSG e o `ufw`/`iptables` dentro da VM |

**Dica para diagnosticar rede:** vá de fora para dentro, na ordem do caminho da seção 6.4. Primeiro o DNS (o domínio aponta para o IP certo?), depois o NSG (a regra existe e o IP de origem casa?), depois o firewall dentro da VM, e por fim o programa (ele está rodando e escutando na porta?).

---

## 13. Checklist

- [x] Assinatura ativa e `az login` feito
- [x] `Microsoft.Compute` e `Microsoft.Network` = `Registered`
- [x] Cota de vCPUs na região escolhida suficiente
- [x] Pasta do projeto com `.gitignore` e `main.tf`
- [x] `terraform init` sem erros
- [x] `terraform validate` retorna `Success! The configuration is valid.`
- [x] `terraform plan` mostra o esperado
- [x] `terraform apply` criou o resource group (conferido no portal)
- [ ] Chave SSH criada (`ssh-keygen`)
- [ ] `network.tf`, `vm.tf`, `variables.tf`, `outputs.tf` e `terraform.tfvars` criados
- [ ] `terraform plan` revisado (tamanho, região, regra de SSH)
- [ ] `terraform apply` criou rede e VM
- [ ] SSH funciona e `uname -m` mostra `aarch64`
- [ ] Portas 80/443 acessíveis (depois de instalar um servidor web)
