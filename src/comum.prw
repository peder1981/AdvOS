/*/{Protheus.doc} comum.prw
Rotinas comuns do AdvOS (painel e instalador): execução de comandos do
sistema sem shell, leitura de arquivos e parsing de saídas.
@type file
@author Peder Munksgaard
@since 20/11/2026
/*/

/*/{Protheus.doc} Exec
Executa um programa (sem shell, sem interpretação de metacaracteres) e
captura stdout+stderr.
@type function
@author Peder Munksgaard
@since 20/11/2026
@param cCmd, character, programa (resolvido pelo PATH)
@param aArgs, array, argumentos
@return array, {nCodigoSaida, aLinhas}
/*/
Static Function Exec(cCmd, aArgs)
	Local aOut := {} as Array
	Local nRc  := 0  as Numeric

	nRc := ProcRun(cCmd, aArgs, {|c| aAdd(aOut, c)}, {|c| aAdd(aOut, c)})
Return {nRc, aOut}

/*/{Protheus.doc} ExecVer
Executa um programa mostrando cada linha de saída no console da tela.
@type function
@author Peder Munksgaard
@since 20/11/2026
@param cCmd, character, programa
@param aArgs, array, argumentos
@return numeric, código de saída (-1 = não iniciou)
/*/
Static Function ExecVer(cCmd, aArgs)
	Local nRc := 0 as Numeric

	ConOut("$ " + cCmd + " " + Junta(aArgs, " "))
	nRc := ProcRun(cCmd, aArgs, {|c| ConOut("  " + c)}, {|c| ConOut("  " + c)})
Return nRc

/*/{Protheus.doc} Saida
Executa e devolve a primeira linha da saída ("" em erro).
@type function
@author Peder Munksgaard
@since 20/11/2026
@param cCmd, character, programa
@param aArgs, array, argumentos
@return character, primeira linha
/*/
Static Function Saida(cCmd, aArgs)
	Local aRes := Exec(cCmd, aArgs) as Array
	Local cRet := "" as Character

	If aRes[1] == 0 .And. Len(aRes[2]) > 0
		cRet := AllTrim(aRes[2][1])
	EndIf
Return cRet

/*/{Protheus.doc} Junta
Concatena um array de strings com separador.
@type function
@author Peder Munksgaard
@since 20/11/2026
@param aItens, array, itens
@param cSep, character, separador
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

/*/{Protheus.doc} LeArq
Lê um arquivo texto e devolve o conteúdo sem espaços/quebras nas pontas.
@type function
@author Peder Munksgaard
@since 20/11/2026
@param cArq, character, caminho
@return character, conteúdo ("" se não existir)
/*/
Static Function LeArq(cArq)
	Local cRet := "" as Character

	If File(cArq)
		cRet := AllTrim(StrTran(StrTran(MemoRead(cArq), Chr(10), ""), Chr(13), ""))
	EndIf
Return cRet

/*/{Protheus.doc} Campo
Extrai o valor de CHAVE="valor" de uma linha no formato `lsblk -P`.
@type function
@author Peder Munksgaard
@since 20/11/2026
@param cLinha, character, linha
@param cChave, character, chave
@return character, valor ("" se ausente)
/*/
Static Function Campo(cLinha, cChave)
	Local cBusca := " " + cChave + '="' as Character
	Local cTexto := " " + cLinha        as Character
	Local nPos   := At(cBusca, cTexto)  as Numeric
	Local cResto := ""                  as Character
	Local cRet   := ""                  as Character

	If nPos > 0
		cResto := SubStr(cTexto, nPos + Len(cBusca))
		cRet   := Left(cResto, At('"', cResto) - 1)
	EndIf
Return cRet

/*/{Protheus.doc} SplitNm
Separa uma linha `nmcli -t` nos ':' não escapados (nmcli escapa ':' e '\').
@type function
@author Peder Munksgaard
@since 20/11/2026
@param cLinha, character, linha
@return array, campos
/*/
Static Function SplitNm(cLinha)
	Local aRet  := {} as Array
	Local cAtual := "" as Character
	Local cCar  := "" as Character
	Local nI    := 0  as Numeric

	nI := 1
	While nI <= Len(cLinha)
		cCar := SubStr(cLinha, nI, 1)
		If cCar == "\" .And. nI < Len(cLinha)
			nI++
			cAtual += SubStr(cLinha, nI, 1)
		ElseIf cCar == ":"
			aAdd(aRet, cAtual)
			cAtual := ""
		Else
			cAtual += cCar
		EndIf
		nI++
	End
	aAdd(aRet, cAtual)
Return aRet

/*/{Protheus.doc} GiB
Formata bytes como "29,1 GB".
@type function
@author Peder Munksgaard
@since 20/11/2026
@param nBytes, numeric, tamanho em bytes
@return character, texto
/*/
Static Function GiB(nBytes)
Return StrTran(AllTrim(Str(nBytes / 1000000000, 10, 1)), ".", ",") + " GB"

/*/{Protheus.doc} Bateria
Resumo da bateria, ex.: "Bateria 87% (descarregando)". "" se não houver.
@type function
@author Peder Munksgaard
@since 20/11/2026
@return character, texto
/*/
Static Function Bateria()
	Local cDir    := Saida("sh", {"-c", "ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -1"}) as Character
	Local cStatus := "" as Character
	Local cRet    := "" as Character

	If !Empty(cDir)
		cStatus := LeArq(cDir + "/status")
		If cStatus == "Charging"
			cStatus := "carregando"
		ElseIf cStatus == "Discharging"
			cStatus := "descarregando"
		ElseIf cStatus == "Full"
			cStatus := "carregada"
		Else
			cStatus := "na tomada"
		EndIf
		cRet := "Bateria " + LeArq(cDir + "/capacity") + "% (" + cStatus + ")"
	EndIf
Return cRet

/*/{Protheus.doc} LoginValido
Valida login Linux: [a-z][a-z0-9_-]{0,31}, fora da lista de reservados.
@type function
@author Peder Munksgaard
@since 20/11/2026
@param cLogin, character, login
@return logical, válido
/*/
Static Function LoginValido(cLogin)
	Local aReserv := {"root", "advos", "nixos", "daemon", "bin", "sys", "nobody", "admin", "greeter", "messagebus", "polkituser", "sshd", "systemd-network", "systemd-resolve"} as Array
	Local cCar    := "" as Character
	Local nI      := 0  as Numeric

	If Len(cLogin) < 1 .Or. Len(cLogin) > 32 .Or. !IsLower(Left(cLogin, 1))
		Return .F.
	EndIf
	If aScan(aReserv, {|x| x == cLogin}) > 0
		Return .F.
	EndIf
	For nI := 1 To Len(cLogin)
		cCar := SubStr(cLogin, nI, 1)
		If !(cCar $ "abcdefghijklmnopqrstuvwxyz0123456789_-")
			Return .F.
		EndIf
	Next nI
Return .T.

/*/{Protheus.doc} SugereLogin
Primeiro nome em minúsculas e sem acento: "Maria Silva" -> "maria".
@type function
@author Peder Munksgaard
@since 20/11/2026
@param cNome, character, nome completo
@return character, sugestão de login
/*/
Static Function SugereLogin(cNome)
	Local aDe   := {"á","à","â","ã","ä","é","ê","è","í","ì","ó","ô","õ","ò","ú","ü","ù","ç","ñ"} as Array
	Local aPara := {"a","a","a","a","a","e","e","e","i","i","o","o","o","o","u","u","u","c","n"} as Array
	Local cRet  := Lower(AllTrim(cNome)) as Character
	Local cOk   := "" as Character
	Local nI    := 0  as Numeric

	If " " $ cRet
		cRet := Left(cRet, At(" ", cRet) - 1)
	EndIf
	For nI := 1 To Len(aDe)
		cRet := StrTran(cRet, aDe[nI], aPara[nI])
	Next nI
	For nI := 1 To Len(cRet)
		If SubStr(cRet, nI, 1) $ "abcdefghijklmnopqrstuvwxyz0123456789_-"
			cOk += SubStr(cRet, nI, 1)
		EndIf
	Next nI
	If !LoginValido(cOk)
		cOk := "usuario"
	EndIf
Return cOk

/*/{Protheus.doc} Limpa
Remove quebras de linha (o arquivo de configuração é uma chave por linha).
@type function
@author Peder Munksgaard
@since 20/11/2026
@param cTexto, character, texto
@return character, texto sem CR/LF
/*/
Static Function Limpa(cTexto)
Return StrTran(StrTran(cTexto, Chr(13), ""), Chr(10), "")
