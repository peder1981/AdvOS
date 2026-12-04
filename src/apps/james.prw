/*/{Protheus.doc} james.prw
Chat de texto com o James (app de `advplc serve --apps`): conversa
multi-turno contra um llama-server OpenAI-compatible.
HTTP via PoApp:Spawn + curl (assíncrono, não trava a janela — mesmo
padrão do painel.prw com nmcli); a resposta JSON é lida com
JsonObject:fromJson. No init, GET /health; se falhar, tenta subir o
llama-server via `systemd-run --user` e retenta uma vez.

Voz (push-to-talk): o botão "Falar" grava mic_seg segundos com
`arecord -d` (16kHz mono WAV — duração fixa porque a imagem AdvOS não
tem procps/pkill para parar o processo), envia ao
/v1/audio/transcriptions e injeta a transcrição como mensagem do
usuário. Se voz=sim, cada resposta do James vira áudio via POST /tts
e é tocada com `aplay` (/tmp/james_out.wav).

Histórico em PoTable (o advplc empacotado, v4.8.5, ainda não tem
PoRichText — onda 3a.3 chegou na v4.9.0). Mensagens são texto puro,
sem HTML.

Configuração em ~/.config/advos/james.conf (chave=valor por linha):
  modelo=/var/lib/james/lfm3-omni-2b.gguf   (default)
  porta=8080                                (default)
  url=http://127.0.0.1:8080/v1/chat/completions  (opcional; derivada de porta)
  health=http://127.0.0.1:8080/health            (opcional; derivada de porta)
  voz=sim                                   (nao/off/false desliga a fala)
  voz_nome=male                             (male|female)
  mic_seg=6                                 (segundos de gravação, 1-60)
  asr=http://127.0.0.1:8080/v1/audio/transcriptions  (opcional)
  tts=http://127.0.0.1:8080/tts                  (opcional)
  backend=llama|asm                 (default llama; asm = shim
                                     asmllm_server.py sobre asm-llm-lfm3)
  asm_text=/var/lib/james/text.asmbin      (backend=asm)
  asm_audio=/var/lib/james/audio.asmbin    (backend=asm)
  asm_codec=/var/lib/james/codec.asmbin    (backend=asm)
  asm_bin=/var/lib/james/asm-llm-lfm3      (default)
  asm_shim=/var/lib/james/asmllm_server.py (default)

Atenção: literais X-Polio não têm escape por '\' — o JSON sai montado com
aspas simples e Chr(92) para a barra.
@type file
@author Peder Munksgaard
@since 29/11/2026
/*/

/*/{Protheus.doc} Main
Monta a tela (histórico, entrada, status) e agenda a verificação do
modelo para logo após o Activate.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
User Function Main()
	Local oApp := PoApp():New("James")
	Local oPg  := PoPage():New(oApp, "James")
	Local oTab := PoTable():New(oPg)
	Local oMsg := PoTextarea():New(oPg, "Mensagem", "")
	Local oSt  := PoTag():New(oPg, "Verificando o modelo...", "info")
	Local oFal := PoButton():New(oPg, "Falar")
	Local oEnv := PoButton():New(oPg, "Enviar")
	Local oLmp := PoButton():New(oPg, "Limpar")
	Local aJar := {{}, Configura(), .F., .F., {0}, .F., 0} as Array
	Local aTim := {0} as Array

	oTab:SetColumns({{"quem", "Quem"}, {"texto", "Mensagem"}})
	oEnv:Set("icon", "an an-paper-plane-right")
	oFal:Set("icon", "an an-microphone")
	oLmp:Set("kind", "tertiary")
	oFal:OnClick({|| Falar(oApp, oTab, oMsg, oSt, oEnv, aJar)})
	oEnv:OnClick({|| Enviar(oApp, oTab, oMsg, oSt, oEnv, aJar)})
	oLmp:OnClick({|| Limpa(oApp, oTab, oMsg, aJar)})
	// aJar: [1]=aMsgs {role,content}, [2]=config, [3]=request em andamento,
	// [4]=gravando áudio, [5]={timer da contagem}, [6]=TTS em andamento,
	// [7]=segundos restantes da gravação
	aAdd(aJar[1], {"system", "Você é James, o mordomo digital do AdvOS. Responda sempre em português brasileiro, com fala formal, calma e cortês, como um mordomo."})
	aTim[1] := oApp:SetTimer(300, {|| oApp:KillTimer(aTim[1]), VerSaude(oApp, oSt, aJar, 1)})
	oApp:Activate()
Return

/*/{Protheus.doc} Configura
Lê ~/.config/advos/james.conf (chave=valor por linha) sobre os defaults.
@type function
@author Peder Munksgaard
@since 29/11/2026
@return array, {modelo, porta, urlChat, urlHealth, voz, vozNome, micSeg,
        urlAsr, urlTts}
/*/
Static Function Configura()
	Local aConf := {"/var/lib/james/lfm3-omni-2b.gguf", "8080", "", "", "sim", "male", "6", "", "", "llama", "", "", "", "", ""} as Array
	Local cArq  := GetEnv("HOME") + "/.config/advos/james.conf" as Character
	Local aLin  := {} as Array
	Local nI    := 0 as Numeric
	Local cL    := "" as Character
	Local cK    := "" as Character
	Local cV    := "" as Character
	Local nEq   := 0  as Numeric

	If File(cArq)
		aLin := StrTokArr(MemoRead(cArq), Chr(10)) as Array
		For nI := 1 To Len(aLin)
			cL := AllTrim(StrTran(aLin[nI], Chr(13), "")) as Character
			nEq := At("=", cL) as Numeric
			If Empty(cL) .Or. Left(cL, 1) == "#" .Or. nEq == 0
				Loop
			EndIf
			cK := AllTrim(Lower(Left(cL, nEq - 1))) as Character
			cV := AllTrim(SubStr(cL, nEq + 1)) as Character
			If cK == "modelo" .And. !Empty(cV)
				aConf[1] := cV
			ElseIf cK == "porta" .And. !Empty(cV)
				aConf[2] := cV
			ElseIf cK == "url" .And. !Empty(cV)
				aConf[3] := cV
			ElseIf cK == "health" .And. !Empty(cV)
				aConf[4] := cV
			ElseIf cK == "voz" .And. !Empty(cV)
				aConf[5] := Lower(cV)
			ElseIf cK == "voz_nome" .And. !Empty(cV)
				aConf[6] := cV
			ElseIf cK == "mic_seg" .And. !Empty(cV)
				aConf[7] := cV
			ElseIf cK == "asr" .And. !Empty(cV)
				aConf[8] := cV
			ElseIf cK == "tts" .And. !Empty(cV)
				aConf[9] := cV
			ElseIf cK == "backend" .And. !Empty(cV)
				aConf[10] := Lower(cV)
			ElseIf cK == "asm_text" .And. !Empty(cV)
				aConf[11] := cV
			ElseIf cK == "asm_audio" .And. !Empty(cV)
				aConf[12] := cV
			ElseIf cK == "asm_codec" .And. !Empty(cV)
				aConf[13] := cV
			ElseIf cK == "asm_bin" .And. !Empty(cV)
				aConf[14] := cV
			ElseIf cK == "asm_shim" .And. !Empty(cV)
				aConf[15] := cV
			EndIf
		Next nI
	EndIf
	If Empty(aConf[3])
		aConf[3] := "http://127.0.0.1:" + aConf[2] + "/v1/chat/completions"
	EndIf
	If Empty(aConf[4])
		aConf[4] := "http://127.0.0.1:" + aConf[2] + "/health"
	EndIf
	If Empty(aConf[8])
		aConf[8] := "http://127.0.0.1:" + aConf[2] + "/v1/audio/transcriptions"
	EndIf
	If Empty(aConf[9])
		aConf[9] := "http://127.0.0.1:" + aConf[2] + "/tts"
	EndIf
	If Empty(aConf[14])
		aConf[14] := "/var/lib/james/asm-llm-lfm3"
	EndIf
	If Empty(aConf[15])
		aConf[15] := "/var/lib/james/asmllm_server.py"
	EndIf
Return aConf

/*/{Protheus.doc} VerSaude
GET /health do llama-server via curl em segundo plano.
@type function
@author Peder Munksgaard
@since 29/11/2026
@param nTent, numeric, tentativa de health (1=inicial, 2-4=retries)
/*/
Static Function VerSaude(oApp, oSt, aJar, nTent)
	Local aConf := aJar[2] as Array

	oApp:Spawn("curl", {"-sf", "-m", "5", aConf[4]}, {|c| .T.}, ;
		{|n| SaudeFim(oApp, oSt, aJar, nTent, n)})
Return

/*/{Protheus.doc} SaudeFim
Resultado do health check: ok marca o status; falha na 1ª tentativa sobe
o llama-server com systemd-run; nas tentativas 2-4 reagenda com espera
crescente (15s, 30s) — a carga do modelo pode demorar; só na 5ª desiste.
@type function
@author Peder Munksgaard
@since 29/11/2026
@param nTent, numeric, tentativa atual (1=inicial)
@param nRc, numeric, exit code do curl
/*/
Static Function SaudeFim(oApp, oSt, aJar, nTent, nRc)
	Local aConf := aJar[2] as Array
	Local aT    := {0} as Array
	Local nEsp  := 0  as Numeric

	If nRc == 0
		oSt:SetValue("James pronto — servidor no ar")
		oSt:Set("type", "success")
		Return
	EndIf
	If nTent == 1
		If aConf[10] == "asm"
			oSt:SetValue("Subindo o asm-llm-lfm3 (backend asm)...")
			oSt:Set("type", "warning")
			oApp:Spawn("systemd-run", {"--user", "--unit=james-llm", "--collect", ;
				"python3", aConf[15], "--bin", aConf[14], ;
				"--text-model", aConf[11], "--audio-model", aConf[12], ;
				"--codec-model", aConf[13], "--port", aConf[2], ;
				"--threads", "4"}, {|c| .T.}, ;
				{|n| ServidorSubiu(oApp, oSt, aJar, n)})
		Else
			oSt:SetValue("Subindo o llama-server...")
			oSt:Set("type", "warning")
			oApp:Spawn("systemd-run", {"--user", "--unit=james-llm", "--collect", ;
				"llama-server", "-m", aConf[1], "--port", aConf[2], ;
				"-c", "8192", "--reasoning", "off"}, {|c| .T.}, ;
				{|n| ServidorSubiu(oApp, oSt, aJar, n)})
		EndIf
		Return
	EndIf
	If nTent < 4
		nEsp := 15
		If nTent == 3
			nEsp := 30
		EndIf
		oSt:SetValue("Tentando novamente em " + cValToChar(nEsp) + "s...")
		oSt:Set("type", "warning")
		aT[1] := oApp:SetTimer(nEsp * 1000, ;
			{|| oApp:KillTimer(aT[1]), VerSaude(oApp, oSt, aJar, nTent + 1)})
		Return
	EndIf
	oSt:SetValue("Servidor do James fora do ar — veja ~/.config/advos/james.conf")
	oSt:Set("type", "danger")
	oApp:Notify("Inicie o servidor do James manualmente", "error")
Return

/*/{Protheus.doc} ServidorSubiu
systemd-run terminou: agenda a 1ª retentativa de health em 6s. Mesmo com
rc != 0 (ex.: unit james-llm já existia de execução anterior) agenda a
retentativa — quem decide é o /health, não o systemd-run.
@type function
@author Peder Munksgaard
@since 29/11/2026
@param nRc, numeric, exit code do systemd-run
/*/
Static Function ServidorSubiu(oApp, oSt, aJar, nRc)
	Local aT := {0} as Array

	If nRc != 0
		oSt:SetValue("Não consegui iniciar — tentando conectar...")
		oSt:Set("type", "warning")
	Else
		oSt:SetValue("Carregando o modelo...")
	EndIf
	aT[1] := oApp:SetTimer(6000, {|| oApp:KillTimer(aT[1]), VerSaude(oApp, oSt, aJar, 2)})
Return

/*/{Protheus.doc} Enviar
Pega o texto, guarda o turno do usuário, dispara o POST /chat/completions.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function Enviar(oApp, oTab, oMsg, oSt, oBtn, aJar)
	Local cTexto := AllTrim(cValToChar(oMsg:GetValue())) as Character
	Local aOut   := {} as Array
	Local aConf  := aJar[2] as Array

	// aJar[4]: não enviar enquanto grava — o áudio pode virar a próxima
	// mensagem e dois requests dividiriam a flag aJar[3]
	If aJar[3] .Or. aJar[4] .Or. Empty(cTexto)
		Return
	EndIf
	aJar[3] := .T.
	oMsg:SetValue("")
	aAdd(aJar[1], {"user", cTexto})
	Mostrar(oTab, aJar[1])
	oSt:SetValue("James está pensando...")
	oSt:Set("type", "info")
	oBtn:SetDisabled(.T.)
	AparaHistorico(aJar[1])
	oApp:Spawn("curl", {"-s", "-m", "120", "-X", "POST", ;
		"-H", "Content-Type: application/json", "-d", JsonReq(aJar[1]), aConf[3]}, ;
		{|c| aAdd(aOut, c)}, {|n| Responde(oApp, oTab, oSt, oBtn, aJar, n, aOut)})
Return

/*/{Protheus.doc} Responde
Fim do curl do chat: extrai choices[0].message.content e fecha o turno.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function Responde(oApp, oTab, oSt, oBtn, aJar, nRc, aOut)
	Local cCorpo := Junta(aOut, Chr(10)) as Character
	Local jResp  := JsonObject():New()
	Local cErro  := jResp:fromJson(cCorpo)
	Local cResp  := "" as Character

	aJar[3] := .F.
	oBtn:SetDisabled(.F.)
	// fromJson devolve NIL no sucesso e texto do erro na falha (semântica do ERP de referência)
	If nRc == 0 .And. ValType(cErro) != "C"
		cResp := cValToChar(jResp["choices"][1]["message"]["content"]) as Character
	EndIf
	If Empty(AllTrim(cResp))
		cResp := "Não consegui responder — verifique se o llama-server está no ar."
		oSt:SetValue("llama-server fora do ar ou resposta inválida")
		oSt:Set("type", "danger")
	Else
		oSt:SetValue("James pronto")
		oSt:Set("type", "success")
	EndIf
	aAdd(aJar[1], {"assistant", cResp})
	Mostrar(oTab, aJar[1])
	If VozOn(aJar[2]) .And. !Empty(AllTrim(cResp))
		Fala(oApp, oSt, aJar, cResp)
	EndIf
Return

/*/{Protheus.doc} Falar
Botão "Falar": grava mic_seg segundos de áudio 16kHz mono em
/tmp/james_in.wav via arecord -d (duração fixa — sem pkill, que não
existe na imagem AdvOS) e mostra a contagem regressiva no status.
No fim da gravação, GravouFim dispara a transcrição.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function Falar(oApp, oTab, oMsg, oSt, oEnv, aJar)
	Local aConf := aJar[2] as Array
	Local nSeg  := Int(Val(aConf[7])) as Numeric

	If nSeg < 1 .Or. nSeg > 60
		nSeg := 6
	EndIf
	If aJar[4]
		oApp:Notify("Já estou ouvindo — fale agora", "info")
		Return
	EndIf
	// gravação durante um chat em andamento quebraria a flag aJar[3]
	// (a resposta velha limparia o estado do pedido novo)
	If aJar[3]
		oApp:Notify("Aguarde a resposta anterior", "warning")
		Return
	EndIf
	FErase("/tmp/james_in.wav")
	aJar[4] := .T.
	aJar[7] := nSeg
	oSt:SetValue("Ouvindo... fale agora")
	oSt:Set("type", "warning")
	oApp:Spawn("arecord", {"-f", "S16_LE", "-r", "16000", "-c", "1", ;
		"-d", cValToChar(nSeg), "/tmp/james_in.wav"}, ;
		{|c| .T.}, {|n| GravouFim(oApp, oTab, oMsg, oSt, oEnv, aJar)})
	aJar[5][1] := oApp:SetTimer(1000, {|| ContaOuvindo(oApp, oSt, aJar)})
Return

/*/{Protheus.doc} ContaOuvindo
Timer de 1s durante a gravação: decrementa aJar[7] e atualiza o status.
Para quando aJar[4] cai (arecord já saiu) ou zera a contagem.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function ContaOuvindo(oApp, oSt, aJar)
	If !aJar[4]
		If aJar[5][1] != 0
			oApp:KillTimer(aJar[5][1])
			aJar[5][1] := 0
		EndIf
		Return
	EndIf
	aJar[7] -= 1
	If aJar[7] <= 0
		oApp:KillTimer(aJar[5][1])
		aJar[5][1] := 0
		Return
	EndIf
	oSt:SetValue("Ouvindo... " + cValToChar(aJar[7]) + "s")
Return

/*/{Protheus.doc} GravouFim
Fim do arecord: confere se o WAV existe e dispara o POST
/v1/audio/transcriptions (multipart). O rc do arecord não importa —
só a existência do arquivo (arecord sai com erro se não houver mic).
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function GravouFim(oApp, oTab, oMsg, oSt, oEnv, aJar)
	Local aConf := aJar[2] as Array
	Local aOut  := {} as Array
	Local cWav  := "/tmp/james_in.wav" as Character

	If aJar[5][1] != 0
		oApp:KillTimer(aJar[5][1])
		aJar[5][1] := 0
	EndIf
	aJar[4] := .F.
	// defensivo: com os guards de Falar/Enviar não deveria acontecer,
	// mas um chat em voo não pode dividir aJar[3] com a transcrição
	If aJar[3]
		oApp:Notify("Áudio descartado — resposta a caminho", "warning")
		Return
	EndIf
	If !File(cWav)
		oSt:SetValue("Microfone indisponível — verifique a captura de áudio")
		oSt:Set("type", "danger")
		oApp:Notify("Não consegui gravar áudio", "error")
		Return
	EndIf
	aJar[3] := .T.
	oSt:SetValue("Transcrevendo...")
	oSt:Set("type", "info")
	oApp:Spawn("curl", {"-s", "-m", "120", "-X", "POST", ;
		"-F", "file=@" + cWav, "-F", "model=x", "-F", "language=pt", aConf[8]}, ;
		{|c| aAdd(aOut, c)}, {|n| TranscreveFim(oApp, oTab, oMsg, oSt, oEnv, aJar, n, aOut)})
Return

/*/{Protheus.doc} TranscreveFim
Fim do curl de ASR: extrai "text" do JSON
({"type":"transcript.text.done","text":"..."} — formato real do
llama-server, verificado) e injeta como se o usuário tivesse digitado,
reusando o Enviar. Em falha, avisa sem quebrar o chat.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function TranscreveFim(oApp, oTab, oMsg, oSt, oEnv, aJar, nRc, aOut)
	Local cCorpo := Junta(aOut, Chr(10)) as Character
	Local jResp  := JsonObject():New()
	Local cErro  := jResp:fromJson(cCorpo)
	Local cTxt   := "" as Character

	aJar[3] := .F.
	If nRc == 0 .And. ValType(cErro) != "C" .And. ValType(jResp["text"]) == "C"
		cTxt := AllTrim(jResp["text"]) as Character
	EndIf
	If Empty(cTxt)
		oSt:SetValue("Não entendi o áudio — tente de novo")
		oSt:Set("type", "warning")
		oApp:Notify("Não entendi o áudio", "warning")
		Return
	EndIf
	oMsg:SetValue(cTxt)
	Enviar(oApp, oTab, oMsg, oSt, oEnv, aJar)
Return

/*/{Protheus.doc} Fala
Dispara o POST /tts com a resposta do James e, no fim do curl,
toca /tmp/james_out.wav com aplay. Silencioso em erro — voz é
comodidade, nunca deve quebrar o chat.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function Fala(oApp, oSt, aJar, cTxt)
	Local aConf  := aJar[2] as Array
	Local aOut   := {} as Array
	Local cVoz   := VozNome(aConf)

	If Len(cTxt) > 1500
		cTxt := SubStr(cTxt, 1, 1500)
		// volta até fronteira de char: bytes UTF-8 >=128 no fim indicam
		// sequência multibyte cortada (ou char acentuado inteiro — tanto
		// faz, truncate já perdeu precisão)
		While Len(cTxt) > 0 .And. Asc(SubStr(cTxt, Len(cTxt), 1)) >= 128
			cTxt := SubStr(cTxt, 1, Len(cTxt) - 1)
		EndDo
	EndIf
	If aJar[6]
		Return
	EndIf
	aJar[6] := .T.
	FErase("/tmp/james_out.wav")
	oSt:SetValue("James está falando...")
	oSt:Set("type", "info")
	oApp:Spawn("curl", {"-sf", "-m", "180", "-X", "POST", ;
		"-H", "Content-Type: application/json", "-d", JsonTts(cTxt, cVoz), ;
		"-o", "/tmp/james_out.wav", aConf[9]}, ;
		{|c| aAdd(aOut, c)}, {|n| TtsFim(oApp, oSt, aJar, n)})
Return

/*/{Protheus.doc} TtsFim
Fim do curl de TTS: rc 0 toca o WAV com aplay; qualquer falha só
restaura o status (a resposta já está no histórico).
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function TtsFim(oApp, oSt, aJar, nRc)
	aJar[6] := .F.
	If nRc == 0
		oApp:Spawn("aplay", {"/tmp/james_out.wav"}, {|c| .T.}, {|n| .T.})
	EndIf
	// não pisa no status de um chat ou gravação que começou durante o TTS
	If !aJar[3] .And. !aJar[4]
		oSt:SetValue("James pronto")
		oSt:Set("type", "success")
	EndIf
Return

/*/{Protheus.doc} VozOn
Voz ligada? voz=nao/off/false/0 desliga; qualquer outro valor (default
sim) mantém ligada.
@type function
@author Peder Munksgaard
@since 29/11/2026
@return logical
/*/
Static Function VozOn(aConf)
	Local cV := Lower(AllTrim(cValToChar(aConf[5]))) as Character

	If cV == "nao" .Or. cV == "não" .Or. cV == "off" .Or. cV == "false" .Or. ;
		cV == "0" .Or. cV == "n"
		Return .F.
	EndIf
Return .T.

/*/{Protheus.doc} VozNome
Normaliza voz_nome para female|male (o servidor só aceita essas duas;
"female" contém "male" como substring, então testa female primeiro).
@type function
@author Peder Munksgaard
@since 29/11/2026
@return character, "male" ou "female"
/*/
Static Function VozNome(aConf)
	Local cV := Lower(AllTrim(cValToChar(aConf[6]))) as Character

	If At("female", cV) > 0 .Or. At("fem", cV) > 0
		Return "female"
	EndIf
	If At("male", cV) > 0 .Or. At("masc", cV) > 0
		Return "male"
	EndIf
Return "male"

/*/{Protheus.doc} JsonTts
Monta o corpo do POST /tts: {"input":"...","voice":"...","lang":"pt"}.
@type function
@author Peder Munksgaard
@since 29/11/2026
@return character, JSON do request
/*/
Static Function JsonTts(cTxt, cVoz)
Return '{"input":"' + EscapeJson(cTxt) + '","voice":"' + cVoz + '","lang":"pt"}'

/*/{Protheus.doc} Limpa
Zera a conversa (mantém o system prompt). Recusa com aviso se houver
request, gravação ou TTS em andamento — a resposta atrasada entraria
no histórico recém-limpo.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function Limpa(oApp, oTab, oMsg, aJar)
	If aJar[3] .Or. aJar[4] .Or. aJar[6]
		oApp:Notify("Aguarde a operação em andamento", "warning")
		Return
	EndIf
	aJar[1] := {{"system", "Você é James, o mordomo digital do AdvOS. Responda sempre em português brasileiro, com fala formal, calma e cortês, como um mordomo."}}
	Mostrar(oTab, aJar[1])
	oMsg:SetValue("")
Return

/*/{Protheus.doc} Mostrar
Reconstrói as linhas da tabela a partir de aMsgs (o system prompt não
aparece; "user" vira "Você", "assistant" vira "James").
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function Mostrar(oTab, aMsgs)
	Local aLin := {} as Array
	Local aMsg := {} as Array
	Local cQuem := "" as Character
	Local nI   := 0  as Numeric

	For nI := 2 To Len(aMsgs)
		aMsg := aMsgs[nI] as Array
		If aMsg[1] == "user"
			cQuem := "Você"
		Else
			cQuem := "James"
		EndIf
		aAdd(aLin, {cQuem, aMsg[2]})
	Next nI
	oTab:SetItems(aLin)
Return

/*/{Protheus.doc} JsonReq
Monta o corpo OpenAI-compatible: messages + max_tokens + temperature.
O chat template é aplicado pelo servidor — vai role/content direto.
Sem json_stringify no advplc v4.8.5: a montagem é por concatenação com
EscapeJson (literais com ' porque " dentro de "..." não é escapável).
@type function
@author Peder Munksgaard
@since 29/11/2026
@return character, JSON do request
/*/
Static Function JsonReq(aMsgs)
	Local cRet := '{"messages":[' as Character
	Local nI   := 0  as Numeric
	Local aMsg := {} as Array

	For nI := 1 To Len(aMsgs)
		aMsg := aMsgs[nI] as Array
		If nI > 1
			cRet += ","
		EndIf
		cRet += '{"role":"' + aMsg[1] + '","content":"' + EscapeJson(aMsg[2]) + '"}'
	Next nI
	cRet += '],"max_tokens":512,"temperature":0.7}'
Return cRet

/*/{Protheus.doc} AparaHistorico
Limita a conversa ao system prompt + últimos 20 turnos (o servidor sobe
com -c 8192; histórico longo estoura o contexto).
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function AparaHistorico(aMsgs)
	While Len(aMsgs) > 21
		aDel(aMsgs, 2)
	EndDo
Return

/*/{Protheus.doc} EscapeJson
Escapa uma string para dentro de um literal JSON (barra, aspa e
controles). cBs = Chr(92): literais X-Polio não têm escape por '\'.
@type function
@author Peder Munksgaard
@since 29/11/2026
@param cTxt, character, texto cru
@return character, texto escapado
/*/
Static Function EscapeJson(cTxt)
	Local cBs  := Chr(92) as Character
	Local cRet := "" as Character
	Local cCh  := "" as Character
	Local nI   := 0  as Numeric
	Local nC   := 0  as Numeric

	For nI := 1 To Len(cTxt)
		cCh := SubStr(cTxt, nI, 1) as Character
		nC  := Asc(cCh) as Numeric
		If cCh == cBs
			cRet += cBs + cBs
		ElseIf cCh == '"'
			cRet += cBs + '"'
		ElseIf cCh == Chr(10)
			cRet += cBs + "n"
		ElseIf cCh == Chr(13)
			cRet += cBs + "r"
		ElseIf cCh == Chr(9)
			cRet += cBs + "t"
		ElseIf nC >= 32
			cRet += cCh
			// demais controles (<32) são descartados: JSON exige escape e
			// não aparecem em texto de chat
		EndIf
	Next nI
Return cRet

/*/{Protheus.doc} Junta
Concatena um array de strings com separador (cópia local de comum.prw —
apps de --apps são programas independentes, sem #include entre si).
@type function
@author Peder Munksgaard
@since 29/11/2026
@return character, texto
/*/
Static Function Junta(aItens, cSep)
	Local cRet := "" as Character
	Local nI   := 0  as Numeric

	For nI := 1 To Len(aItens)
		If nI > 1
			cRet += cSep
		EndIf
		cRet += cValToChar(aItens[nI])
	Next nI
Return cRet
