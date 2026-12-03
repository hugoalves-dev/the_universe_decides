# Dice Roll Completion Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement the tasks below. Steps use checkbox syntax.

**Goal:** Corrigir a validação de dados e garantir a apresentação dos resultados quando a animação demora ou falha.

**Architecture:** O Flutter mantém os resultados completos e decide a conclusão uma única vez pelo ID. A ponte confirma o quadro renderizado e o renderizador é reiniciado quando deixa de responder.

**Tech Stack:** Flutter, Riverpod, Dart, JavaScript, WebView e iframe.

**Spec:** `docs/superpowers/specs/2026-12-03-dice-roll-completion-design.md`.

## Restrições globais

- Botão após 3 segundos, finalização da ponte aos 10 segundos e limite Flutter aos 12 segundos.
- Preservar resultados completos, detalhes, histórico e representação reduzida acima de 10 resultados.
- Aplicar acessibilidade, redução de movimento, localização e suporte Android e web.
- Atualizar a versão semântica e substituir as notas localizadas conforme as regras do repositório.

## Pontos de revisão

- Solicitação antiga conclui após uma nova ter começado e deve ser ignorada.
- Envio JavaScript nunca retorna e o prazo Flutter ainda precisa vencer.
- Renderizador falha antes de ficar pronto e o resultado deve continuar disponível.
- Troca de tela cancela temporizadores e callbacks sem alterar outra rolagem.
- Física é encerrada com dados no ar e deve produzir uma pose visível utilizável.

### Tarefa 1: Validar notação e resultados

**Arquivos:** `lib/dice/dice_roll_request.dart`, `lib/controllers/dice_roll_controller.dart`, `assets/dice/bridge.js`, `test/dice/dice_roll_request_test.dart`, `test/controllers/dice_roll_controller_test.dart` e testes JavaScript da ponte.

- [ ] Criar testes para `d10`, `d100`, `99d20+99d100`, `100d10+100d20`, zero, sufixo residual, tipo inválido e valor fora do intervalo. Verificar 198 valores completos e uma amostra na serialização.
- [ ] Executar os testes e confirmar que os casos com d100 falham.
- [ ] Corrigir o reconhecimento dos termos completos em Dart e JavaScript e distinguir erro de validação do erro de obtenção no controlador.
- [ ] Executar `flutter test test/dice/dice_roll_request_test.dart test/controllers/dice_roll_controller_test.dart` e o teste JavaScript da ponte. Confirmar aprovação.

### Tarefa 2: Conclusão e recuperação da ponte

**Arquivos:** `assets/dice/bridge.js`, `assets/dice/dice.js`, `lib/dice/dice_web_view.dart`, `lib/dice/dice_renderer_native.dart`, `lib/dice/dice_renderer_web.dart`, `test/dice/dice_web_view_test.dart` e testes JavaScript da ponte.

- [ ] Criar testes para conclusão natural, limite de 10 segundos, finalização repetida, ID antigo, dado ainda no ar e limpeza antes de emitir confirmação.
- [ ] Criar testes do controlador da WebView para ponte indisponível, chamada pendente, erro, mensagem atrasada e recuperação seguida de nova rolagem.
- [ ] Executar os testes e confirmar as falhas atuais.
- [ ] Fazer a ponte finalizar uma única vez e renderizar uma pose estável visível. Identificar eventos e pedidos pelo ID.
- [ ] Expor ao Flutter falhas e reinicialização do renderizador nas duas plataformas. Invalidar a sessão anterior para impedir callbacks antigos.
- [ ] Executar `flutter test test/dice/dice_web_view_test.dart test/dice/dice_bridge_message_test.dart` e os testes JavaScript. Confirmar aprovação.

### Tarefa 3: Botão e conclusão no Flutter

**Arquivos:** `lib/screens/dice_roll_screen.dart`, `lib/controllers/dice_roll_controller.dart`, arquivos `lib/l10n/app_*.arb`, `test/dice_roll_screen_test.dart` e `test/controllers/dice_roll_controller_test.dart`.

- [ ] Criar testes com relógio controlado para conclusão antes de 3 segundos, botão aos 3 segundos, toque repetido, limite aos 12 segundos mesmo com envio pendente, falha imediata, saída da tela e callback antigo. Conferir total, detalhes, nova rolagem e histórico gravado uma vez.
- [ ] Criar testes de semântica, foco e redução de movimento para o botão localizado.
- [ ] Executar os testes e confirmar as falhas atuais.
- [ ] Iniciar os temporizadores antes do envio, concluir pelo ID com os valores completos e recuperar o renderizador quando necessário. Fazer o botão deslizar no canto inferior direito da arena e concluir imediatamente ao ser acionado.
- [ ] Executar `flutter test test/dice_roll_screen_test.dart test/controllers/dice_roll_controller_test.dart` e confirmar aprovação.

### Tarefa 4: Versão e validação final

**Arquivos:** `pubspec.yaml`, `CHANGELOG.xml` e arquivos de teste envolvidos.

- [ ] Incrementar a versão conforme a maior mudança aplicável, preservando o build number. Substituir as notas em todos os idiomas exigidos após consultar `.claude/CLAUDE.md` na versão atual.
- [ ] Executar os testes direcionados das tarefas anteriores, `flutter analyze` e o teste de compilação web existente. Registrar os resultados e investigar falhas.
- [ ] No emulador Android API 35 sem rede, verificar `99d20+99d100`, `15d4+15d6`, pular e iniciar outra rolagem. Usar uma simulação controlada para física que não termina e ponte silenciosa. Conferir quadro final, total, detalhes e histórico.
- [ ] Verificar o fluxo equivalente no navegador, incluindo redução de movimento. Registrar eventuais limitações de ambiente.
- [ ] Revisar o diff e os critérios da spec. Confirmar que a versão, notas, testes e plataformas estão cobertos.

## Resultado da execução

- Testes direcionados Flutter passaram, incluindo notação, timeout, botão de pular, renderizador ainda não pronto e recuperação seguida de nova solicitação.
- Testes JavaScript da ponte e da física passaram.
- flutter analyze passou.
- APK fdroid debug e build Web release passaram.
- E2E Android API 35 sem rede: 99d20+99d100 exibiu todos os resultados, botão Skip animation e total final. Uma segunda rolagem iniciou após o pulo.
- Suíte completa: 287 testes executados. Seis testes em test/_capture_test.dart falharam por diferenças de golden ou timeout de pumpAndSettle. Os artefatos temporários em test/failures/ foram restaurados.
- O build web release foi servido localmente e carregou no Chrome headless, incluindo o elemento flutter-view. A execução dos testes Flutter em Chrome ficou pendente durante a inicialização do runner e foi interrompida. A interação Dice/Skip com redução de movimento no navegador não foi validada.
