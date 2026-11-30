# ADR 0004: Hospedagem no Google Cloud

- Status: aceito
- Data: 2026-11-28
- Substitui: ADR 0001 e ADR 0003

**Decisão.** O site roda numa VM `e2-micro` (x86_64, 1 GB) do Google Cloud em `us-east1`, com disco `pd-standard` de 30 GB e um IPv4 público estático, provisionada com Terraform em `infra/`. A VM hospeda só este projeto. O CI publica apenas `linux/amd64`.

**Por quê.** O [free tier](https://docs.cloud.google.com/free/docs/free-cloud-features) cobre a VM e o disco. O que se paga é o IPv4 (US$ 0,005/h, ~US$ 3,65/mês), que cabe no [crédito de US$ 10/mês do Google AI Pro](https://developers.google.com/profile/help/benefits). `us-east1` é, entre as regiões do free tier (`us-west1`, `us-central1`, `us-east1`), a mais próxima do Brasil; a latência não foi medida. Com VM e computador de desenvolvimento em x86, o build arm64 deixou de ser necessário.

**Alternativas.**

- Continuar na Azure: o crédito se esgotaria em ~8 meses.
- `southamerica-east1` (São Paulo): ping menor, mas fora do free tier.
- `e2-small` (2 GB): a VM sozinha passa do crédito (~US$ 12/mês, preço de fonte de terceiros).
- Só IPv6: evitaria o IPv4, mas visitantes sem IPv6 precisariam de um proxy e o download da imagem do ghcr.io poderia falhar.
- Manter a imagem multi-arch: facilitaria voltar para ARM, com um CI mais lento.

**Consequências.** 1 GB de RAM, com CPU compartilhada. As páginas do crédito não citam o Compute Engine pelo nome, mas em 29/11/2026 o escopo exibido em Billing → Credits era "all of Google Cloud Platform and Google Maps APIs", que inclui o Compute Engine; falta confirmar, no primeiro relatório de faturamento, que o IPv4 foi abatido. Cada parcela do crédito vence em 1 ano. Sem o AI Pro, o IPv4 passa a ser pago. Tráfego de saída acima de 1 GB/mês é cobrado. O orçamento só alerta, não limita o gasto.
