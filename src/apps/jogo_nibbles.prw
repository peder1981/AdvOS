/*/{Protheus.doc} jogo_nibbles.prw
Nibbles (app de `advplc serve --apps`): a cobrinha classica do QBasic
de Michael J. Carman. Grade 60x20 com bordas, a cobra cresce comendo
diamantes (*), morre batendo na parede, em obstaculos internos ou no
proprio corpo. A cada 5 comidas sobe de nivel: novos obstaculos e mais
velocidade. Pontuacao, nivel e recorde na tela.

Controles: setas ou WASD movem, P pausa, Enter recome√ßa apos o fim,
Q/Esc sai. Loop por PoApp:SetTimer (minimo 100 ms); render em PoHtml
<pre> ASCII com spans de cor.
@type file
@author Peder Munksgaard
@since 29/11/2026
/*/

/*/{Protheus.doc} Main
Monta a tela, inicializa o estado e arma o primeiro tick do jogo.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
User Function Main()
	Local oApp  := PoApp():New("Nibbles")
	Local oPg   := PoPage():New(oApp, "Nibbles")
	Local oHtml := PoHtml():New(oPg, "<pre>Nibbles</pre>")
	Local aSt   := {} as Array

	InitEstado(aSt)
	NovaPartida(aSt)
	Render(oPg, oHtml, aSt)
	oPg:OnKeyDown({|oSelf, cTecla| Tecla(oApp, oPg, oHtml, aSt, cTecla)})
	Rearma(oApp, oPg, oHtml, aSt)
	oApp:Activate()
Return

/*/{Protheus.doc} InitEstado
Preenche aSt com o estado inicial do jogo (sem posicionar a cobra).
aSt: [1]aSX [2]aSY [3]nDir [4]nNext [5]nScore [6]nNivel [7]nComeu
     [8]nHi [9]lFim [10]lPausa [11]nTimer [12]nFX [13]nFY
     [14]aObst (H x W de .T./.F.)
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function InitEstado(aSt)
	Local aObst := {} as Array
	Local aLin  := {} as Array
	Local nI    := 0  as Numeric
	Local nJ    := 0  as Numeric

	// aAdd (e nao aSt[n] := ...) porque o advplc nao propaga assign em
	// indice inexistente de array passado por parametro; aTmp novo a
	// cada vez para aSt[1] e aSt[2] nao compartilharem o mesmo array
	aAdd(aSt, aLin)
	aLin := {} as Array
	aAdd(aSt, aLin)
	aAdd(aSt, 2)
	aAdd(aSt, 0)
	aAdd(aSt, 0)
	aAdd(aSt, 1)
	aAdd(aSt, 0)
	aAdd(aSt, 0)
	aAdd(aSt, .F.)
	aAdd(aSt, .F.)
	aAdd(aSt, 0)
	aAdd(aSt, 0)
	aAdd(aSt, 0)
	For nI := 1 To 20
		aLin := {} as Array
		For nJ := 1 To 60
			aAdd(aLin, .F.)
		Next nJ
		aAdd(aObst, aLin)
	Next nI
	aAdd(aSt, aObst)
Return

/*/{Protheus.doc} NovaPartida
Reseta score/nivel/cobra/comida/obstaculos e posiciona tudo.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function NovaPartida(aSt)
	Local nX   := 0 as Numeric
	Local nY   := 0 as Numeric
	Local nI   := 0 as Numeric

	aSt[1] := {} as Array
	aSt[2] := {} as Array
	aSt[3] := 2
	aSt[4] := 0
	aSt[5] := 0
	aSt[6] := 1
	aSt[7] := 0
	aSt[9] := .F.
	aSt[10] := .F.
	// limpa obstaculos
	For nY := 1 To 20
		For nX := 1 To 60
			aSt[14][nY][nX] := .F.
		Next nX
	Next nY
	// cobra de 5 elos no centro, cabeca na direita, andando para a direita.
	// aSX/aSY sao rabo-primeiro: indice 1 = rabo, ultimo = cabeca ó
	// andar = aAdd do novo cabeca + aDel do rabo (aIns nao serve: o
	// advplc insere NIL em vez do valor)
	For nI := 0 To 4
		aAdd(aSt[1], 26 + nI)
		aAdd(aSt[2], 10)
	Next nI
	SobeNivel(aSt)
	PoeComida(aSt)
Return

/*/{Protheus.doc} SobeNivel
Garante o numero de obstaculos do nivel atual: (nivel-1)*3 blocos
internos, posicionados em celulas livres (tenta 200 vezes cada).
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function SobeNivel(aSt)
	Local nNivel := aSt[6] as Numeric
	Local nMeta  := (nNivel - 1) * 3 as Numeric
	Local nTot   := 0  as Numeric
	Local nY     := 0  as Numeric
	Local nX     := 0  as Numeric
	Local nT     := 0  as Numeric

	For nY := 1 To 20
		For nX := 1 To 60
			If aSt[14][nY][nX]
				nTot += 1
			EndIf
		Next nX
	Next nY
	While nTot < nMeta
		nY := Randomize(1, 21) as Numeric
		nX := Randomize(1, 61) as Numeric
		If !aSt[14][nY][nX] .And. !Ocupada(aSt, nX, nY)
			aSt[14][nY][nX] := .T.
			nTot += 1
		Else
			nT += 1
			If nT > 400
				Exit
			EndIf
		EndIf
	EndDo
Return

/*/{Protheus.doc} Ocupada
A celula (x,y) tem cobra ou comida?
@type function
@author Peder Munksgaard
@since 29/11/2026
@return logical
/*/
Static Function Ocupada(aSt, nX, nY)
	Local nI := 0 as Numeric

	If nX == aSt[12] .And. nY == aSt[13]
		Return .T.
	EndIf
	For nI := 1 To Len(aSt[1])
		If aSt[1][nI] == nX .And. aSt[2][nI] == nY
			Return .T.
		EndIf
	Next nI
Return .F.

/*/{Protheus.doc} PoeComida
Sorteia uma celula livre para o proximo diamante.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function PoeComida(aSt)
	Local nX   := 0 as Numeric
	Local nY   := 0 as Numeric
	Local nT   := 0 as Numeric
	Local lOk  := .F. as Logical

	While !lOk .And. nT <= 2000
		nY := Randomize(1, 21) as Numeric
		nX := Randomize(1, 61) as Numeric
		If !aSt[14][nY][nX] .And. !Ocupada(aSt, nX, nY)
			aSt[12] := nX
			aSt[13] := nY
			lOk := .T.
		EndIf
		nT += 1
	EndDo
Return

/*/{Protheus.doc} Rearma
Recalcula o intervalo do tick conforme nivel/comidas e agenda o
proximo movimento (SetTimer minimo e 100 ms).
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function Rearma(oApp, oPg, oHtml, aSt)
	Local nMs := 130 - (aSt[6] - 1) * 15 - aSt[7] * 2 as Numeric

	If nMs < 100
		nMs := 100
	EndIf
	If aSt[11] != 0
		oApp:KillTimer(aSt[11])
	EndIf
	aSt[11] := oApp:SetTimer(nMs, {|| Tick(oApp, oPg, oHtml, aSt)})
Return

/*/{Protheus.doc} Tick
Um passo do jogo: aplica a direcao pendente, anda um elo, testa
colisao (parede, obstaculo, cobra) e come o diamante se chegou.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function Tick(oApp, oPg, oHtml, aSt)
	Local nDir := aSt[3] as Numeric
	Local nNX  := 0 as Numeric
	Local nNY  := 0 as Numeric
	Local nI   := 0 as Numeric
	Local lCome := .F. as Logical
	Local aDX   := {0, 1, 0, -1} as Array
	Local aDY   := {-1, 0, 1, 0} as Array

	If aSt[9] .Or. aSt[10] .Or. aSt[11] == 0
		Return
	EndIf
	If aSt[4] != 0
		If aSt[4] != Oposto(nDir)
			nDir := aSt[4]
			aSt[3] := nDir
		EndIf
		aSt[4] := 0
	EndIf
	nNX := aSt[1][Len(aSt[1])] + aDX[nDir] as Numeric
	nNY := aSt[2][Len(aSt[2])] + aDY[nDir] as Numeric
	// come?
	If nNX == aSt[12] .And. nNY == aSt[13]
		lCome := .T.
	EndIf
	// parede
	If nNX < 1 .Or. nNX > 60 .Or. nNY < 1 .Or. nNY > 20
		FimJogo(oApp, aSt)
		Render(oPg, oHtml, aSt)
		Return
	EndIf
	// obstaculo interno
	If aSt[14][nNY][nNX]
		FimJogo(oApp, aSt)
		Render(oPg, oHtml, aSt)
		Return
	EndIf
	// corpo: se nao esta comendo, o rabo (indice 1) sai do caminho
	// e nao conta como colisao
	For nI := 1 To Len(aSt[1])
		If !lCome .And. nI == 1
			Loop
		EndIf
		If aSt[1][nI] == nNX .And. aSt[2][nI] == nNY
			FimJogo(oApp, aSt)
			Render(oPg, oHtml, aSt)
			Return
		EndIf
	Next nI
	// anda: novo cabeca no fim, rabo fora se nao comeu
	aAdd(aSt[1], nNX)
	aAdd(aSt[2], nNY)
	If lCome
		aSt[5] += 10 + aSt[6] * 5
		aSt[7] += 1
		If aSt[7] % 5 == 0
			aSt[6] += 1
			SobeNivel(aSt)
		EndIf
		PoeComida(aSt)
		Rearma(oApp, oPg, oHtml, aSt)
	Else
		aDel(aSt[1], 1)
		aDel(aSt[2], 1)
	EndIf
	Render(oPg, oHtml, aSt)
Return

/*/{Protheus.doc} FimJogo
Marca o fim, atualiza o recorde e desarma o timer.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function FimJogo(oApp, aSt)
	aSt[9] := .T.
	If aSt[5] > aSt[8]
		aSt[8] := aSt[5]
	EndIf
	If aSt[11] != 0
		oApp:KillTimer(aSt[11])
		aSt[11] := 0
	EndIf
Return

/*/{Protheus.doc} Oposto
Direcao contraria a nD (1<->3, 2<->4).
@type function
@author Peder Munksgaard
@since 29/11/2026
@return numeric
/*/
Static Function Oposto(nD)
	If nD == 1
		Return 3
	ElseIf nD == 3
		Return 1
	ElseIf nD == 2
		Return 4
	Else
		Return 2
	EndIf
Return

/*/{Protheus.doc} Tecla
OnKeyDown da pagina: setas/WASD viram direcao pendente, P pausa,
Enter recome√ßa apos o fim, Q/Esc sai.
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function Tecla(oApp, oPg, oHtml, aSt, cTecla)
	Local nD    := 0 as Numeric
	Local nBase := aSt[4] as Numeric

	If nBase == 0
		nBase := aSt[3] as Numeric
	EndIf
	If cTecla == "ArrowUp" .Or. cTecla == "W"
		nD := 1
	ElseIf cTecla == "ArrowRight" .Or. cTecla == "D"
		nD := 2
	ElseIf cTecla == "ArrowDown" .Or. cTecla == "S"
		nD := 3
	ElseIf cTecla == "ArrowLeft" .Or. cTecla == "A"
		nD := 4
	ElseIf cTecla == "P" .And. !aSt[9]
		aSt[10] := !aSt[10]
		Render(oPg, oHtml, aSt)
		Return
	ElseIf cTecla == "Enter" .And. aSt[9]
		NovaPartida(aSt)
		Rearma(oApp, oPg, oHtml, aSt)
		Render(oPg, oHtml, aSt)
		Return
	ElseIf cTecla == "Q" .Or. cTecla == "Escape"
		oApp:Close()
		Return
	Else
		Return
	EndIf
	If !aSt[9] .And. !aSt[10] .And. nD != nBase .And. nD != Oposto(nBase)
		aSt[4] := nD
	EndIf
Return

/*/{Protheus.doc} Render
Monta o HTML do quadro: cabecalho com score/nivel/recorde, arena 60x20
com borda ASCII e linha de ajuda. Cores via span (alimento dourado,
cabeca verde, corpo azul, obstaculo vermelho).
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
Static Function Render(oPg, oHtml, aSt)
	Local cCab  := "" as Character
	Local cHtml := "" as Character
	Local cTop  := "" as Character
	Local cRow  := "" as Character
	Local cCel  := " " as Character
	Local nY    := 0 as Numeric
	Local nX    := 0 as Numeric
	Local nI    := 0 as Numeric
	Local cSt   := "" as Character
	Local aG    := {} as Array
	Local aLinG := {} as Array
	Local cCh   := " " as Character

	// grade de chars 60x20: ' '=vazio '#'=obstaculo '*'=comida
	// 'o'=corpo '@'=cabeca ó montada uma vez por quadro
	For nY := 1 To 20
		aLinG := {} as Array
		For nX := 1 To 60
			If aSt[14][nY][nX]
				aAdd(aLinG, "#")
			ElseIf nX == aSt[12] .And. nY == aSt[13]
				aAdd(aLinG, "*")
			Else
				aAdd(aLinG, " ")
			EndIf
		Next nX
		aAdd(aG, aLinG)
	Next nY
	// cabeca = ultimo indice (ordem rabo-primeiro)
	For nI := 1 To Len(aSt[1])
		If nI == Len(aSt[1])
			aG[aSt[2][nI]][aSt[1][nI]] := "@"
		Else
			aG[aSt[2][nI]][aSt[1][nI]] := "o"
		EndIf
	Next nI

	cCab := " NIBBLES   Score: " + PadL(cValToChar(aSt[5]), 4, "0") + ;
		"   Nivel: " + cValToChar(aSt[6]) + ;
		"   Melhor: " + PadL(cValToChar(aSt[8]), 4, "0")
	If aSt[10]
		cCab += "   [PAUSADO]"
	EndIf
	If Len(cCab) < 64
		cCab += Replicate(" ", 64 - Len(cCab))
	EndIf
	cTop := "+" + Replicate("-", 60) + "+" + Chr(10)
	cHtml := "<pre>" + cCab + Chr(10) + cTop
	For nY := 1 To 20
		cRow := "|"
		For nX := 1 To 60
			cCh := aG[nY][nX] as Character
			If cCh == "*"
				cCel := "<span style='color:#ffd700'>*</span>"
			ElseIf cCh == "@"
				cCel := "<span style='color:#00ff88'>@</span>"
			ElseIf cCh == "o"
				cCel := "<span style='color:#6699ff'>o</span>"
			ElseIf cCh == "#"
				cCel := "<span style='color:#ff5555'>#</span>"
			Else
				cCel := " "
			EndIf
			cRow += cCel
		Next nX
		cRow += "|" + Chr(10)
		cHtml += cRow
	Next nY
	cHtml += cTop
	cSt := " Setas/WASD movem   P pausa   Q/Esc sai"
	If aSt[9]
		cSt := " FIM DE JOGO - Score: " + cValToChar(aSt[5]) + ;
			"   Enter: de novo   Q/Esc: sair"
	EndIf
	If Len(cSt) < 64
		cSt += Replicate(" ", 64 - Len(cSt))
	EndIf
	cHtml += cSt + "</pre>"
	oHtml:SetHtml(cHtml)
Return
