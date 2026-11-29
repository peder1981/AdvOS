#include "comum.prw"

/*/{Protheus.doc} painel.prw
Painel do AdvOS em componentes X-Polio (PoApp + PoMenu): início com atalhos,
Wi-Fi, Bluetooth, som, tela e teclado, informações do sistema e energia.
Roda como o usuário logado (`advplc serve painel.prw --port 8686`), numa
janela do Chromium (advos-abrir). Super+Espaço reabre o painel.
Operações demoradas (varredura, conexão) rodam com PoApp:Spawn, sem
congelar a janela.
@type file
@author Peder Munksgaard
@since 21/11/2026
/*/

/*/{Protheus.doc} Main
Monta o painel e entra no laço de eventos.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
User Function Main()
	Local oApp  := PoApp():New("AdvOS")
	Local oMenu := PoMenu():New(oApp)
	Local oIni  := PoPage():New(oApp, "Início")
	Local oWifi := PoPage():New(oApp, "Wi-Fi")
	Local oBt   := PoPage():New(oApp, "Bluetooth")
	Local oSom  := PoPage():New(oApp, "Som")
	Local oTela := PoPage():New(oApp, "Tela e teclado")
	Local oSob  := PoPage():New(oApp, "Sobre este computador")
	Local oEner := PoPage():New(oApp, "Energia")

	PgInicio(oApp, oIni, {oWifi, oBt, oSom, oTela, oEner})
	PgWiFi(oApp, oWifi)
	PgBluetooth(oApp, oBt)
	PgSom(oApp, oSom)
	PgTela(oApp, oTela)
	PgSobre(oSob)
	PgEnergia(oApp, oEner)

	oMenu:AddItem("Início", "an an-house", {|| oApp:Navigate(oIni)})
	oMenu:AddItem("Wi-Fi", "an an-wifi-high", {|| oApp:Navigate(oWifi)})
	oMenu:AddItem("Bluetooth", "an an-bluetooth", {|| oApp:Navigate(oBt)})
	oMenu:AddItem("Som", "an an-speaker-high", {|| oApp:Navigate(oSom)})
	oMenu:AddItem("Tela e teclado", "an an-sun", {|| oApp:Navigate(oTela)})
	oMenu:AddItem("Sobre", "an an-info", {|| oApp:Navigate(oSob)})
	oMenu:AddItem("Energia", "an an-power", {|| oApp:Navigate(oEner)})
	oApp:Activate()
Return

/*/{Protheus.doc} PgInicio
Tela inicial: estado do computador (rede, bateria, memória e hora,
atualizados a cada 15 s), cartões dos aplicativos e ajustes rápidos.
@type function
@author Peder Munksgaard
@since 21/11/2026
@param aPgs, array, {oWifi, oBt, oSom, oTela, oEner} para os ajustes rápidos
/*/
Static Function PgInicio(oApp, oPg, aPgs)
	Local aApps := {} as Array
	Local aAjs  := {} as Array
	Local oWRed := PoWidget():New(oPg, "Rede")
	Local oRede := PoInfo():New(oWRed, "Conectado em", "")
	Local oWBat := PoWidget():New(oPg, "Bateria")
	Local oBat  := PoProgress():New(oWBat, "")
	Local oWMem := PoWidget():New(oPg, "Memória em uso")
	Local oMem  := PoProgress():New(oWMem, "")
	Local oWHor := PoWidget():New(oPg, "Agora")
	Local oHora := PoInfo():New(oWHor, "", "")
	Local oW    := Nil
	Local oB    := Nil
	Local nI    := 0 as Numeric

	oWRed:SetCols(3)
	oWBat:SetCols(3)
	oWMem:SetCols(3)
	oWHor:SetCols(3)

	PoDivider():New(oPg, "Aplicativos")
	If File("/etc/advos/live")
		aAdd(aApps, {"Instalar o AdvOS", "Copia o sistema para este computador", "an an-download-simple", {|| Abre("http://localhost:8687")}})
	EndIf
	aAdd(aApps, {"Navegador", "Internet com o Chromium", "an an-globe", {|| Exec("swaymsg", {"exec", "chromium"})}})
	aAdd(aApps, {"Mini IDE AdvPL", "Editor com verificação e terminal", "an an-code", {|| Abre("http://localhost:8688/app/ide")}})
	aAdd(aApps, {"Monitor do sistema", "Memória, bateria e carga ao vivo", "an an-chart-line", {|| Abre("http://localhost:8688/app/monitor")}})
	aAdd(aApps, {"James", "Assistente de voz e texto (LFM3)", "an an-robot", {|| Abre("http://localhost:8688/app/james")}})
	aAdd(aApps, {"Jogos", "Tetris, Breakout, Gorila, Nibbles e Poker", "an an-puzzle-piece", {|| Abre("http://localhost:8688/app/jogos")}})
	aAdd(aApps, {"Terminal", "Linha de comando (foot)", "an an-terminal-window", {|| Exec("swaymsg", {"exec", "foot"})}})
	For nI := 1 To Len(aApps)
		oW := PoWidget():New(oPg, aApps[nI][1])
		oW:SetCols(3)
		PoInfo():New(oW, "", aApps[nI][2])
		oB := PoButton():New(oW, "Abrir", aApps[nI][4])
		oB:Set("icon", aApps[nI][3])
		oB:Set("kind", "primary")
	Next nI

	PoDivider():New(oPg, "Ajustes rápidos")
	aAjs := {{"Wi-Fi", "an an-wifi-high"}, {"Bluetooth", "an an-bluetooth"}, {"Som", "an an-speaker-high"}, ;
		{"Tela", "an an-sun"}, {"Energia", "an an-power"}}
	For nI := 1 To Len(aAjs)
		Atalho(oApp, oPg, aAjs[nI][1], aAjs[nI][2], aPgs[nI])
	Next nI

	Estado(oRede, oBat, oMem, oHora)
	oApp:SetTimer(15000, {|| Estado(oRede, oBat, oMem, oHora)})
Return

/*/{Protheus.doc} Atalho
Botão de ajuste rápido que leva a uma página do painel. Função própria para
o bloco capturar a página certa (não a variável do laço).
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function Atalho(oApp, oPai, cRot, cIcone, oDest)
	Local oB := PoButton():New(oPai, cRot, {|| oApp:Navigate(oDest)})

	oB:Set("icon", cIcone)
	oB:Set("kind", "tertiary")
	oB:SetCols(2)
Return

/*/{Protheus.doc} Estado
Atualiza rede, bateria, memória e hora da tela inicial.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function Estado(oRede, oBat, oMem, oHora)
	Local cRede := RedeAtual() as Character
	Local cBat  := Bateria() as Character
	Local cCap  := AllTrim(MemoRead("/sys/class/power_supply/BAT0/capacity")) as Character
	Local cMeminf := MemoRead("/proc/meminfo") as Character
	Local nTot  := KbMem(cMeminf, "MemTotal:") as Numeric
	Local nLivr := KbMem(cMeminf, "MemAvailable:") as Numeric

	If Empty(cRede)
		cRede := "sem rede"
	EndIf
	oRede:SetValue(cRede)
	If Empty(cBat)
		oBat:Set("text", "sem bateria")
	Else
		oBat:Set("text", StrTran(cBat, "Bateria ", ""))
		oBat:SetValue(Val(cCap))
	EndIf
	If nTot > 0
		oMem:SetValue(Round((nTot - nLivr) * 100 / nTot, 0))
		oMem:Set("text", AllTrim(Transform((nTot - nLivr) / 1048576, "@E 999.9")) + " de " + AllTrim(Transform(nTot / 1048576, "@E 999.9")) + " GB")
	EndIf
	oHora:SetValue(DToC(Date()) + "  " + Left(Time(), 5))
Return

/*/{Protheus.doc} KbMem
Valor em kB de uma chave do /proc/meminfo.
@type function
@author Peder Munksgaard
@since 21/11/2026
@return numeric, valor
/*/
Static Function KbMem(cMem, cChave)
	Local nPos := At(cChave, cMem) as Numeric

	If nPos == 0
		Return 0
	EndIf
Return Val(AllTrim(SubStr(cMem, nPos + Len(cChave), 20)))

/*/{Protheus.doc} Abre
Abre uma tela X-Polio noutra janela, sem bloquear o painel.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function Abre(cUrl)
	Exec("swaymsg", {"exec", "advos-abrir " + cUrl})
Return

/*/{Protheus.doc} RedeAtual
Nome da conexão Wi-Fi/cabo ativa ("" se nenhuma).
@type function
@author Peder Munksgaard
@since 20/11/2026
@return character, nome
/*/
Static Function RedeAtual()
	Local aRes := Exec("nmcli", {"-t", "-f", "NAME,TYPE", "connection", "show", "--active"}) as Array
	Local aCps := {} as Array
	Local nI   := 0  as Numeric

	For nI := 1 To Len(aRes[2])
		aCps := SplitNm(aRes[2][nI])
		If Len(aCps) >= 2 .And. ("wireless" $ aCps[2] .Or. "ethernet" $ aCps[2])
			Return aCps[1]
		EndIf
	Next nI
Return ""

/*/{Protheus.doc} PgWiFi
Rádio liga/desliga, lista de redes e conexão (senha quando preciso).
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function PgWiFi(oApp, oPg)
	Local lLigado := Saida("nmcli", {"radio", "wifi"}) == "enabled" as Logical
	Local oRadio  := PoSwitch():New(oPg, "Wi-Fi ligado", lLigado)
	Local oSt     := PoTag():New(oPg, "Escolha uma rede na lista", "info")
	Local oTab    := PoTable():New(oPg)
	Local oWSen   := PoWidget():New(oPg, "Senha")
	Local oSenha  := PoPassword():New(oWSen, "Senha da rede")
	Local aSel    := {"", ""} as Array

	oTab:SetColumns({{"ssid", "Rede"}, {"sinal", "Sinal (%)", "number"}, {"seg", "Segurança"}, {"est", "Estado"}})
	oWSen:SetVisible(.F.)
	PoButton():New(oWSen, "Conectar", {|| Conecta(oApp, oSt, oTab, oWSen, aSel, oSenha:GetValue())})
	oRadio:OnChange({|o, lVal| Radio(oApp, oSt, oTab, lVal)})
	oTab:OnSelect({|o, aLin| Escolhe(oApp, oSt, oTab, oWSen, oSenha, aSel, aLin)})
	oPg:AddAction("Procurar redes", {|| Varre(oApp, oSt, oTab)})
	If lLigado
		Varre(oApp, oSt, oTab)
	EndIf
Return

/*/{Protheus.doc} Radio
Liga ou desliga o rádio Wi-Fi.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function Radio(oApp, oSt, oTab, lVal)
	If lVal
		Exec("nmcli", {"radio", "wifi", "on"})
		Varre(oApp, oSt, oTab)
	Else
		Exec("nmcli", {"radio", "wifi", "off"})
		oTab:SetItems({})
		oSt:SetValue("Wi-Fi desligado")
		oSt:Set("type", "neutral")
	EndIf
Return

/*/{Protheus.doc} Varre
Procura redes em segundo plano e preenche a tabela.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function Varre(oApp, oSt, oTab)
	Local aOut := {} as Array

	oSt:SetValue("Procurando redes...")
	oSt:Set("type", "info")
	oApp:Spawn("nmcli", {"-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "device", "wifi", "list", "--rescan", "yes"}, ;
		{|c| aAdd(aOut, c)}, {|n| Redes(oSt, oTab, aOut)})
Return

/*/{Protheus.doc} Redes
Converte a saída do nmcli em linhas da tabela (sem ocultas nem repetidas).
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function Redes(oSt, oTab, aOut)
	Local aLin := {} as Array
	Local aCps := {} as Array
	Local cSeg := "" as Character
	Local cEst := "" as Character
	Local nI   := 0  as Numeric

	For nI := 1 To Len(aOut)
		aCps := SplitNm(aOut[nI])
		If Len(aCps) < 4 .Or. Empty(aCps[2]) .Or. aScan(aLin, {|x| x[1] == aCps[2]}) > 0
			Loop
		EndIf
		cSeg := aCps[4]
		If cSeg == "--"
			cSeg := ""
		EndIf
		cEst := ""
		If aCps[1] == "*"
			cEst := "conectado"
		EndIf
		aAdd(aLin, {aCps[2], Val(aCps[3]), cSeg, cEst})
	Next nI
	oTab:SetItems(aLin)
	oSt:SetValue(cValToChar(Len(aLin)) + " redes encontradas — clique numa para conectar")
	oSt:Set("type", "success")
Return

/*/{Protheus.doc} Escolhe
Rede escolhida: conhecida ou aberta conecta direto; protegida pede a senha.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function Escolhe(oApp, oSt, oTab, oWSen, oSenha, aSel, aLin)
	Local aSalvas := Exec("nmcli", {"-t", "-f", "NAME", "connection", "show"})[2] as Array

	aSel[1] := aLin[1]
	aSel[2] := aLin[3]
	If aScan(aSalvas, {|x| x == aSel[1]}) > 0 .Or. Empty(aSel[2])
		oWSen:SetVisible(.F.)
		Conecta(oApp, oSt, oTab, oWSen, aSel, "")
	Else
		oSenha:SetValue("")
		oWSen:Set("title", "Senha da rede " + aSel[1])
		oWSen:SetVisible(.T.)
	EndIf
Return

/*/{Protheus.doc} Conecta
Conecta na rede escolhida em segundo plano; senha errada apaga o perfil.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function Conecta(oApp, oSt, oTab, oWSen, aSel, cSenha)
	Local aArgs := {} as Array
	Local aOut  := {} as Array
	Local cSsid := aSel[1] as Character

	If Empty(cSsid)
		Return
	EndIf
	If Empty(cSenha)
		aArgs := {"connection", "up", "id", cSsid}
		If Empty(aSel[2])
			aArgs := {"device", "wifi", "connect", cSsid}
		EndIf
	Else
		// ponytail: a senha passa como argumento do nmcli (visível no `ps` por ~1s
		// para outros processos locais). Teto: notebook de um usuário só. Upgrade:
		// gravar perfil via D-Bus do NetworkManager.
		aArgs := {"device", "wifi", "connect", cSsid, "password", cSenha}
	EndIf
	oWSen:SetVisible(.F.)
	oSt:SetValue("Conectando em " + cSsid + "...")
	oSt:Set("type", "info")
	oApp:Spawn("nmcli", aArgs, {|c| aAdd(aOut, c)}, {|n| Conectou(oApp, oSt, oTab, cSsid, n, aOut)})
Return

/*/{Protheus.doc} Conectou
Resultado da conexão Wi-Fi.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function Conectou(oApp, oSt, oTab, cSsid, nRc, aOut)
	If nRc == 0
		oApp:Notify("Conectado em " + cSsid, "success")
		Varre(oApp, oSt, oTab)
		Return
	EndIf
	// Perfil com senha errada fica salvo: remove para pedir de novo
	Exec("nmcli", {"connection", "delete", "id", cSsid})
	oSt:SetValue("Não foi possível conectar em " + cSsid + ": " + Junta(aOut, " "))
	oSt:Set("type", "danger")
	oApp:Notify("Confira a senha e tente de novo", "error")
Return

/*/{Protheus.doc} PgBluetooth
Procura, pareia, conecta e remove dispositivos Bluetooth.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function PgBluetooth(oApp, oPg)
	Local oSt  := PoTag():New(oPg, "Dispositivos pareados", "info")
	Local oTab := PoTable():New(oPg)
	Local aSel := {"", ""} as Array
	Local aTim := {0} as Array

	oTab:SetColumns({{"nome", "Dispositivo"}, {"mac", "Endereço"}})
	oTab:OnSelect({|o, aLin| BtEscolhe(oSt, aSel, aLin)})
	oPg:AddAction("Procurar (10 s)", {|| BtProcura(oApp, oSt, oTab)})
	oPg:AddAction("Pareados", {|| BtLista(oApp, oSt, oTab, "Paired")})
	PoButton():New(oPg, "Conectar", {|| BtConecta(oApp, oSt, aSel)})
	PoButton():New(oPg, "Desconectar", {|| BtSimples(oApp, oSt, oTab, aSel, "disconnect", "Desconectado")})
	PoButton():New(oPg, "Esquecer", {|| BtSimples(oApp, oSt, oTab, aSel, "remove", "Removido")})
	// Nada de bluetoothctl antes da tela montar: sem adaptador ele pode esperar
	// para sempre. Liga e lista depois do Activate, em segundo plano.
	aTim[1] := oApp:SetTimer(300, {|| oApp:KillTimer(aTim[1]), ;
		oApp:Spawn("bluetoothctl", {"--timeout", "5", "power", "on"}, {|c| .T.}, {|n| BtLista(oApp, oSt, oTab, "Paired")})})
Return

/*/{Protheus.doc} BtLista
Lista dispositivos em segundo plano ("Paired" = só os pareados, "" = todos).
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function BtLista(oApp, oSt, oTab, cFiltro)
	Local aArgs := {"--timeout", "5", "devices"} as Array
	Local aOut  := {} as Array

	If !Empty(cFiltro)
		aAdd(aArgs, cFiltro)
	EndIf
	oApp:Spawn("bluetoothctl", aArgs, {|c| aAdd(aOut, c)}, {|n| BtMostra(oSt, oTab, aOut)})
Return

/*/{Protheus.doc} BtMostra
Preenche a tabela com as linhas "Device <MAC> <nome>" do bluetoothctl.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function BtMostra(oSt, oTab, aOut)
	Local aLin := {} as Array
	Local nI   := 0  as Numeric

	For nI := 1 To Len(aOut)
		If Left(aOut[nI], 7) == "Device "
			aAdd(aLin, {AllTrim(SubStr(aOut[nI], 26)), SubStr(aOut[nI], 8, 17)})
		EndIf
	Next nI
	oTab:SetItems(aLin)
	If Len(aLin) == 0
		oSt:SetValue("Nenhum dispositivo — use Procurar com o aparelho em modo de pareamento")
	Else
		oSt:SetValue(cValToChar(Len(aLin)) + " dispositivos — clique num e use os botões abaixo")
	EndIf
	oSt:Set("type", "info")
Return

/*/{Protheus.doc} BtProcura
Procura por 10 s em segundo plano e lista o que apareceu.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function BtProcura(oApp, oSt, oTab)
	oSt:SetValue("Procurando por 10 segundos — deixe o aparelho em modo de pareamento")
	oSt:Set("type", "warning")
	oApp:Spawn("bluetoothctl", {"--timeout", "10", "scan", "on"}, {|c| .T.}, {|n| BtLista(oApp, oSt, oTab, "")})
Return

/*/{Protheus.doc} BtEscolhe
Guarda o dispositivo clicado.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function BtEscolhe(oSt, aSel, aLin)
	aSel[1] := aLin[1]
	aSel[2] := aLin[2]
	oSt:SetValue("Selecionado: " + aSel[1])
	oSt:Set("type", "info")
Return

/*/{Protheus.doc} BtConecta
Pareia, confia e conecta em segundo plano (um bluetoothctl por vez).
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function BtConecta(oApp, oSt, aSel)
	Local cMac := aSel[2] as Character
	Local aOut := {} as Array

	If Empty(cMac)
		oApp:Notify("Clique num dispositivo da lista", "warning")
		Return
	EndIf
	oSt:SetValue("Pareando e conectando " + aSel[1] + "...")
	oApp:Spawn("bluetoothctl", {"--timeout", "20", "pair", cMac}, {|c| .T.}, ;
		{|n| oApp:Spawn("bluetoothctl", {"--timeout", "5", "trust", cMac}, {|c| .T.}, ;
			{|n| oApp:Spawn("bluetoothctl", {"--timeout", "20", "connect", cMac}, {|c| aAdd(aOut, c)}, ;
				{|n| BtFim(oApp, oSt, aSel[1], n, aOut)})})})
Return

/*/{Protheus.doc} BtFim
Resultado da conexão Bluetooth.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function BtFim(oApp, oSt, cNome, nRc, aOut)
	If nRc == 0
		oSt:SetValue("Conectado: " + cNome)
		oSt:Set("type", "success")
		oApp:Notify("Conectado: " + cNome, "success")
	Else
		oSt:SetValue("Não foi possível conectar: " + Junta(aOut, " "))
		oSt:Set("type", "danger")
	EndIf
Return

/*/{Protheus.doc} BtSimples
Desconectar/esquecer o dispositivo selecionado, em segundo plano.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function BtSimples(oApp, oSt, oTab, aSel, cCmd, cMsg)
	Local cNome := aSel[1] as Character

	If Empty(aSel[2])
		Return
	EndIf
	oApp:Spawn("bluetoothctl", {"--timeout", "10", cCmd, aSel[2]}, {|c| .T.}, ;
		{|n| oSt:SetValue(cMsg + ": " + cNome), oSt:Set("type", "neutral"), BtLista(oApp, oSt, oTab, "Paired")})
Return

/*/{Protheus.doc} PgSom
Volume e mudo da saída e do microfone; teste dos alto-falantes.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function PgSom(oApp, oPg)
	Local aNiv  := {"0%", "10%", "25%", "50%", "75%", "100%"} as Array
	Local oWSai := PoWidget():New(oPg, "Alto-falantes / fone")
	Local oVol  := PoSelect():New(oWSai, "Volume", aNiv, "50%")
	Local oMudo := PoSwitch():New(oWSai, "Mudo", .F.)
	Local oWMic := PoWidget():New(oPg, "Microfone")
	Local oMic  := PoSelect():New(oWMic, "Volume", aNiv, "50%")
	Local oMMud := PoSwitch():New(oWMic, "Mudo", .F.)

	oWSai:SetCols(6)
	oWMic:SetCols(6)
	oVol:OnChange({|o, cV| Exec("wpctl", {"set-volume", "@DEFAULT_AUDIO_SINK@", cV})})
	oMudo:OnChange({|o, lV| Exec("wpctl", {"set-mute", "@DEFAULT_AUDIO_SINK@", Bool01(lV)})})
	oMic:OnChange({|o, cV| Exec("wpctl", {"set-volume", "@DEFAULT_AUDIO_SOURCE@", cV})})
	oMMud:OnChange({|o, lV| Exec("wpctl", {"set-mute", "@DEFAULT_AUDIO_SOURCE@", Bool01(lV)})})
	PoButton():New(oWSai, "Testar alto-falantes", ;
		{|| oApp:Spawn("speaker-test", {"-D", "default", "-c", "2", "-t", "wav", "-l", "1"}, {|c| .T.}, {|n| .T.})})
Return

/*/{Protheus.doc} Bool01
.T. -> "1", .F. -> "0" (argumento do wpctl set-mute).
@type function
@author Peder Munksgaard
@since 21/11/2026
@return character, "1" ou "0"
/*/
Static Function Bool01(lVal)
	If lVal
		Return "1"
	EndIf
Return "0"

/*/{Protheus.doc} PgTela
Brilho da tela e layout do teclado (vale na hora e nos próximos logins).
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function PgTela(oApp, oPg)
	Local oWBri := PoWidget():New(oPg, "Brilho da tela")
	Local oBri  := PoSelect():New(oWBri, "Brilho", {"10%", "25%", "50%", "75%", "100%"}, "75%")
	Local oWTec := PoWidget():New(oPg, "Teclado")
	Local cLay  := AllTrim(MemoRead(GetEnv("HOME") + "/.config/advos/teclado")) as Character
	Local oTec  := Nil

	If Empty(cLay)
		cLay := "br"
	EndIf
	oTec := PoSelect():New(oWTec, "Layout", {{"Português (Brasil) — ABNT2", "br"}, {"Inglês (EUA)", "us"}}, cLay)
	oWBri:SetCols(6)
	oWTec:SetCols(6)
	oBri:OnChange({|o, cV| Exec("brightnessctl", {"set", cV})})
	oTec:OnChange({|o, cV| Teclado(oApp, cV)})
Return

/*/{Protheus.doc} Teclado
Troca o layout do teclado e grava para os próximos logins.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function Teclado(oApp, cLay)
	Local cDir := GetEnv("HOME") + "/.config/advos" as Character

	Exec("mkdir", {"-p", cDir})
	MemoWrite(cDir + "/teclado", cLay)
	Exec("swaymsg", {"input", "type:keyboard", "xkb_layout", cLay})
	oApp:Notify("Teclado alterado para '" + cLay + "'", "success")
Return

/*/{Protheus.doc} PgSobre
Resumo do hardware e do sistema.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function PgSobre(oPg)
	Local oW := PoWidget():New(oPg, "AdvOS — interface em AdvPL/TLPP (AdvPP)")

	PoInfo():New(oW, "Modelo", LeArq("/sys/class/dmi/id/sys_vendor") + " " + LeArq("/sys/class/dmi/id/product_name"))
	PoInfo():New(oW, "Firmware", LeArq("/sys/class/dmi/id/bios_version"))
	PoInfo():New(oW, "Kernel", Saida("uname", {"-r"}))
	PoInfo():New(oW, "Memória", Saida("sh", {"-c", 'free -h | awk ' + "'/^Mem/{print $3" + ' " usados de " ' + "$2}'"}))
	PoInfo():New(oW, "Disco", Saida("sh", {"-c", 'df -h / | awk ' + "'NR==2{print $3" + ' " usados de " ' + "$2}'"}))
	PoInfo():New(oW, "Bateria", Bateria())
	PoInfo():New(oW, "Compilador", Saida("advplc", {"--version"}))
Return

/*/{Protheus.doc} PgEnergia
Suspender, reiniciar e desligar (os dois últimos pedem confirmação).
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function PgEnergia(oApp, oPg)
	PoButton():New(oPg, "Suspender", {|| Exec("systemctl", {"suspend"})})
	PoButton():New(oPg, "Reiniciar", {|| oApp:Confirm("Reiniciar o computador agora?", {|| Exec("systemctl", {"reboot"})}, Nil, "Reiniciar")})
	PoButton():New(oPg, "Desligar", {|| oApp:Confirm("Desligar o computador agora?", {|| Exec("systemctl", {"poweroff"})}, Nil, "Desligar")})
Return
