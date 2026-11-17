# Guia: Terraform + Azure for Students (explicado como se você tivesse 5 anos)

Data: 2026-11-17 · Projeto: portfólio de infraestrutura (uma VM no Azure criada com Terraform)

Este guia conta **onde você está, o que cada coisa é, por que fazemos cada passo e o que digitar agora**. Nada de palavra difícil sem explicação.

---

## 0. A história toda em uma historinha

Imagine que você quer **alugar um terreno** na internet para colocar o seu site.

- A **nuvem** (Azure) é uma cidade enorme cheia de terrenos e computadores que você pode alugar por mês.
- Uma **VM** (máquina virtual) é um computador que você aluga lá. Fica ligado o tempo todo, e seu site mora nele.
- O **Terraform** é como uma **lista de compras escrita num papel**. Você escreve: "quero 1 terreno aqui, com este nome". O Terraform lê o papel e vai até a cidade (Azure) fazer as compras por você.
- Por que escrever num papel em vez de clicar nos botões do site? Porque o papel pode ser **guardado, copiado, melhorado e refeito**. Se der problema, é só rodar de novo. Isso impressiona num portfólio.

Hoje vamos fazer só **a primeira linha da lista de compras**: criar uma "gaveta" chamada `rg-portfolio`. Ela não custa nada. Depois vamos colocar coisas dentro dela (rede, VM).

---

## 1. Onde você está agora

| Item | Estado | O que isso quer dizer (para 5 anos) |
|---|---|---|
| Conta Azure for Students | Ativa (Gmail, Default Directory, ~US$538 de crédito, expira em 16/11/2027) | Você ganhou uma "mesada" de US$538 para gastar na cidade da nuvem por 12 meses. |
| Subscription ID | `9e89ac34-d2e5-4a9e-ace9-780fa0064e9f` | É o **número da sua carteirinha**. Diz ao Azure de quem é a mesada. Não é senha, é só um número de identificação. |
| Azure CLI no WSL (`az`) | Instalado (2.72.0) e logado | Um **controle remoto** de texto para falar com o Azure. Você já mostrou sua carteirinha para ele. |
| Terraform no WSL | Instalado (v1.17.2), em `/usr/local/bin/terraform` | O **leitor da lista de compras** já está no seu computador. |
| Cloud Shell (navegador) | Funciona | Um terminal que mora dentro do site do Azure. Usado para consultar região, tamanho e preço. |
| `Microsoft.Compute` | **NotRegistered** | O Azure ainda **não liberou** a seção "computadores" para a sua conta. Precisa pedir (passo 3). |
| `Microsoft.Network` | Pedido feito; confirmar | Mesma coisa, para a seção "redes/cabos". Precisa confirmar (passo 3). |
| `terraform init/plan/apply` | **Ainda não rodado** | Ainda não usamos a lista de compras. |

---

## 2. Decisões já tomadas (e por quê)

### 2.1 Orçamento: quanto posso gastar?

- Você tem US$538 para 12 meses. Dividindo: 538 ÷ 12 ≈ **US$44 por mês**.
- Essa mesada paga **tudo**: o computador (VM), o disco (onde ficam os arquivos, ~US$2–5) e o endereço público na internet (IP, ~US$3–4).
- Tirando disco e IP, sobram **no máximo uns US$35 por mês para a VM**.

Pense assim: é como dividir a mesada do ano pelos meses para não ficar sem dinheiro em agosto.

### 2.2 Região e tamanho: onde alugar e qual computador?

- **Região** = em qual cidade do mundo fica o computador (ex.: `westus2` fica no oeste dos EUA).
- **Tamanho** = quão forte é o computador (`Standard_B2pls_v2` = 2 "cérebros" e 4 GB de memória).
- Rodamos um scan (`az vm list-skus`) para ver quais tamanhos **sua conta de estudante tem permissão** de alugar, e consultamos a API de preços.

| Opção | RAM | VM / mês | Total est. / mês | 12 meses |
|---|---|---|---|---|
| **westus2 `Standard_B2pls_v2`** (Arm64) ← escolha | 4 GB | ~US$24,53 | ~US$31–32 | ~US$375 |
| swedencentral `Standard_B2pls_v2` (Arm64) | 4 GB | ~US$25,11 | ~US$32 | ~US$385 |
| swedencentral `Standard_B2als_v2` (x64) ← plano B | 4 GB | ~US$28,40 | ~US$35–36 | ~US$425 |
| chilecentral `Standard_B2als_v2` (x64) | 4 GB | ~US$38,40 | ~US$45 | ~US$540 (estoura) |
| `B2ps_v2`, `B2as_v2` (8 GB) | 8 GB | US$49–77 | estoura | estoura |

**Escolha: westus2 + `Standard_B2pls_v2`.** É a opção mais barata que cabe na mesada.

**O que é "Arm64"?** Existem dois "sotaques" de computador: **x64** (o do seu PC) e **Arm64** (o dos celulares, mais econômico). Um programa feito para um sotaque não roda direto no outro. Você disse que não se importa e quer aprender isso, então vamos de Arm64 (que também é o que o seu `CLAUDE.md` já prevê para produção).

Avisos importantes:
- Em westus2 e centralus, só os tamanhos Arm (`B2p*`) apareceram liberados para você.
- Cada tamanho apareceu com **dois preços**. O menor (diferença ~US$6,7) deve ser o do Linux simples. **Confira na tela de criação / na fatura.**
- Os preços são de "tabela". O valor real está em **Cost Management → Cost analysis**.
- **Dica de economia:** se você **desligar a VM (deallocate)**, o Azure para de cobrar o computador. Disco e IP continuam cobrando um pouquinho. É como apagar a luz ao sair do quarto.

---

## 3. O que fazer agora (passo a passo)

### 3.1 No Cloud Shell (navegador, prompt `joaohulck [ ~ ]$`)

**Passo A: pedir ao Azure para liberar as seções "computadores" e "redes".**

O Azure é como um shopping com várias lojas. Sua conta nova só tem a loja principal aberta. Antes de alugar um computador, você precisa **pedir para abrir a loja de computadores** (`Compute`) e a loja de redes (`Network`).

```bash
az provider register -n Microsoft.Compute --wait
az provider register -n Microsoft.Network --wait
```

- `az provider register` = "por favor, libere esta loja para mim".
- `-n Microsoft.Compute` = "o nome da loja é Compute".
- `--wait` = "fico esperando aqui até terminar" (pode levar 1–2 minutos).

**Passo B: conferir se deu certo.**

```bash
az provider show -n Microsoft.Compute --query registrationState -o tsv
az provider show -n Microsoft.Network --query registrationState -o tsv
```

- `show` = "me mostre o estado".
- `--query registrationState` = "só me diga o estado, não o resto".
- `-o tsv` = "responda em texto simples".

Os dois devem responder **`Registered`**. Se aparecer `Registering`, espere um pouco e rode de novo. Se aparecer `NotRegistered`, rode o Passo A outra vez.

**Passo C: ver quantos "cérebros" (vCPUs) você tem permissão de usar em westus2.**

```bash
az vm list-usage --location westus2 -o table | head -20
```

- `list-usage` = "mostre o que eu já usei e o limite que posso usar".
- `-o table` = "em forma de tabela".
- `| head -20` = "mostre só as 20 primeiras linhas" (a lista é enorme).

Procure estas duas linhas:
- **Total Regional vCPUs**: a coluna `Limit` precisa ser **pelo menos 2**.
- A família **Bpsv2** (Arm): a coluna `Limit` também precisa ser **pelo menos 2**.

Como entender: o `Limit` é "quantos cérebros de computador você pode alugar ao mesmo tempo". Nossa VM usa 2. Se o limite for 0, não dá para alugar.

Se algum for 0, mude para swedencentral (plano B) ou me avise.

---

### 3.2 No WSL (terminal Ubuntu, pasta do projeto)

> Regra de ouro: **todos os comandos `terraform` ficam no WSL**, não no Cloud Shell. O Cloud Shell é só para consultas.

**Passo D: criar a pasta do projeto.**

```bash
mkdir -p ~/SRS/infra
cd ~/SRS/infra
code .
```

- `mkdir -p` = "crie a pasta (e não reclame se já existir)".
- `cd` = "entre nessa pasta".
- `code .` = "abra esta pasta no VS Code".

Se o `code` não abrir, use o VS Code no Windows com a extensão **WSL**.

**Passo E: criar dois arquivos dentro de `infra/`.**

Crie-os **colando no editor** (não no terminal; veja o problema 5 na seção 6).

**Arquivo 1: `.gitignore`** (a lista do que o Git deve **ignorar**, para não publicar coisas privadas ou pesadas por engano):

```
.terraform/
*.tfstate
*.tfstate.*
*.tfvars
crash.log
*.pem
```

Linha por linha:
- `.terraform/` = pasta onde o Terraform guarda o plugin baixado (é pesada e pode ser baixada de novo).
- `*.tfstate` e `*.tfstate.*` = o "caderninho de anotações" do Terraform (explico na seção 4). Pode ter segredos.
- `*.tfvars` = arquivos de valores pessoais (podem ter segredos).
- `crash.log` = relatório de quando o Terraform quebra.
- `*.pem` = chaves privadas SSH. **Nunca** vão para o Git.

**Arquivo 2: `main.tf`** (a lista de compras de verdade):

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
  subscription_id = "9e89ac34-d2e5-4a9e-ace9-780fa0064e9f"
}

resource "azurerm_resource_group" "rg" {
  name     = "rg-portfolio"
  location = "westus2"
}
```

> **Cuidado ao copiar:** copie **só o que está entre as linhas** ` ```hcl ` e ` ``` `. A palavra `hcl` da primeira linha **não** faz parte do arquivo. Se ela for parar na linha 1 do `main.tf`, o Terraform dá erro.

**Explicando o `main.tf`, bloco por bloco:**

**Bloco 1: `terraform { ... }` → "quais ferramentas eu preciso?"**
- O Terraform sozinho não sabe falar com o Azure. Ele precisa de um **tradutor**, chamado **provider** (plugin).
- `source = "hashicorp/azurerm"` = "o tradutor se chama azurerm, feito pela HashiCorp, e fica na loja pública do Terraform".
- `version = "~> 4.0"` = "aceito a versão 4.0, 4.1, 4.2..., mas **nunca** a 5.0". Isso evita que uma atualização gigante quebre seu código sem aviso.

**Bloco 2: `provider "azurerm" { ... }` → "como me conecto ao Azure?"**
- `features {}` = uma caixinha que o provider **exige**, mesmo vazia. Serve para ligar comportamentos extras. Vazia = jeito padrão.
- `subscription_id = "..."` = sua carteirinha. Diz em qual conta cobrar. A versão 4 do provider **obriga** informar isso.
- Note que **não tem senha** no arquivo. O Terraform usa o login que você já fez com `az login`. Seguro e simples.

**Bloco 3: `resource "azurerm_resource_group" "rg" { ... }` → "o que eu quero criar?"**
- `resource "TIPO" "NOME"`: o tipo é `azurerm_resource_group`; `rg` é só um **apelido interno** para usar no código. O Azure nunca vê esse apelido.
- **Resource group** (grupo de recursos) = uma **gaveta etiquetada**. Tudo que você criar (VM, rede, disco) vai dentro de uma gaveta. Se jogar a gaveta fora, tudo dentro vai junto. Ótimo para limpar.
- `name = "rg-portfolio"` = a etiqueta da gaveta. ("rg" = resource group.)
- `location = "westus2"` = em qual cidade a gaveta fica.
- **Custa R$ 0.** A gaveta vazia é grátis.

**Passo F: rodar o Terraform, nesta ordem.**

```bash
terraform init
terraform plan
terraform apply
```

- **`terraform init`** → "prepare tudo". Baixa o tradutor `azurerm` e cria a pasta `.terraform/` e o arquivo `.terraform.lock.hcl` (que anota a versão exata baixada; **guarde esse no Git**).
- **`terraform plan`** → "me mostre o que você **faria**, sem fazer". Deve mostrar `Plan: 1 to add, 0 to change, 0 to destroy` (1 coisa a criar, 0 a mudar, 0 a apagar). É como ler a lista de compras em voz alta antes de sair. **Não cria nada.**
- **`terraform apply`** → "agora faça". Ele mostra o plano de novo e pergunta `Do you want to perform these actions?`. Digite **`yes`**. Cria a gaveta `rg-portfolio` e **não gasta crédito**.

Dois comandos extras que ajudam, rode depois do `init`:

```bash
terraform fmt
terraform validate
```

- `fmt` = arruma o espaçamento do código (como alinhar o caderno).
- `validate` = confere se o texto faz sentido (como revisar a ortografia). Teria pego o erro do `hcl` na linha 1.

**Passo G: conferir no portal.**

Abra o portal do Azure → **Resource groups** → procure `rg-portfolio`. Se aparecer, funcionou.

---

## 4. Conceitos desta fase (um por um)

- **Declarativo**: você diz **como quer o resultado final**, não **como chegar lá**. Exemplo: "quero 1 gaveta chamada X". Se ela já existe, o Terraform não faz nada. Se não existe, cria. Você não escreve "se não existe então crie".
- **Provider**: o tradutor entre o Terraform e uma nuvem. `azurerm` = Azure. Para trocar de nuvem, troca o tradutor **e** reescreve os recursos (cada nuvem tem nomes diferentes).
- **Resource**: uma coisa que o Terraform cria. Formato: `resource "TIPO" "NOME_INTERNO" { ... }`. O nome interno (ex.: `rg`) só serve para um recurso apontar para o outro dentro do código.
- **State** (`terraform.tfstate`): o **caderninho de anotações** do Terraform. Ele anota "criei a gaveta X, o id dela é Y". Na próxima vez, compara o caderninho com a lista e sabe o que falta. **Regras:**
  - Nunca vai para o Git (pode conter segredos).
  - **Não apague** depois do `apply`. Sem o caderninho, o Terraform esquece que criou a gaveta e tenta criar de novo (e dá erro, porque o nome já existe).
- **Variáveis e outputs**: *variáveis* são as "perguntas" que o código faz (qual região? qual tamanho?). *Outputs* são as "respostas" que ele devolve no fim (qual é o IP da VM?).
- **Autenticação**: como o Terraform prova que é você. Ele usa o login do `az login`. Nenhuma senha escrita em arquivo.

**O que uma VM precisa para funcionar** (é o próximo passo). Pense numa casa:

| Peça | Analogia |
|---|---|
| Resource group | A gaveta onde tudo fica guardado |
| Rede virtual | O bairro |
| Sub-rede | A rua dentro do bairro |
| IP público | O endereço da casa, para as visitas acharem |
| NSG (firewall) | O porteiro: decide quem entra (SSH, 80, 443) |
| NIC (placa de rede) | A porta da casa, ligada na rua |
| VM | A casa, ou melhor, o computador em si |

### Ciclo de vida (o que fazer sempre)
1. **`plan` antes de todo `apply`.** Leia o que vai mudar. É a sua rede de segurança.
2. **`apply`** cria ou altera.
3. **`destroy`** apaga tudo. Só use se quiser desmontar tudo. Para um site que fica no ar, **não** faz parte do dia a dia.

### Sobre custo
O Terraform **não mostra preço**. Para estimar:
- API de preços do Azure (como fizemos);
- calculadora do Azure;
- depois, a ferramenta **Infracost**, que lê o seu `.tf` e diz quanto vai custar.

Para acompanhar o gasto real: **Cost analysis** e **Budgets** (dá para criar um orçamento com alerta, até pelo Terraform: "me avise quando chegar em US$30").

### Sobre o crédito
Vale por 12 meses (até 16/11/2027). Depois disso a VM é desativada, a menos que você converta para uma assinatura paga ou renove o Student. Planeje migrar para o Google Cloud (e2-micro grátis) ou outra opção **antes** de acabar. Se tudo estiver em Terraform, mudar é bem mais fácil, porque a "lista de compras" já está escrita.

---

## 5. Próximas etapas do projeto

1. **Rede**: rede virtual, sub-rede, IP público, NSG (liberando só SSH, depois 80/443) e NIC.
2. **VM** `Standard_B2pls_v2` (Ubuntu 24.04 **arm64**) com chave SSH (entrar com uma "chave" em vez de senha).
3. **Variáveis** (`variables.tf`) para região, tamanho e nome; **outputs** (`outputs.tf`) com o IP.
4. **Budget** com alerta de gasto, no próprio Terraform.
5. **Infracost** para estimar custo; depois automação com **GitHub Actions** (rodar o Terraform sozinho a cada mudança).
6. Configurar o servidor com **Ansible** (instalar Docker, Caddy etc.); depois mover o state do Terraform para um **backend remoto** (guardar o caderninho num lugar seguro na nuvem).

---

## 6. Problemas que já apareceram (e como resolver)

| # | Problema | Causa (em português simples) | Solução |
|---|---|---|---|
| 1 | `AADSTS50020` ao entrar no portal | Sua conta pessoal tentou entrar na "empresa" da UFABC por engano | Entrar em janela anônima só com o Gmail; Default Directory |
| 2 | `NotAvailableForSubscription` na criação da VM | A conta de estudante **não pode** alugar aquele tamanho/região | Escolher um tamanho liberado (scan de `az vm list-skus`) |
| 3 | `az vm list-usage` volta vazio | A "loja" Compute não foi liberada | `az provider register -n Microsoft.Compute --wait` |
| 4 | `apt update` com `NO_PUBKEY` (GitHub CLI, HashiCorp) | O Ubuntu 20.04 do WSL não reconhece as "assinaturas" desses repositórios | Repositórios desativados (`*.disabled` em `/etc/apt/sources.list.d/`); Terraform instalado pelo binário oficial |
| 5 | URL com `$\{VAR\}` e erro 404 | O terminal zsh colocou barras `\` extras ao colar `{}` | Colar arquivos no editor; em comandos, evitar `${...}` (usar `$VAR`) |
| 6 | `main.tf` com a palavra `hcl` na linha 1 e o Terraform dá erro | A etiqueta ` ```hcl ` do Markdown foi copiada junto com o código | Apagar a linha 1. O arquivo deve começar com `terraform {` |

Observação: o Ubuntu 20.04 já saiu do suporte padrão. Para o resto do projeto vale instalar um Ubuntu 24.04 no WSL (`wsl --install -d Ubuntu-24.04`, no PowerShell).

---

## 7. Checklist (marque um por um)

- [ ] `Microsoft.Compute` e `Microsoft.Network` = `Registered`
- [ ] Cota de vCPUs em westus2 OK (Total Regional ≥ 2, Bpsv2 ≥ 2)
- [ ] Pasta `~/SRS/infra` com `.gitignore` e `main.tf` (sem `hcl` na linha 1)
- [ ] `terraform init` sem erros
- [ ] `terraform validate` diz `Success! The configuration is valid.`
- [ ] `terraform plan` mostra `1 to add`
- [ ] `terraform apply` criou `rg-portfolio` (conferido no portal)
- [ ] Rede e VM (próxima etapa)
