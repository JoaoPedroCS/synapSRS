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

## 6. Roteiro do projeto

1. **Resource group** (feito acima).
2. **Rede**: virtual network, sub-rede, IP público, NSG (liberando só SSH, depois 80/443) e NIC.
3. **VM** `Standard_B2pls_v2` (Ubuntu 24.04 **arm64**) com autenticação por chave SSH.
4. **Variáveis** (`variables.tf`) para região, tamanho e nome; **outputs** (`outputs.tf`) com o IP.
5. **Budget** com alerta de gasto, no Terraform.
6. **Infracost** para estimar custo; depois automação com **GitHub Actions**.
7. Configurar o servidor com **Ansible**; depois mover o state para um **backend remoto**.

---

## 7. Problemas comuns

| Problema | Causa | Solução |
|---|---|---|
| `NotAvailableForSubscription` ao criar a VM | Tamanho ou região bloqueados na assinatura | Escolher um tamanho liberado (`az vm list-skus`) |
| `az vm list-usage` volta vazio | Provider `Microsoft.Compute` não registrado | `az provider register -n Microsoft.Compute --wait` |
| Erro de cota (`QuotaExceeded`) | Limite de vCPUs da região ou da família é 0 ou insuficiente | Mudar de região/tamanho ou pedir aumento de cota |
| `plan` demora minutos na primeira vez | O provider registra resource providers | Aguardar; se passar de ~10 min, `TF_LOG=INFO terraform plan` |
| Erro de lock do state após interromper um comando | Lock ficou preso | `terraform force-unlock <ID>` (o ID está no arquivo `.terraform.tfstate.lock.info`) |
| Erro de sintaxe na linha 1 do `.tf` | A etiqueta ` ```hcl ` do Markdown foi copiada junto | Apagar a linha |
| Nome do recurso já em uso após apagar o state | O state foi perdido e o recurso continua existindo no Azure | Restaurar o state ou usar `terraform import` |

---

## 8. Checklist

- [x] Assinatura ativa e `az login` feito
- [x] `Microsoft.Compute` e `Microsoft.Network` = `Registered`
- [x] Cota de vCPUs na região escolhida suficiente
- [x] Pasta do projeto com `.gitignore` e `main.tf`
- [x] `terraform init` sem erros
- [x] `terraform validate` retorna `Success! The configuration is valid.`
- [x] `terraform plan` mostra o esperado
- [x] `terraform apply` criou o resource group (conferido no portal)
- [ ] Rede e VM
