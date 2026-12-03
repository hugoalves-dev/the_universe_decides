# Validação e conclusão da rolagem de dados

## Contexto

A [issue #108](https://github.com/hugoalves-dev/the_universe_decides/issues/108) descreve duas falhas no app 2.13.0. O APK publicado, build 100263, reproduziu a primeira sem rede no Android API 35 com `99d20+99d100`, como na captura da issue. A combinação `100d10+100d20` descrita no texto concluiu normalmente.

- Em Dart, a expressão regular reconhece o prefixo `d10` dentro de `d100`. A validação rejeita o termo e o controlador exibe a mensagem genérica de falha ao obter valores. A expressão regular da ponte JavaScript tem o mesmo problema.
- Aos 10 segundos, a ponte chama `finish_roll()` e descarta a solicitação sem emitir `rollCompleted`. Aos 12 segundos, o Flutter sinaliza timeout e oculta os resultados já calculados. Um teste isolado confirmou esse caminho. A configuração `15d4+15d6` concluiu nas três tentativas no emulador, e o gatilho no aparelho do autor segue indeterminado.

## Objetivo e escopo

Aceitar os tipos de dado já oferecidos pela interface e garantir que uma rolagem com valores válidos seja revelada mesmo quando a animação demora ou o renderizador fica indisponível. A configuração de seleção múltipla sugerida na issue fica fora do escopo. A rolagem continua usando a geração de resultados, o formato de detalhes e o histórico existentes.

## Abordagens consideradas

- **Encerrar imediatamente e exibir o resultado.** Reaproveita a finalização existente da física. O Flutter consegue revelar os valores em qualquer condição da ponte. A pose forçada pode diferir da pose que a simulação alcançaria naturalmente. Esta é a abordagem escolhida.
- **Acelerar a simulação por um intervalo curto.** Pode preservar a pose natural, com custo adicional de processamento e latência. Ainda exige uma saída para uma simulação que nunca estabiliza.

## Validação da notação

Em Dart e JavaScript, validar cada termo inteiro e preservar a ordem de tipos e de valores. Aceitar `d4`, `d6`, `d8`, `d10`, `d12`, `d20` e `d100`, mantendo as regras atuais de quantidade, cardinalidade e intervalo de cada grupo. Texto residual, tipo inválido, zero dados e valores fora do intervalo continuam inválidos. O Flutter deve distinguir falhas de validação das falhas de obtenção de valores.

Os resultados completos permanecem no Flutter. Acima de 10 resultados, preservar a representação reduzida existente no renderizador. Por exemplo, `99d20+99d100` mantém os 198 valores no total, nos detalhes e no histórico, mesmo quando a arena representa só um dado.

## Botão e conclusão

O botão localizado **Pular animação** aparece após 3 segundos de animação pendente, contados quando o Flutter despacha uma rolagem com valores válidos. Usar o canto inferior direito da arena, acima da navegação e dentro da área segura. O botão entra deslizando para cima e sai deslizando para baixo. Com redução de movimento habilitada, mudar a visibilidade sem deslocamento. Oferecer foco e rótulo acessível enquanto o botão estiver disponível. O limite de 3 segundos é o valor inicial de UX.

| Situação | Comportamento |
| --- | --- |
| A física estabiliza | Renderizar a pose natural e confirmar a conclusão pelo ID da rolagem. |
| A pessoa toca em **Pular animação** | Revelar imediatamente os valores do Flutter e enviar um pedido de finalização para a ponte sem aguardar resposta. Se a ponte responder, interromper a física e renderizar uma pose estável com as faces sorteadas. |
| A física segue ativa aos 10 segundos | A ponte força o quadro final e emite `rollCompleted` para a rolagem ativa. |
| A ponte falha, está indisponível ou fica silenciosa | O Flutter revela os resultados válidos. Falha conhecida conclui imediatamente. Silêncio tem limite de 12 segundos desde o despacho, inclusive se a chamada JavaScript ficar pendente. |

Na finalização forçada, reaproveitar `finish_roll()` para parar a simulação e ajustar as faces. Garantir que os dados visíveis fiquem em uma pose utilizável no plano da arena, mesmo se ainda estavam no ar. Uma confirmação de finalização indica que o quadro foi renderizado. Se a ponte não conseguir entregar esse quadro, a interface Flutter exibe o total e os detalhes com a arena parada ou oculta conforme o estado do renderizador.

## Contrato e recuperação

- O ID identifica o pedido no Flutter e na ponte. A primeira conclusão válida libera os controles e registra o histórico uma vez usando os valores completos do Flutter.
- O temporizador do Flutter deve começar antes de aguardar o envio JavaScript. Conclusão natural, toque, falha e limite de tempo disputam a mesma conclusão. Mensagens atrasadas, cliques repetidos e callbacks de IDs antigos são ignorados. O botão e os temporizadores são limpos ao concluir ou sair da tela.
- O encerramento JavaScript deve limpar o estado e o temporizador da solicitação ativa antes de emitir a confirmação. O pedido de finalizar é idempotente e limitado ao ID recebido.
- Quando a ponte deixa de responder, a próxima rolagem precisa continuar funcional. Invalidar a sessão antiga e recuperar o renderizador para as próximas animações. Enquanto ele estiver indisponível, revelar os resultados pelo Flutter. Um callback antigo não pode alterar o resultado atual.
- Usar o mesmo contrato na WebView nativa e no iframe web. Manter as importações específicas de plataforma atrás dos limites já existentes.

## Verificação da implementação

- Cobrir `d10`, `d100`, `99d20+99d100`, `100d10+100d20` e casos inválidos nos testes existentes de solicitação Flutter e ponte JavaScript. Conferir que os valores completos permanecem disponíveis quando a animação recebe uma amostra.
- Testar conclusão natural antes de 3 segundos, aparecimento do botão em rolagem lenta, toque repetido, confirmação atrasada e ausência de resposta da ponte. Verificar que cada caso libera uma nova rolagem, revela o total correto e grava uma única entrada no histórico.
- Rodar no Android API 35 sem rede com `99d20+99d100` e `15d4+15d6`. Forçar uma animação que não estabiliza e uma ponte silenciosa de forma controlada. Verificar o quadro final quando o renderizador responde, a saída pelo Flutter quando ele falha e a rolagem seguinte. Conferir o fluxo equivalente no navegador e o comportamento com redução de movimento.
- Na implementação, aplicar o versionamento semântico e as notas localizadas do repositório. Esta alteração contém apenas documentação.
