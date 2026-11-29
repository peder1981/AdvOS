/*/{Protheus.doc} jogo_poker.prw
Video Poker "Jacks or Better" (app de `advplc serve --apps`):
5 cartas de um baralho de 52, hold por tecla (1-5), compra das demais,
avaliacao contra a paytable classica e creditos (inicio 20, aposta 1).
Game over quando os creditos zeram; ENTER comeca jogo novo.
Turn-based: o unico timer serve para o piscar dos marcadores de hold.
Texto ASCII puro em <pre> (suits coloridos via span inline).
O avaliador de maos e as regras ficam em Static Functions - o arquivo
pode ser incluido num harness de teste com -DPOKER_SEM_UI para pular
a User Function Main.
@type file
@author Peder Munksgaard
@since 29/11/2026
/*/

#ifndef POKER_SEM_UI
/*/{Protheus.doc} Main
Monta a tela (PoHtml em <pre>) e liga o teclado e o timer de blink.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
User Function Main()
	Local oApp  := PoApp():New("Video Poker - Jacks or Better")
	Local oPg   := PoPage():New(oApp, "Video Poker")
	Local oHtml := PoHtml():New(oPg)
	// aJ: [1]fase(ini|hold|fim|over) [2]creditos [3]aposta [4]aMao(5 ids)
	//     [5]aDeck(52) [6]aSeg(5 hold) [7]nProx [8]nMao [9]nGanho
	//     [10]nBlink [11]cRes [12]nPagoUlt [13]nSeed
	Local aJ := {"ini", 0, 1, {0,0,0,0,0}, {}, {0,0,0,0,0}, 1, 0, 0, 0, "", 0, 0} as Array

	oPg:OnKeyDown({|oSelf, cTecla| Tecla(oHtml, aJ, cTecla)})
	NovoJogo(aJ)
	Render(oHtml, aJ)
	oApp:SetTimer(500, {|| Tick(oHtml, aJ)})
	oApp:Activate()
Return
#endif

/*/{Protheus.doc} Tecla
Despacha as teclas conforme a fase: 1-5 alterna hold, D/ENTER/SPACE
avanca (novo jogo -> compra -> proxima mao), Q/Escape sai da fase de
hold desmarcando tudo (nao fecha a janela - nao ha API de close).
@type function
@author Peder Munksgaard
@since 29/11/2026
@params oHtml, object, widget PoHtml; aJ, array, estado; cTecla, character, tecla
/*/
Static Function Tecla(oHtml, aJ, cTecla)
	Local cTe := Upper(AllTrim(cTecla)) as Character
	Local nI  := 0  as Numeric

	If aJ[1] == "hold" .And. cTe >= "1" .And. cTe <= "5" .And. Len(cTe) == 1
		nI := Val(cTe) as Numeric
		aJ[6][nI] := !aJ[6][nI]
	ElseIf cTe == "D" .Or. cTe == "ENTER" .Or. cTe == "SPACE"
		If aJ[1] == "hold"
			Compra(oHtml, aJ)
		ElseIf aJ[1] == "fim"
			Embaralha(oHtml, aJ)
		ElseIf aJ[1] == "ini" .Or. aJ[1] == "over"
			NovoJogo(aJ)
			Embaralha(oHtml, aJ)
		EndIf
	ElseIf (cTe == "Q" .Or. cTe == "ESCAPE") .And. aJ[1] == "hold"
		For nI := 1 To 5
			aJ[6][nI] := .F.
		Next nI
	Else
		Return
	EndIf
	Render(oHtml, aJ)
Return

/*/{Protheus.doc} Tick
Timer de 500ms: so pisca os marcadores de hold (fase "hold"); nas
demais fases nao ha nada animado e o tick sai sem renderizar.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function Tick(oHtml, aJ)
	If aJ[1] != "hold"
		Return
	EndIf
	aJ[10] += 1
	Render(oHtml, aJ)
Return

/*/{Protheus.doc} NovoJogo
Zera creditos em 20, mao, placar e resultado; fase "ini".
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function NovoJogo(aJ)
	Local nI := 0 as Numeric

	aJ[1] := "ini"
	aJ[2] := 20
	aJ[8] := 0
	aJ[9] := 0
	aJ[11] := ""
	aJ[12] := 0
	For nI := 1 To 5
		aJ[4][nI] := 0
		aJ[6][nI] := .F.
	Next nI
Return

/*/{Protheus.doc} Embaralha
Baralho novo (Fisher-Yates com LCG proprio), aposta 1 credito e
distribui as 5 cartas; fase "hold". Sem credito para a aposta,
cai em "over".
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function Embaralha(oHtml, aJ)
	Local aDeck := {} as Array
	Local nI    := 0  as Numeric
	Local nJ    := 0  as Numeric
	Local nTmp  := 0  as Numeric

	If aJ[2] < aJ[3]
		aJ[1] := "over"
		Return
	EndIf
	For nI := 1 To 52
		aAdd(aDeck, nI)
	Next nI
	For nI := 52 To 2
		nJ := 1 + Mod(ProxRand(aJ), nI) as Numeric
		nTmp := aDeck[nI] as Numeric
		aDeck[nI] := aDeck[nJ]
		aDeck[nJ] := nTmp
	Next nI
	aJ[5] := aDeck
	aJ[7] := 6
	For nI := 1 To 5
		aJ[4][nI] := aDeck[nI]
		aJ[6][nI] := .F.
	Next nI
	aJ[2] -= aJ[3]
	aJ[8] += 1
	aJ[1] := "hold"
	Render(oHtml, aJ)
Return

/*/{Protheus.doc} Compra
Descarta as cartas nao seguradas (proximas do baralho), avalia a
mao final contra a paytable, credita o premio e decide a fase:
creditos zerados -> "over", senao -> "fim".
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function Compra(oHtml, aJ)
	Local aRes  := {} as Array
	Local nI    := 0  as Numeric

	For nI := 1 To 5
		If !aJ[6][nI]
			aJ[4][nI] := aJ[5][aJ[7]]
			aJ[7] += 1
		EndIf
	Next nI
	aRes := AvaliaMao(aJ[4]) as Array
	aJ[11] := aRes[2] as Character
	aJ[12] := aRes[3] as Numeric
	aJ[9] += aRes[3]
	aJ[2] += aRes[3]
	If aJ[2] <= 0
		aJ[1] := "over"
	Else
		aJ[1] := "fim"
	EndIf
	Render(oHtml, aJ)
Return

/*/{Protheus.doc} ProxRand
LCG (Numerical Recipes) com seed guardado em aJ[13]; devolve
0..32767. Seed inicial sai de Randomize()+Random() na 1a chamada.
@type function
@author Peder Munksgaard
@since 29/11/2026
@return numeric
/*/
Static Function ProxRand(aJ)
	If aJ[13] == 0
		Randomize()
		aJ[13] := 1 + Random() * 100 + Random() as Numeric
	EndIf
	aJ[13] := Mod(aJ[13] * 1103515245 + 12345, 2147483648) as Numeric
Return Int(aJ[13] / 65536)

/*/{Protheus.doc} ValorCarta
Carta (id 1..52) -> rank numerico 2..14 (11=J,12=Q,13=K,14=A).
@type function
@author Peder Munksgaard
@since 29/11/2026
@return numeric
/*/
Static Function ValorCarta(nId)
Return Mod(nId - 1, 13) + 2

/*/{Protheus.doc} NaipeCarta
Carta (id 1..52) -> naipe 0..3 ("S","H","D","C"; H/D sao vermelhos).
@type function
@author Peder Munksgaard
@since 29/11/2026
@return numeric
/*/
Static Function NaipeCarta(nId)
Return Int((nId - 1) / 13)

/*/{Protheus.doc} TxtCarta
Texto da carta, ex. "AS", "10H", "QD" (rank 'T' para 10).
@type function
@author Peder Munksgaard
@since 29/11/2026
@return character
/*/
Static Function TxtCarta(nId)
	Local nV := ValorCarta(nId) as Numeric
	Local cR := "" as Character

	If nV == 10
		cR := "10"
	Else
		cR := SubStr("23456789TJQKA", nV - 1, 1) as Character
	EndIf
Return cR + SubStr("SHDC", NaipeCarta(nId) + 1, 1)

/*/{Protheus.doc} CelulaCarta
Celula de 6 chars com a carta centralizada; naipes vermelhos
(H,D) saem num span #cc0000 - o <pre> aceita HTML cru.
@type function
@author Peder Munksgaard
@since 29/11/2026
@return character
/*/
Static Function CelulaCarta(nId)
	Local cTxt := TxtCarta(nId) as Character
	Local nEsp := 6 - Len(cTxt) as Numeric
	Local nEsq := Int(nEsp / 2) as Numeric
	Local cCor := SubStr("SHDC", NaipeCarta(nId) + 1, 1) as Character

	If cCor == "H" .Or. cCor == "D"
		cTxt := '<span style="color:#cc0000">' + cTxt + '</span>' as Character
	EndIf
Return Space(nEsq) + cTxt + Space(nEsp - nEsq)

/*/{Protheus.doc} AvaliaMao
Avalia 5 cartas (ids 1..52) contra a paytable Jacks or Better:
Royal 800, Straight Flush 50, Quad 25, Full House 9, Flush 6,
Straight 4, Trips 3, Two Pair 2, Jacks+ 1. Devolve
{categoria, nome, premio} - categoria 0 = mao perdedora.
@type function
@author Peder Munksgaard
@since 29/11/2026
@params aMao, array, 5 ids de carta
@return array, {nCat, cNome, nPago}
/*/
Static Function AvaliaMao(aMao)
	Local aCnt   := {} as Array
	Local aUniq  := {} as Array
	Local nI     := 0  as Numeric
	Local nS     := 0  as Numeric
	Local nQuad  := 0  as Numeric
	Local nTria  := 0  as Numeric
	Local nPar   := 0  as Numeric
	Local nNPar  := 0  as Numeric
	Local nFlush := .T. as Logical
	Local nDir   := 0  as Numeric
	Local nCat   := 0  as Numeric
	Local aNomes := {"Nada", "Royal Flush", "Straight Flush", "Four of a Kind", ;
		"Full House", "Flush", "Straight", "Three of a Kind", "Two Pair", ;
		"Jacks or Better"} as Array
	Local aPago  := {0, 800, 50, 25, 9, 6, 4, 3, 2, 1} as Array

	// a[i]:=v nao estende array vazio no advplc — montar com aAdd
	For nI := 1 To 15
		aAdd(aCnt, 0)
	Next nI
	nS := NaipeCarta(aMao[1]) as Numeric
	For nI := 1 To 5
		aCnt[ValorCarta(aMao[nI])] += 1
		If NaipeCarta(aMao[nI]) != nS
			nFlush := .F.
		EndIf
	Next nI
	// ranks unicos ja saem em ordem crescente (varredura 2..14)
	For nI := 2 To 14
		If aCnt[nI] > 0
			aAdd(aUniq, nI)
			If aCnt[nI] == 4
				nQuad := nI
			ElseIf aCnt[nI] == 3
				nTria := nI
			ElseIf aCnt[nI] == 2
				nNPar += 1
				If nI > nPar
					nPar := nI
				EndIf
			EndIf
		EndIf
	Next nI
	// straight: 5 ranks distintos consecutivos; wheel A-2-3-4-5 vale 5
	If Len(aUniq) == 5
		If aUniq[1] == 2 .And. aUniq[2] == 3 .And. aUniq[3] == 4 .And. ;
			aUniq[4] == 5 .And. aUniq[5] == 14
			nDir := 5
		Else
			nDir := aUniq[5] as Numeric
			For nI := 1 To 4
				If aUniq[nI + 1] - aUniq[nI] != 1
					nDir := 0
				EndIf
			Next nI
		EndIf
	EndIf
	If nFlush .And. nDir == 14
		nCat := 1
	ElseIf nFlush .And. nDir > 0
		nCat := 2
	ElseIf nQuad > 0
		nCat := 3
	ElseIf nTria > 0 .And. nNPar > 0
		nCat := 4
	ElseIf nFlush
		nCat := 5
	ElseIf nDir > 0
		nCat := 6
	ElseIf nTria > 0
		nCat := 7
	ElseIf nNPar >= 2
		nCat := 8
	ElseIf nNPar == 1 .And. nPar >= 11
		nCat := 9
	EndIf
Return {nCat, aNomes[nCat + 1], aPago[nCat + 1]}

/*/{Protheus.doc} Render
Monta o HTML (<pre>) do estado atual e joga no PoHtml.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function Render(oHtml, aJ)
	oHtml:SetHtml(Html(aJ))
Return

/*/{Protheus.doc} Html
Layout ~44x14: cabecalho com creditos/aposta/placar, caixa das 5
cartas (marcadores de hold na 1a linha, indices na 3a durante a fase
"hold") e linha de mensagem/instrucao por fase.
@type function
@author Peder Munksgaard
@since 29/11/2026
@return character, HTML do quadro
/*/
Static Function Html(aJ)
	Local cB   := "+" as Character
	Local cMsg := "" as Character
	Local cAj  := "" as Character
	Local nI   := 0  as Numeric

	For nI := 1 To 5
		cB += "------+"
	Next nI
	cAj += "<pre>" + Chr(10)
	cAj += "VIDEO POKER - Jacks or Better" + Chr(10)
	cAj += "CREDITOS: " + cValToChar(aJ[2]) + Space(3) + ;
		"APOSTA: " + cValToChar(aJ[3]) + Space(3) + ;
		"MAOS: " + cValToChar(aJ[8]) + Space(3) + ;
		"GANHO: " + cValToChar(aJ[9]) + Chr(10)
	// linha de marcadores de hold (so na fase hold; "*" no piscar)
	cAj += "|"
	For nI := 1 To 5
		If aJ[1] == "hold"
			If aJ[6][nI]
				If Mod(aJ[10], 2) == 0
					cAj += " [H*]  |"
				Else
					cAj += " [H]   |"
				EndIf
			Else
				cAj += " [ ]   |"
			EndIf
		Else
			cAj += "       |"
		EndIf
	Next nI
	cAj += Chr(10)
	// linha das cartas
	cAj += "|"
	For nI := 1 To 5
		If aJ[4][nI] > 0
			cAj += CelulaCarta(aJ[4][nI]) + "|"
		Else
			cAj += "      |"
		EndIf
	Next nI
	cAj += Chr(10)
	// linha dos indices de hold (so na fase hold)
	cAj += "|"
	For nI := 1 To 5
		If aJ[1] == "hold"
			cAj += Centra("[" + cValToChar(nI) + "]", 6) + "|"
		Else
			cAj += "      |"
		EndIf
	Next nI
	cAj += Chr(10)
	cAj += cB + Chr(10)
	If aJ[1] == "ini"
		cMsg := "PRESSIONE ENTER PARA JOGAR (20 CREDITOS, APPOSTA 1)"
	ElseIf aJ[1] == "hold"
		cMsg := "1-5 SEGURA/DESSEGURA | D OU ENTER COMPRA"
	ElseIf aJ[1] == "fim"
		cMsg := aJ[11] + ": PAGOU " + cValToChar(aJ[12]) + ;
			" CREDITOS | ENTER PARA PROXIMA MAO"
	Else
		cMsg := "FIM DE JOGO - SEM CREDITOS | ENTER PARA NOVO JOGO"
	EndIf
	cAj += cMsg + Chr(10)
	cAj += "Q/Esc limpa seguradas" + Chr(10)
	cAj += "</pre>"
Return cAj

/*/{Protheus.doc} Centra
Centraliza texto num campo de nL chars (espacos nas pontas).
@type function
@author Peder Munksgaard
@since 29/11/2026
@return character
/*/
Static Function Centra(cTxt, nL)
	Local nEsp := nL - Len(cTxt) as Numeric
	Local nEsq := Int(nEsp / 2) as Numeric

	If nEsp <= 0
		Return cTxt
	EndIf
Return Space(nEsq) + cTxt + Space(nEsp - nEsq)
