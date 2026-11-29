/*/{Protheus.doc} jarvis.prw
Chat de texto com o Jarvis (app de `advplc serve --apps`): conversa
multi-turno contra um llama-server OpenAI-compatible.
HTTP via PoApp:Spawn + curl (assíncrono, não trava a janela — mesmo
padrão do painel.prw com nmcli); a resposta JSON é lida com
JsonObject:fromJson. No init, GET /health; se falhar, tenta subir o
llama-server via `systemd-run --user` e retenta uma vez.

Histórico em PoTable (o advplc empacotado, v4.8.5, ainda não tem
PoRichText — onda 3a.3 chegou na v4.9.0). Mensagens são texto puro,
sem HTML.

Configuração em ~/.config/advos/jarvis.conf (chave=valor por linha):
  modelo=/var/lib/jarvis/lfm3-omni-2b.gguf   (default)
  porta=8080                                (default)
  url=http://127.0.0.1:8080/v1/chat/completions  (opcional; derivada de porta)
  health=http://127.0.0.1:8080/health            (opcional; derivada de porta)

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
	Local oApp := PoApp():New("Jarvis")
	Local oPg  := PoPage():New(oApp, "Jarvis")
	Local oTab := PoTable():New(oPg)
	Local oMsg := PoTextarea():New(oPg, "Mensagem", "")
	Local oSt  := PoTag():New(oPg, "Verificando o modelo...", "info")
	Local oEnv := PoButton():New(oPg, "Enviar")
	Local oLmp := PoButton():New(oPg, "Limpar")
	Local aJar := {{}, Configura(), .F.} as Array
	Local aTim := {0} as Array

	oTab:SetColumns({{"quem", "Quem"}, {"texto", "Mensagem"}})
	oEnv:Set("icon", "an an-paper-plane-right")
	oLmp:Set("kind", "tertiary")
	oEnv:OnClick({|| Enviar(oApp, oTab, oMsg, oSt, oEnv, aJar)})
	oLmp:OnClick({|| Limpa(oTab, oMsg, aJar)})
	// aJar: [1]=aMsgs {role,content}, [2]=config, [3]=request em andamento
	aAdd(aJar[1], {"system", "Você é Jarvis, o assistente do AdvOS. Responda em português, de forma curta e direta."})
	aTim[1] := oApp:SetTimer(300, {|| oApp:KillTimer(aTim[1]), VerSaude(oApp, oSt, aJar, 1)})
	oApp:Activate()
Return

/*/{Protheus.doc} Configura
Lê ~/.config/advos/jarvis.conf (chave=valor por linha) sobre os defaults.
@type function
@author Peder Munksgaard
@since 29/11/2026
@return array, {modelo, porta, urlChat, urlHealth}
/*/
Static Function Configura()
	Local aConf := {"/var/lib/jarvis/lfm3-omni-2b.gguf", "8080", "", ""} as Array
	Local cArq  := GetEnv("HOME") + "/.config/advos/jarvis.conf" as Character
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
			EndIf
		Next nI
	EndIf
	If Empty(aConf[3])
		aConf[3] := "http://127.0.0.1:" + aConf[2] + "/v1/chat/completions"
	EndIf
	If Empty(aConf[4])
		aConf[4] := "http://127.0.0.1:" + aConf[2] + "/health"
	EndIf
Return aConf

/*/{Protheus.doc} VerSaude
GET /health do llama-server via curl em segundo plano.
@type function
@author Peder Munksgaard
@since 29/11/2026
@param nTent, numeric, 1=verificação inicial, 2=retentativa após subir
/*/
Static Function VerSaude(oApp, oSt, aJar, nTent)
	Local aConf := aJar[2] as Array

	oApp:Spawn("curl", {"-sf", "-m", "5", aConf[4]}, {|c| .T.}, ;
		{|n| SaudeFim(oApp, oSt, aJar, nTent, n)})
Return

/*/{Protheus.doc} SaudeFim
Resultado do health check: ok marca o status; falha na 1ª tentativa sobe
o llama-server com systemd-run; na 2ª avisa para iniciar manualmente.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function SaudeFim(oApp, oSt, aJar, nTent, nRc)
	Local aConf := aJar[2] as Array

	If nRc == 0
		oSt:SetValue("Jarvis pronto — llama-server no ar")
		oSt:Set("type", "success")
		Return
	EndIf
	If nTent == 1
		oSt:SetValue("Subindo o llama-server...")
		oSt:Set("type", "warning")
		oApp:Spawn("systemd-run", {"--user", "--unit=jarvis-llm", "--collect", ;
			"llama-server", "-m", aConf[1], "--port", aConf[2], ;
			"-c", "8192", "--reasoning", "off"}, {|c| .T.}, ;
			{|n| ServidorSubiu(oApp, oSt, aJar, n)})
		Return
	EndIf
	oSt:SetValue("llama-server fora do ar — veja ~/.config/advos/jarvis.conf")
	oSt:Set("type", "danger")
	oApp:Notify("Inicie o llama-server manualmente", "error")
Return

/*/{Protheus.doc} ServidorSubiu
systemd-run aceitou a unit: agenda UMA retentativa de health (o servidor
precisa de alguns segundos para carregar o modelo).
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function ServidorSubiu(oApp, oSt, aJar, nRc)
	Local aT := {0} as Array

	If nRc != 0
		oSt:SetValue("Não consegui iniciar o llama-server")
		oSt:Set("type", "danger")
		oApp:Notify("Inicie o llama-server manualmente", "error")
		Return
	EndIf
	oSt:SetValue("Carregando o modelo...")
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

	If aJar[3] .Or. Empty(cTexto)
		Return
	EndIf
	aJar[3] := .T.
	oMsg:SetValue("")
	aAdd(aJar[1], {"user", cTexto})
	Mostrar(oTab, aJar[1])
	oSt:SetValue("Jarvis está pensando...")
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
	// fromJson devolve NIL no sucesso e texto do erro na falha (semântica)
	If nRc == 0 .And. ValType(cErro) != "C"
		cResp := cValToChar(jResp["choices"][1]["message"]["content"]) as Character
	EndIf
	If Empty(AllTrim(cResp))
		cResp := "Não consegui responder — verifique se o llama-server está no ar."
		oSt:SetValue("llama-server fora do ar ou resposta inválida")
		oSt:Set("type", "danger")
	Else
		oSt:SetValue("Jarvis pronto")
		oSt:Set("type", "success")
	EndIf
	aAdd(aJar[1], {"assistant", cResp})
	Mostrar(oTab, aJar[1])
Return

/*/{Protheus.doc} Limpa
Zera a conversa (mantém o system prompt).
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function Limpa(oTab, oMsg, aJar)
	aJar[1] := {{"system", "Você é Jarvis, o assistente do AdvOS. Responda em português, de forma curta e direta."}}
	Mostrar(oTab, aJar[1])
	oMsg:SetValue("")
Return

/*/{Protheus.doc} Mostrar
Reconstrói as linhas da tabela a partir de aMsgs (o system prompt não
aparece; "user" vira "Você", "assistant" vira "Jarvis").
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
			cQuem := "Jarvis"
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
