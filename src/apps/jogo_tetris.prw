/*/{Protheus.doc} jogo_tetris.prw
Tetris classico (app de `advplc serve --apps`): poco de 10x20, 7
pecas (I,O,T,S,Z,J,L) com rotacao simples em caixa 4x4, soft drop
(seta baixo), hard drop (espaco), pausa (P) e sair (Q/Esc). Tabuleiro
renderizado via PoHtml num <pre> com spans coloridos por peca; painel
lateral com proxima peca, pontos, linhas, nivel e recorde. O laco do
jogo e um SetTimer de 100ms; teclas chegam por PoPage:OnKeyDown.
@type file
@author Peder Munksgaard
@since 29/11/2026
/*/

User Function Main()
	Local oApp  := PoApp():New("Tetris")
	Local oPg   := PoPage():New(oApp, "Tetris")
	Local oHtml := PoHtml():New(oPg)
	Local aJ    := NovoJogo(MontaPecas()) as Array

	oPg:OnKeyDown({|oSelf, cTecla| Tecla(oApp, oHtml, aJ, cTecla)})
	oApp:SetTimer(100, {|| Tick(oHtml, aJ)})
	Render(oHtml, aJ)
	oApp:Activate()
Return

/*/{Protheus.doc} MontaPecas
Gera a tabela de rotacoes: aPecas[tipo][rot] = 4 offsets {dr,dc}.
Tipos 1..7 = I,O,T,S,Z,J,L. Cada peca nasce com 4 rotacoes de 90 graus
em caixa 4x4, normalizadas para o canto (sem wall kick alem de +/-2).
@type function
@author Peder Munksgaard
@since 29/11/2026
@return array, tabela de pecas
/*/
Static Function MontaPecas()
	Local aPecas := {} as Array

	aAdd(aPecas, GeraRot({{1,0},{1,1},{1,2},{1,3}})) // I
	aAdd(aPecas, GeraRot({{1,1},{1,2},{2,1},{2,2}})) // O
	aAdd(aPecas, GeraRot({{0,1},{1,0},{1,1},{1,2}})) // T
	aAdd(aPecas, GeraRot({{1,0},{1,1},{2,1},{2,2}})) // S
	aAdd(aPecas, GeraRot({{0,1},{0,2},{1,0},{1,1}})) // Z
	aAdd(aPecas, GeraRot({{0,0},{1,0},{1,1},{1,2}})) // J
	aAdd(aPecas, GeraRot({{0,2},{1,0},{1,1},{1,2}})) // L
Return aPecas

/*/{Protheus.doc} GeraRot
As 4 rotacoes (0..3) de uma peca base: rotacao horaria (r,c)->(c,3-r)
na caixa 4x4, renormalizada para offset minimo zero.
@type function
@author Peder Munksgaard
@since 29/11/2026
@param aBase, array, offsets {dr,dc} da rotacao 0
@return array, {rot0, rot1, rot2, rot3}
/*/
Static Function GeraRot(aBase)
	Local aRet  := {} as Array
	Local aCur  := CopiaOffs(aBase) as Array
	Local nI    := 0 as Numeric

	For nI := 1 To 4
		aAdd(aRet, aCur)
		aCur := RotCW(aCur)
	Next nI
Return aRet

/*/{Protheus.doc} CopiaOffs
Copia rasa de um array de offsets (os pares {dr,dc} sao recriados).
@type function
@author Peder Munksgaard
@since 29/11/2026
@return array, copia dos offsets
/*/
Static Function CopiaOffs(aOffs)
	Local aRet := {} as Array
	Local aOff := {} as Array
	Local nI   := 0 as Numeric

	For nI := 1 To Len(aOffs)
		aOff := aOffs[nI] as Array
		aAdd(aRet, {aOff[1], aOff[2]})
	Next nI
Return aRet

/*/{Protheus.doc} RotCW
Rotaciona offsets 90 graus no sentido horario dentro da caixa 4x4 e
renormaliza (subtrai o minimo de linha e coluna).
@type function
@author Peder Munksgaard
@since 29/11/2026
@param aOffs, array, offsets atuais
@return array, offsets rotacionados
/*/
Static Function RotCW(aOffs)
	Local aTmp   := {} as Array
	Local aRet   := {} as Array
	Local aOff   := {} as Array
	Local nDrMin := 99 as Numeric
	Local nDcMin := 99 as Numeric
	Local nR     := 0 as Numeric
	Local nC     := 0 as Numeric
	Local nI     := 0 as Numeric

	For nI := 1 To Len(aOffs)
		aOff := aOffs[nI] as Array
		aAdd(aTmp, {aOff[2], 3 - aOff[1]})
	Next nI
	For nI := 1 To Len(aTmp)
		If aTmp[nI][1] < nDrMin
			nDrMin := aTmp[nI][1]
		EndIf
		If aTmp[nI][2] < nDcMin
			nDcMin := aTmp[nI][2]
		EndIf
	Next nI
	For nI := 1 To Len(aTmp)
		aAdd(aRet, {aTmp[nI][1] - nDrMin, aTmp[nI][2] - nDcMin})
	Next nI
Return aRet

/*/{Protheus.doc} NovoJogo
Estado inicial: tabuleiro vazio, status "J" (jogo), contadores zerados.
Chama Spawna para sortear a primeira peca.
@type function
@author Peder Munksgaard
@since 29/11/2026
@param aPecas, array, tabela de rotacoes (MontaPecas)
@return array, estado do jogo
/*/
Static Function NovoJogo(aPecas)
	Local aJ := {} as Array

	aAdd(aJ, NovoTab())          // 1 tabuleiro 20x10
	aAdd(aJ, 0)                  // 2 tipo da peca atual (1..7)
	aAdd(aJ, 0)                  // 3 rotacao atual (0..3)
	aAdd(aJ, 3)                  // 4 px (coluna do canto da caixa 4x4)
	aAdd(aJ, 0)                  // 5 py (linha do canto da caixa 4x4)
	aAdd(aJ, RANDOMIZE(1,7))     // 6 proxima peca
	aAdd(aJ, 0)                  // 7 pontos
	aAdd(aJ, 0)                  // 8 linhas
	aAdd(aJ, 1)                  // 9 nivel
	aAdd(aJ, "J")                // 10 status: J=jogo P=pausa F=fim
	aAdd(aJ, 0)                  // 11 acumulador de gravidade (ms)
	aAdd(aJ, 0)                  // 12 recorde
	aAdd(aJ, "")                 // 13 ultimo HTML enviado
	aAdd(aJ, aPecas)             // 14 tabela de pecas/rotacoes
	aAdd(aJ, 800)                // 15 intervalo de queda (ms)
	aAdd(aJ, .T.)                // 16 sujo: precisa redesenhar
	Spawna(aJ)
Return aJ

/*/{Protheus.doc} NovoTab
Tabuleiro vazio: 20 linhas de 10 celulas " ".
@type function
@author Peder Munksgaard
@since 29/11/2026
@return array, 20x10
/*/
Static Function NovoTab()
	Local aTab := {} as Array
	Local nR   := 0 as Numeric

	For nR := 1 To 20
		aAdd(aTab, NovaLinha())
	Next nR
Return aTab

/*/{Protheus.doc} NovaLinha
Uma linha vazia do tabuleiro (10 celulas).
@type function
@author Peder Munksgaard
@since 29/11/2026
@return array, 10 celulas " "
/*/
Static Function NovaLinha()
	Local aLin := {} as Array
	Local nC   := 0 as Numeric

	For nC := 1 To 10
		aAdd(aLin, " ")
	Next nC
Return aLin

/*/{Protheus.doc} Spawna
Promove a proxima peca para atual, sorteia a seguinte e posiciona no
topo. Se a posicao inicial colide, o jogo acaba (status "F").
@type function
@author Peder Munksgaard
@since 29/11/2026
@param aJ, array, estado do jogo
/*/
Static Function Spawna(aJ)
	aJ[2] := aJ[6]
	aJ[6] := RANDOMIZE(1,7)
	aJ[3] := 0
	aJ[4] := 3
	aJ[5] := 0
	If CanPlace(aJ, aJ[4], aJ[5], aJ[3])
		aJ[10] := "J"
	Else
		aJ[10] := "F"
		If aJ[7] > aJ[12]
			aJ[12] := aJ[7]
		EndIf
	EndIf
	// peca nova invalida o ghost/preview â€” redesenhar
	aJ[16] := .T.
Return

/*/{Protheus.doc} CanPlace
A peca do tipo/rotacao dados cabe na posicao (px,py)? Coords em
cÃ©lulas 0-based; linhas acima de 0 nao colidem (spawn parcialmente
fora do poco).
@type function
@author Peder Munksgaard
@since 29/11/2026
@param aJ, array, estado
@param nPx, numeric, coluna do canto da caixa 4x4
@param nPy, numeric, linha do canto da caixa 4x4
@param nRot, numeric, rotacao 0..3
@return logical
/*/
Static Function CanPlace(aJ, nPx, nPy, nRot)
	Local aRot := aJ[14][aJ[2]][nRot + 1] as Array
	Local aOff := {} as Array
	Local aLin := {} as Array
	Local nR   := 0 as Numeric
	Local nC   := 0 as Numeric
	Local nI   := 0 as Numeric

	For nI := 1 To Len(aRot)
		aOff := aRot[nI] as Array
		nR := nPy + aOff[1]
		nC := nPx + aOff[2]
		If nC < 0 .Or. nC >= 10 .Or. nR >= 20
			Return .F.
		EndIf
		If nR >= 0
			aLin := aJ[1][nR + 1] as Array
			If aLin[nC + 1] != " "
				Return .F.
			EndIf
		EndIf
	Next nI
Return .T.

/*/{Protheus.doc} MovePeca
Tenta mover a peca atual por (dx,dy) celulas. Sucesso marca sujo.
@type function
@author Peder Munksgaard
@since 29/11/2026
@param aJ, array, estado
@param nDx, numeric, -1/0/1 coluna
@param nDy, numeric, 0/1 linha
@return logical
/*/
Static Function MovePeca(aJ, nDx, nDy)
	If CanPlace(aJ, aJ[4] + nDx, aJ[5] + nDy, aJ[3])
		aJ[4] += nDx
		aJ[5] += nDy
		aJ[16] := .T.
		Return .T.
	EndIf
Return .F.

/*/{Protheus.doc} GiraPeca
Rotaciona a peca 90 graus horario com kicks simples em x
(0,-1,+1,-2,+2). So para peca atual.
@type function
@author Peder Munksgaard
@since 29/11/2026
@param aJ, array, estado
@return logical
/*/
Static Function GiraPeca(aJ)
	Local aKick := {0, -1, 1, -2, 2} as Array
	Local nRot  := MOD(aJ[3] + 1, 4) as Numeric
	Local nPx   := 0 as Numeric
	Local nI    := 0 as Numeric

	For nI := 1 To Len(aKick)
		nPx := aJ[4] + aKick[nI]
		If CanPlace(aJ, nPx, aJ[5], nRot)
			aJ[4] := nPx
			aJ[3] := nRot
			aJ[16] := .T.
			Return .T.
		EndIf
	Next nI
Return .F.

/*/{Protheus.doc} CaiPeca
Desce a peca ate o fundo (hard drop). Retorna quantas celulas caiu.
Nao trava: quem chama decide (espaco trava na hora, tecla nao).
@type function
@author Peder Munksgaard
@since 29/11/2026
@param aJ, array, estado
@return numeric, celulas percorridas
/*/
Static Function CaiPeca(aJ)
	Local nCaiu := 0 as Numeric

	While MovePeca(aJ, 0, 1)
		nCaiu += 1
	EndDo
Return nCaiu

/*/{Protheus.doc} TravaPeca
Grava as 4 celulas da peca no tabuleiro, limpa linhas cheias e ja
spawna a proxima. Chamado quando a peca nao desce mais.
@type function
@author Peder Munksgaard
@since 29/11/2026
@param aJ, array, estado
/*/
Static Function TravaPeca(aJ)
	Local cLetra := SubStr("IOTSZJL", aJ[2], 1) as Character
	Local aRot   := aJ[14][aJ[2]][aJ[3] + 1] as Array
	Local aOff   := {} as Array
	Local aLin   := {} as Array
	Local nR     := 0 as Numeric
	Local nC     := 0 as Numeric
	Local nI     := 0 as Numeric

	For nI := 1 To Len(aRot)
		aOff := aRot[nI] as Array
		nR := aJ[5] + aOff[1]
		nC := aJ[4] + aOff[2]
		If nR >= 0 .And. nR < 20 .And. nC >= 0 .And. nC < 10
			aLin := aJ[1][nR + 1] as Array
			aLin[nC + 1] := cLetra
		EndIf
	Next nI
	LimpaLinhas(aJ)
	Spawna(aJ)
	// aJ[10] pode ter virado "F" dentro de Spawna; pontos/recorde
	// ja foram atualizados por LimpaLinhas
	If aJ[10] == "F" .And. aJ[7] > aJ[12]
		aJ[12] := aJ[7]
	EndIf
	Return

/*/{Protheus.doc} LimpaLinhas
Remove as linhas cheias (novas entram no topo), pontua
40/100/300/1200 x nivel e sobe o nivel a cada 10 linhas.
@type function
@author Peder Munksgaard
@since 29/11/2026
@param aJ, array, estado
/*/
Static Function LimpaLinhas(aJ)
	Local aTab    := aJ[1] as Array
	Local aCheio  := {} as Array
	Local aNovo   := {} as Array
	Local aLin    := {} as Array
	Local aPts    := {0, 40, 100, 300, 1200} as Array
	Local nR      := 0 as Numeric
	Local nC      := 0 as Numeric
	Local nFull   := 0 as Numeric
	Local cOk     := .F. as Logical

	For nR := 1 To 20
		cOk := .T.
		For nC := 1 To 10
			aLin := aTab[nR] as Array
			If aLin[nC] == " "
				cOk := .F.
			EndIf
		Next nC
		aAdd(aCheio, cOk)
	Next nR
	For nR := 1 To 20
		If aCheio[nR]
			nFull += 1
		EndIf
	Next nR
	If nFull == 0
		Return
	EndIf
	For nR := 1 To nFull
		aAdd(aNovo, NovaLinha())
	Next nR
	For nR := 1 To 20
		If !aCheio[nR]
			aAdd(aNovo, aTab[nR])
		EndIf
	Next nR
	aJ[1] := aNovo
	aJ[7] += aPts[nFull + 1] * aJ[9]
	aJ[8] += nFull
	aJ[9] := 1 + Int(aJ[8] / 10)
	aJ[15] := Max(60, 800 - (aJ[9] - 1) * 70)
	If aJ[7] > aJ[12]
		aJ[12] := aJ[7]
	EndIf
	Return

/*/{Protheus.doc} Tick
Laco do jogo (SetTimer 100ms — minimo da API): so age com status "J".
Acumula ms e desce a peca no intervalo do nivel; se nao desce, trava.
@type function
@author Peder Munksgaard
@since 29/11/2026
@param oHtml, object, PoHtml do tabuleiro
@param aJ, array, estado do jogo
/*/
Static Function Tick(oHtml, aJ)
	If aJ[10] != "J"
		Return
	EndIf
	aJ[11] += 100
	If aJ[11] >= aJ[15]
		aJ[11] -= aJ[15]
		If !MovePeca(aJ, 0, 1)
			TravaPeca(aJ)
		EndIf
	EndIf
	Render(oHtml, aJ)
Return

/*/{Protheus.doc} Tecla
OnKeyDown da pagina: setas movem/soft drop, ESPACO hard drop, cima/X
gira, P pausa, Q/Esc sai, ENTER no fim recomeÃ§a.
@type function
@author Peder Munksgaard
@since 29/11/2026
@param oApp, object, PoApp
@param oHtml, object, PoHtml
@param aJ, array, estado do jogo
@param cTecla, character, tecla (ver contrato do OnKeyDown)
/*/
Static Function Tecla(oApp, oHtml, aJ, cTecla)
	Local nCaiu := 0 as Numeric

	If aJ[10] == "F"
		If cTecla == "Enter"
			Reinicia(aJ)
			Render(oHtml, aJ)
		ElseIf cTecla == "Escape" .Or. cTecla == "Q"
			oApp:Close()
		EndIf
		Return
	EndIf
	If cTecla == "Escape" .Or. cTecla == "Q"
		oApp:Close()
		Return
	EndIf
	If cTecla == "P"
		If aJ[10] == "J"
			aJ[10] := "P"
		ElseIf aJ[10] == "P"
			aJ[10] := "J"
		EndIf
		aJ[16] := .T.
		Render(oHtml, aJ)
		Return
	EndIf
	If aJ[10] == "P"
		Return
	EndIf
	If cTecla == "ArrowLeft"
		MovePeca(aJ, -1, 0)
	ElseIf cTecla == "ArrowRight"
		MovePeca(aJ, 1, 0)
	ElseIf cTecla == "ArrowDown"
		If MovePeca(aJ, 0, 1)
			aJ[7] += 1
			If aJ[7] > aJ[12]
				aJ[12] := aJ[7]
			EndIf
		Else
			TravaPeca(aJ)
		EndIf
	ElseIf cTecla == "SPACE"
		nCaiu := CaiPeca(aJ)
		aJ[7] += nCaiu * 2
		If aJ[7] > aJ[12]
			aJ[12] := aJ[7]
		EndIf
		TravaPeca(aJ)
	ElseIf cTecla == "ArrowUp" .Or. cTecla == "X"
		GiraPeca(aJ)
	EndIf
	Render(oHtml, aJ)
Return

/*/{Protheus.doc} Reinicia
Novo jogo no mesmo estado (Enter apos game over): copia os campos do
novo estado sobre aJ para nao quebrar as closures do timer/teclas.
@type function
@author Peder Munksgaard
@since 29/11/2026
@param aJ, array, estado do jogo
/*/
Static Function Reinicia(aJ)
	Local aNovo := NovoJogo(aJ[14]) as Array
	Local nRec  := aJ[12] as Numeric
	Local nI    := 0 as Numeric

	For nI := 1 To Len(aNovo)
		aJ[nI] := aNovo[nI]
	Next nI
	If nRec > aJ[12]
		aJ[12] := nRec
	EndIf
Return

/*/{Protheus.doc} CorHex
Cor da peca por letra (I,O,T,S,Z,J,L) em hexadecimal p/ style CSS.
@type function
@author Peder Munksgaard
@since 29/11/2026
@param cLetra, character, letra da peca
@return character, "#rrggbb"
/*/
Static Function CorHex(cLetra)
	If cLetra == "I"
		Return "#22d3ee"
	ElseIf cLetra == "O"
		Return "#facc15"
	ElseIf cLetra == "T"
		Return "#c084fc"
	ElseIf cLetra == "S"
		Return "#4ade80"
	ElseIf cLetra == "Z"
		Return "#f87171"
	ElseIf cLetra == "J"
		Return "#60a5fa"
	ElseIf cLetra == "L"
		Return "#fb923c"
	EndIf
Return "#ffffff"

/*/{Protheus.doc} Cobre
A celula (nR0,nC0) 0-based esta coberta por algum offset da peca na
posicao/rotacao dada? Retorna .T./.F.
@type function
@author Peder Munksgaard
@since 29/11/2026
@return logical
/*/
Static Function Cobre(aJ, nR0, nC0, nPx, nPy, nRot)
	Local aRot := aJ[14][aJ[2]][nRot + 1] as Array
	Local aOff := {} as Array
	Local nI   := 0 as Numeric

	For nI := 1 To Len(aRot)
		aOff := aRot[nI] as Array
		If nPy + aOff[1] == nR0 .And. nPx + aOff[2] == nC0
			Return .T.
		EndIf
	Next nI
Return .F.

/*/{Protheus.doc} CelulaHtml
HTML de uma celula 4 chars de largura: vazia = 4 espacos; peca =
letra repetida 4x dentro de span colorido; ghost = "####" com opacidade.
@type function
@author Peder Munksgaard
@since 29/11/2026
@return character
/*/
Static Function CelulaHtml(cLetra, cModo, cCor)
	If cModo == "vazia"
		Return "    "
	ElseIf cModo == "ghost"
		Return '<span style="color:' + cCor + ';opacity:.30">####</span>'
	EndIf
	Return '<span style="color:' + cCor + '">' + Replicate(cLetra, 4) + '</span>'

/*/{Protheus.doc} LinhaSobre
Linha do tabuleiro com texto centralizado sobrescrevendo as celulas
(game over / pausa). nLarg = 40 chars internos.
@type function
@author Peder Munksgaard
@since 29/11/2026
@return character, linha de 42 chars com bordas
/*/
Static Function LinhaSobre(cTxt)
	Local nEsp := Int((40 - Len(cTxt)) / 2) as Numeric
	Local cLin := "|" as Character

	If nEsp < 0
		nEsp := 0
	EndIf
	cLin += Replicate(" ", nEsp) + cTxt
	cLin += Replicate(" ", 40 - Len(cLin) + 1)
	cLin += "|"
Return cLin

/*/{Protheus.doc} Render
Monta o HTML do <pre> (tabuleiro 42 cols + painel lateral ~36) e
chama SetHtml so quando o estado ficou sujo.
@type function
@author Peder Munksgaard
@since 29/11/2026
@param oHtml, object, PoHtml
@param aJ, array, estado do jogo
/*/
Static Function Render(oHtml, aJ)
	Local aBL    := {} as Array
	Local aLado  := {} as Array
	Local aRotG  := aJ[14][aJ[6]][1] as Array
	Local aOff   := {} as Array
	Local aLin   := {} as Array
	Local cHtml  := "" as Character
	Local cLin   := "" as Character
	Local cLetra := "" as Character
	Local cCor   := "" as Character
	Local cModo  := "" as Character
	Local nR     := 0 as Numeric
	Local nC     := 0 as Numeric
	Local nI     := 0 as Numeric
	Local nG     := 0 as Numeric
	Local nGy    := 0 as Numeric
	Local cNum   := "" as Character

	If !aJ[16]
		Return
	EndIf
	aJ[16] := .F.

	// ghost: quantas celulas a peca atual ainda desce
	nG := 0
	While CanPlace(aJ, aJ[4], aJ[5] + nG + 1, aJ[3])
		nG += 1
	EndDo
	nGy := aJ[5] + nG

	// linhas do tabuleiro: 1=topo, 2..21=linhas, 22=base
	aAdd(aBL, "+" + Replicate("-", 40) + "+")
	For nR := 0 To 19
		cLin := "|"
		For nC := 0 To 9
			cLetra := " "
			aLin := aJ[1][nR + 1] as Array
			If aLin[nC + 1] != " "
				cLetra := aLin[nC + 1]
				cModo := "solida"
			ElseIf Cobre(aJ, nR, nC, aJ[4], aJ[5], aJ[3])
				cLetra := SubStr("IOTSZJL", aJ[2], 1)
				cModo := "solida"
			ElseIf nG > 0 .And. Cobre(aJ, nR, nC, aJ[4], nGy, aJ[3])
				cLetra := SubStr("IOTSZJL", aJ[2], 1)
				cModo := "ghost"
			Else
				cModo := "vazia"
			EndIf
			cCor := CorHex(cLetra)
			cLin += CelulaHtml(cLetra, cModo, cCor)
		Next nC
		cLin += "|"
		aAdd(aBL, cLin)
	Next nR
	aAdd(aBL, "+" + Replicate("-", 40) + "+")

	// overlays de texto sobre o tabuleiro
	If aJ[10] == "F"
		aBL[11] := LinhaSobre(" GAME OVER ")
		aBL[12] := LinhaSobre("ENTER: NOVA  Q: SAIR")
	ElseIf aJ[10] == "P"
		aBL[11] := LinhaSobre(" *** PAUSADO *** ")
	EndIf

	// painel lateral (36 cols)
	For nI := 1 To 22
		aAdd(aLado, "")
	Next nI
	aLado[1]  := " TETRIS"
	aLado[3]  := " PROXIMA"
	For nR := 0 To 3
		cLin := "  |"
		For nC := 0 To 3
			cLetra := " "
			cModo := "vazia"
			For nI := 1 To Len(aRotG)
				aOff := aRotG[nI] as Array
				If aOff[1] == nR .And. aOff[2] == nC
					cLetra := SubStr("IOTSZJL", aJ[6], 1)
					cModo := "solida"
				EndIf
			Next nI
			If cModo == "solida"
				cLin += '<span style="color:' + CorHex(cLetra) + '">##</span>'
			Else
				cLin += "  "
			EndIf
		Next nC
		cLin += "|"
		aLado[4 + nR] := cLin
	Next nR
	cNum := PadL(cValToChar(aJ[7]), 6, "0")
	aLado[9]  := " PONTOS " + cNum
	cNum := PadL(cValToChar(aJ[8]), 4, "0")
	aLado[10] := " LINHAS " + cNum
	cNum := PadL(cValToChar(aJ[9]), 2, "0")
	aLado[11] := " NIVEL " + cNum
	cNum := PadL(cValToChar(aJ[12]), 6, "0")
	aLado[12] := " RECORDE " + cNum
	aLado[14] := " MOV: setas"
	aLado[15] := " BAIXO: soft drop"
	aLado[16] := " GIRA: cima/X"
	aLado[17] := " CAI: ESPACO"
	aLado[18] := " PAUSA: P"
	aLado[19] := " SAIR: Q/Esc"
	If aJ[10] == "F"
		aLado[21] := " *** FIM DE JOGO ***"
		aLado[22] := " ENTER: nova  Q: sai"
	ElseIf aJ[10] == "P"
		aLado[21] := " *** PAUSADO ***"
	EndIf

	cHtml := "<pre>" + Chr(10)
	For nI := 1 To 22
		// linhas com span HTML nao podem ser truncadas pelo PadR —
		// Len() conta bytes da tag e cortaria o markup no meio
		If At("<", aLado[nI]) > 0
			cLin := aLado[nI]
		Else
			cLin := PadR(aLado[nI], 36, " ")
		EndIf
		cHtml += aBL[nI] + " " + cLin + Chr(10)
	Next nI
	cHtml += "</pre>"

	aJ[13] := cHtml
	oHtml:SetHtml(cHtml)
Return
