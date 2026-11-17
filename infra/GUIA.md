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

Antes da VM, é preciso montar a rede onde ela vai ficar. O Terraform lê todos os `.tf` da pasta, então dá para separar em arquivos (`network.tf`, `vm.tf`, `variables.tf`, `outputs.tf`) só por organização.

```
Internet
   │
   ▼
IP público ──► NIC ──► VM
                │
                ├─ NSG (firewall: libera 22, 80, 443)
                └─ Sub-rede 10.0.1.0/24 ⊂ VNet 10.0.0.0/16
```

### 6.1 Endereçamento

- **VNet**: rede privada. `10.0.0.0/16` oferece cerca de 65 mil endereços privados.
- **Sub-rede**: fatia da VNet. `10.0.1.0/24` oferece 251 endereços utilizáveis (o Azure reserva 5). Mais que suficiente para um servidor.
- Esses endereços são privados e só valem dentro do Azure. O acesso de fora é feito pelo IP público.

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

### 6.3 Explicação

**Referências entre recursos.** `azurerm_resource_group.rg.name` e `azurerm_subnet.subnet.id` não são texto fixo: são valores de outros recursos. Por causa delas, o Terraform monta um **grafo de dependências** e cria tudo na ordem certa (resource group → VNet → sub-rede → ... → VM), em paralelo quando possível. Você não precisa declarar a ordem.

**IP público.**
- `allocation_method = "Static"`: o IP não muda se a VM for desligada. Importante para o DNS apontar sempre para o mesmo endereço.
- `sku = "Standard"`: o SKU Basic está sendo descontinuado. O Standard é **fechado por padrão**: sem uma regra no NSG liberando a porta, nada entra.
- Tem custo mensal (~US$3–4), mesmo com a VM desligada.

**NSG (firewall).**
- Cada regra tem **prioridade** (100 a 4096). Menor número é avaliado primeiro.
- O que não casa com nenhuma regra `Allow` é bloqueado pelas regras padrão do Azure.
- `source_address_prefix`: de onde o tráfego pode vir. `*` significa qualquer lugar.
- **SSH (22) restrito ao seu IP.** Deixar a 22 aberta para o mundo atrai varreduras e tentativas de login automáticas, que começam em minutos. Por isso a regra usa `var.allowed_ssh_cidr` (ex.: `203.0.113.10/32`).
  - Se o seu IP residencial muda, atualize a variável e rode `apply` de novo.
  - Se um deploy automático (GitHub Actions) precisar entrar por SSH, os IPs dos runners são muitos e mudam. Alternativas: abrir a 22 temporariamente durante o deploy, usar Azure Bastion ou uma VPN, ou fazer o servidor *puxar* a imagem em vez de o CI empurrar.
- 80 e 443 ficam abertas ao mundo porque é um site público.

**NIC.** Liga a VM à sub-rede, ao IP público e (pela associação) ao NSG. `Dynamic` significa que o Azure escolhe o IP privado dentro da sub-rede.

---

## 7. Máquina virtual

### 7.1 Chave SSH

A VM usa **só chave SSH**, sem senha. A chave privada fica na sua máquina (nunca vai para o Git nem para o Terraform); só a **pública** é enviada à VM.

```bash
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519_azure -C "azure-portfolio"
```

- `-t ed25519`: algoritmo moderno, curto e seguro.
- `-f`: arquivo de saída. Gera `id_ed25519_azure` (privada) e `id_ed25519_azure.pub` (pública).
- Defina uma senha (*passphrase*) quando perguntado.

### 7.2 Imagem do sistema

Como a VM é Arm64, a imagem precisa ser Arm64. Para listar as imagens da Canonical disponíveis na região:

```bash
az vm image list-skus --location westus2 --publisher Canonical --offer ubuntu-24_04-lts -o table
```

Procure o SKU `server-arm64`. A imagem para x64 seria `server`. Escolher a arquitetura errada faz a criação falhar.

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

### 7.4 Explicação

- `size`: o tamanho (SKU) escolhido na seção 2.
- `disable_password_authentication = true`: desliga o login por senha. Só entra quem tem a chave privada.
- `admin_ssh_key`: instala a chave pública no usuário administrador. `file(...)` lê o arquivo local na hora do `plan`.
- `os_disk`: disco do sistema.
  - `StandardSSD_LRS`: SSD comum, boa relação custo/desempenho (HDD `Standard_LRS` é um pouco mais barato, mas lento).
  - `disk_size_gb = 30`: suficiente para sistema, Docker e imagens. Aumentar depois é possível; diminuir não.
- `source_image_reference`: a imagem do sistema. `version = "latest"` pega a mais recente **na criação**; depois disso a VM não troca sozinha de imagem.
- Não há `admin_password`: não existe senha.

---

## 8. Variáveis e outputs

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

- Variáveis com `default` são opcionais. `allowed_ssh_cidr` **não tem default** de propósito: o Terraform exige que você informe, para que a 22 nunca fique aberta por esquecimento.
- Se quiser usar `var.location` no resource group, troque `location = "westus2"` por `location = var.location` no `main.tf`.

### 8.2 `terraform.tfvars`

Arquivo com os valores das variáveis (já está no `.gitignore`):

```hcl
allowed_ssh_cidr = "203.0.113.10/32"
```

Troque pelo seu IP público (qualquer site "qual o meu IP" mostra). O `/32` significa "somente este endereço".

### 8.3 `outputs.tf`

```hcl
output "public_ip" {
  value = azurerm_public_ip.pip.ip_address
}

output "ssh_command" {
  value = "ssh -i ~/.ssh/id_ed25519_azure ${var.admin_username}@${azurerm_public_ip.pip.ip_address}"
}
```

Os outputs são exibidos ao final do `apply` e podem ser consultados depois com `terraform output`.

---

## 9. Criar e acessar a VM

```bash
terraform fmt
terraform validate
terraform plan
terraform apply
```

- O `plan` deve mostrar **7 recursos a criar** (VNet, sub-rede, IP público, NSG, NIC, associação NIC–NSG e VM), sem mudança no resource group.
- **Leia o plano** antes de digitar `yes`: confirme o tamanho, a região e a regra de SSH com o seu IP.
- A criação leva alguns minutos.

Depois, conecte:

```bash
terraform output ssh_command
# copie e execute o comando mostrado
```

Confirme que a VM é Arm64 e que a imagem é a esperada:

```bash
uname -m              # aarch64
cat /etc/os-release   # Ubuntu 24.04
```

Na primeira conexão, o SSH pergunta se confia no *fingerprint* do servidor; responda `yes`.

---

## 10. Operação e custo da VM

- **Parar sem cobrar computação:** parar pelo sistema (`shutdown`) **não** basta. É preciso *desalocar*:

  ```bash
  az vm deallocate -g rg-portfolio -n vm-portfolio
  az vm start      -g rg-portfolio -n vm-portfolio
  ```

  Desalocada, a VM não cobra computação, mas disco e IP público continuam cobrando.
- **Desmontar tudo:** `terraform destroy` apaga os recursos do state (o `plan` mostra o que será apagado). Com o resource group isolado, é a forma segura de zerar o custo.
- **Mudar o tamanho** (`vm_size`): o `apply` reinicia a VM.
- **Deriva (*drift*):** se alguém alterar um recurso pelo portal, o próximo `plan` mostra a diferença em relação ao código. A fonte da verdade deve ser o Terraform.
- **Atualizações do sistema:** a VM não se atualiza sozinha. Rode `sudo apt update && sudo apt upgrade` periodicamente, ou ative `unattended-upgrades`.

---

## 11. Próximas etapas

1. **Budget** com alerta de gasto, no Terraform (`azurerm_consumption_budget_resource_group`).
2. **Instalar Docker** e configurar o servidor: manualmente no início, depois com **cloud-init** (`custom_data` na VM) ou **Ansible**.
3. **DNS**: apontar o domínio para o IP público e emitir o certificado HTTPS (por exemplo, com Caddy).
4. **Infracost** para estimar custo antes de cada mudança.
5. **GitHub Actions** para rodar `fmt`, `validate` e `plan` no CI.
6. Mover o state para um **backend remoto** (Azure Storage), com lock.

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
