# ADR 0003: Imagem multi-arch

- Status: aceito (a forma de compilar ainda está em aberto)
- Data: 2026-11-21

**Decisão.** O CI publica uma imagem Docker multi-arch, `linux/arm64` e `linux/amd64`, num único manifesto no ghcr.io. **Por quê:** a VM atual é Arm64, mas a máquina de desenvolvimento e o destino da migração (Google Cloud e2-micro) são x86. Com as duas arquiteturas desde o começo, migrar não exige refazer o build, e dá para rodar a mesma imagem localmente sem emulação. **Consequências:** o CI demora mais (dois builds) e os testes devem rodar nas duas arquiteturas, se possível. Continua em aberto como compilar o arm64: runner `ubuntu-24.04-arm` (preferido, se gratuito para o repositório) ou `cargo-zigbuild`.
