<p align="center">
  <img src="docs/assets/logo.png" width="96" alt="Logótipo do AirCard Next">
</p>

<h1 align="center">AirCard Next</h1>

<p align="center">Substitui o design dos teus cartões Apple Wallet no iOS 16 – 27.3, com cópia de segurança automática e reposição com um toque.</p>

<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | Português
</p>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-16.0%E2%80%9327.3_RC-black?logo=apple&logoColor=white" alt="iOS 16.0-27.3 RC">
  <img src="https://img.shields.io/badge/version-0.2.4-green" alt="Version 0.2.4">
  <img src="https://img.shields.io/badge/license-GPL--3.0-orange" alt="License GPL-3.0">
</p>

<p align="center">
  🌐 <a href="https://aircards.org/">aircards.org</a> · 💬 <a href="https://discord.gg/tUfT4CRJmH">Discord</a> · 📖 <a href="https://aircards.org/pt/guide/">Guia de instalação</a>
</p>

## Compatibilidade

O AirCard Next requer iOS 16.0 ou posterior, e os widgets da Central de Controlo requerem iOS 18.0 ou posterior. Não é necessário jailbreak.

## Funcionalidades

- **Comunidade integrada** — Explora [aircards.org](https://aircards.org/) no separador «Community», descarrega um design de cartão e aplica-o a um cartão Wallet ou guarda-o em Fotografias sem sair da app.
- **Digitaliza e substitui** — Digitaliza os cartões do Apple Wallet e substitui o design de um cartão; o que muda é a imagem do cartão apresentada no teu dispositivo.
- **Cópia automática, reposição com um toque** — O design original é guardado antes de cada substituição, e o separador «Backups» permite-te repô-lo com um toque.
- **Atualiza sem reiniciar** — Atualiza o SpringBoard a partir do separador «About» quando o novo design ainda não aparece, com um registo de sessão no mesmo sítio para resolução de problemas.
- **Widgets da Central de Controlo** — Adiciona widgets da Central de Controlo no iOS 18 e posterior.
- **Três idiomas** — Inclui inglês, chinês simplificado e chinês tradicional; o inglês é o predefinido e podes mudar em «About».
- **A tua conta fica na vista web** — A sessão do separador «Community» vive nos cookies da WebView, os ecrãs nativos nunca leem nem mostram o teu estado de sessão no site e não existe nenhum sistema de contas nativo.

## Capturas de tela

<p align="center">
  <img src="docs/screenshots/community.jpg" alt="Comunidade" width="22%">
  <img src="docs/screenshots/wallet.jpg" alt="Carteira" width="22%">
  <img src="docs/screenshots/backups.jpg" alt="Cópias de segurança" width="22%">
  <img src="docs/screenshots/about.jpg" alt="Sobre" width="22%">
</p>

## Instalação

O IPA não está assinado, por isso tem de ser assinado antes de poder ser executado.

1. Descarrega o IPA do AirCard Next a partir da [versão mais recente no GitHub](https://github.com/aircards-org/aircard-next/releases/latest) (alternativa: o [guia de instalação](https://aircards.org/pt/guide/#install) em aircards.org).
2. Assina-o e instala-o com um dos dois métodos abaixo.
3. Se o iOS pedir, confia no certificado de programador nas Definições e ativa o Modo de Programador, reiniciando quando te for pedido.
4. Abre o AirCard Next e avança para lá do ecrã de boas-vindas. O [guia de instalação](https://aircards.org/pt/guide/) percorre cada passo em detalhe.

**Método 1: Assina tu próprio com o Xcode**

Inicia sessão no Xcode com o teu Apple ID, liga o teu iPhone e depois assina e instala o IPA a partir de Window → Devices and Simulators: seleciona o teu iPhone e adiciona o IPA em Installed Apps.

**Método 2: Ferramentas de sideloading**

Instala o IPA com [SideStore](https://sidestore.io/), [AltStore](https://altstore.io/) ou [Sideloadly](https://sideloadly.io/). Consoante o método que escolheres, a configuração inicial do sideloading pode exigir um computador uma vez.

Ou adiciona a fonte oficial do AltStore/SideStore e instala e atualiza o AirCard Next com um toque, sem descarregar o IPA manualmente:

```
https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json
```

- AltStore: `altstore://source?url=https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json`
- SideStore: `sidestore://source?url=https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json`

> Com um Apple ID gratuito, uma app instalada por sideloading expira ao fim de 7 dias e só podem estar ativas no máximo 3 apps deste tipo ao mesmo tempo. Renova a assinatura antes de expirar, em vez de apagares a app.

## Utilização

1. No separador **«Community»**, escolhe em aircards.org um design de cartão de que gostes.
2. Descarrega-o e depois escolhe **Apply** — ou guarda-o em Fotografias.
3. Escolhe o cartão Wallet que queres alterar e confirma a substituição. O design original é guardado automaticamente antes de qualquer escrita.
4. Se o novo design ainda não aparecer no Wallet, usa **Refresh SpringBoard** no separador «About» e volta a abrir o Wallet.
5. Para anular uma alteração, abre o separador **«Backups»** e repõe o design original com um toque.

Também podes começar pelo separador **«Wallet»** para digitalizar os teus cartões e substituir um design por uma imagem de Fotografias.

## Comunidade

- 🌐 [aircards.org](https://aircards.org/) — Explora e descarrega designs de cartões e partilha os teus próprios designs.
- 💬 [Discord](https://discord.gg/tUfT4CRJmH) — Faz perguntas, pede ajuda e acompanha as novidades da app.

## Compilar a partir do código-fonte

Compilar a partir do código-fonte requer Xcode e [XcodeGen](https://github.com/yonaskolb/XcodeGen). O projeto do Xcode é gerado a partir de `project.yml`:

```bash
brew install xcodegen
xcodegen generate
open AirCardNext.xcodeproj
```

Seleciona o esquema `AirCardNext` no Xcode. Em alternativa, compila uma configuração Release sem assinatura a partir da linha de comandos:

```bash
xcodebuild build \
  -project AirCardNext.xcodeproj \
  -scheme AirCardNext \
  -configuration Release \
  -sdk iphoneos \
  CODE_SIGNING_ALLOWED=NO
```

Consulta [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) para perceberes como a app está construída e [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) para notas sobre CI, testes e assinatura (ambos em inglês).

## Limitações conhecidas

- **Atualizações do iOS** — Uma atualização do sistema pode impedir a substituição de designs até o método subjacente acompanhar a mudança. Considera repor o teu design original antes de atualizar o iOS.
- **Sincronização da Apple** — A sincronização do Wallet ou voltar a adicionar um cartão pode substituir o design alterado pelo design do teu banco; volta a aplicar o design depois.
- **Apple ID gratuito** — As assinaturas de sideloading expiram ao fim de 7 dias, com no máximo 3 apps instaladas desta forma ativas ao mesmo tempo.
- **Apple Pay na vista web** — O Apple Pay pode não estar disponível dentro da vista web do separador «Community», pelo que ao pagares terás de introduzir um cartão manualmente.
- **Widgets** — Os widgets da Central de Controlo requerem iOS 18 ou posterior e uma assinatura correta; não estão disponíveis no iOS 16–17.
- **Cookies de sessão** — A sessão da comunidade é guardada em cookies da WebView, por isso limpar os dados da app ou reinstalá-la termina a tua sessão no site.

## Agradecimentos

As funcionalidades Wallet, Backups e About do AirCard Next baseiam-se no Facet v0.2.3, de huami1314, usado ao abrigo da GPL-3.0 com modificações mínimas. A substituição de designs apoia-se no método hotd0g descoberto pela comunidade. Obrigado.

Facet: [github.com/huami1314/Facet](https://github.com/huami1314/Facet) · Avisos completos de terceiros: [NOTICE.md](NOTICE.md)

## Licença

O AirCard Next é distribuído ao abrigo da GNU General Public License v3.0 (GPL-3.0). Consulta [LICENSE](LICENSE) para o texto da licença e [NOTICE.md](NOTICE.md) para os avisos de terceiros.

## Isenção de responsabilidade

O AirCard Next não está afiliado à Apple. O AirCard Next também não está afiliado à anterior app AirCard, de Mak5er.

O AirCard Next altera o design de cartão apresentado no teu dispositivo; não altera a conta do teu cartão nem a forma como os pagamentos funcionam. Modificar ficheiros do sistema acarreta riscos: **faz primeiro uma cópia de segurança do teu dispositivo e avança por tua conta e risco.** Algumas alterações podem exigir forçar o fecho da app, fazer um respring ou reiniciar o dispositivo.

Este software é fornecido tal como está, sem qualquer garantia, nos termos da GPL-3.0.
