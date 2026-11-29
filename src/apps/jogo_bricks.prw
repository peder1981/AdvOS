/*/{Protheus.doc} jogo_bricks.prw
Breakout/Bricks em ASCII no <pre> do PoHtml (app de `advplc serve
--apps`). Raquete embaixo (setas ou A/D), bola com angulo na raquete,
tijolos de 4 linhas com vida multipla, 3 vidas, 5 fases (cada fase
acelera a bola), placar, pausa (P), sair (Q/Escape), game over e
tela de vitoria com ENTER para recomeçar.

Teclas chegam por PoPage:OnKeyDown; o loop e um SetTimer de 100ms.
Sem evento de keyup: cada keydown arma o movimento da raquete por
~800ms (aJ[17]); o auto-repeat do browser mantem andando enquanto a
tecla estiver pressionada.
@type file
@author Peder Munksgaard
@since 29/11/2026
/*/

#define FW        78
#define FH        20
#define BC        13
#define BR        4
#define BW        5
#define BH        2
#define BY0       1
#define PADW      9
#define PADY      18
#define MAXFASE   5
#define VIDA      3

/*/{Protheus.doc} Main
Monta app/pagina/html, estado do jogo, teclado e timer.
aJ: [1]oApp [2]oHtml [3]status [4]pontos [5]fase [6]vidas
    [7]raqueteX [8]bolaX [9]bolaY [10]vx [11]vy
    [12]dirRaquete [13]tijolos [14]tijolosRest [15]velocidade
    [16]tick [17]moveAte [18]timer [19]recorde
status: 1 joga, 2 serve, 3 pausa, 4 game over, 5 vitoria, 9 saiu
@type function
@author Peder Munksgaard
@since 29/11/2026
/*/
User Function Main()
	Local oApp := PoApp():New("Bricks")
	Local oPg  := PoPage():New(oApp, "Bricks")
	Local oHtml := PoHtml():New(oPg)
	Local aJ := {oApp, oHtml, 0, 0, 1, VIDA, Int((FW - PADW) / 2), 0, 0, ;
		0, 0, 0, {}, 0, 2.0, 0, 0, 0, 0} as Array

	oPg:OnKeyDown({|oSelf, cTecla| Tecla(oSelf, cTecla, aJ)})
	aJ[18] := oApp:SetTimer(100, {|| Tick(aJ)})
	NovoJogo(aJ)
	oApp:Activate()
Return

/*/{Protheus.doc} NovoJogo
Reinicia pontos/recorde e abre a fase 1.
@type function
@author Peder Munksgaard
@since 29/11/2026
@params aJ, array, estado do jogo
/*/
Static Function NovoJogo(aJ)
	aJ[4] := 0
	aJ[5] := 1
	aJ[6] := VIDA
	aJ[7] := Int((FW - PADW) / 2)
	aJ[12] := 0
	NovaFase(aJ)
Return

/*/{Protheus.doc} NovaFase
Monta a grade de tijolos da fase atual e deixa a bola na raquete.
Vida do tijolo = base da linha + bonus da fase (teto 5).
@type function
@author Peder Munksgaard
@since 29/11/2026
@params aJ, array, estado do jogo
/*/
Static Function NovaFase(aJ)
	Local aB   := {} as Array
	Local aR   := {} as Array
	Local aHp  := {3, 2, 2, 1} as Array
	Local nL   := aJ[5] as Numeric
	Local nI   := 0 as Numeric
	Local nJ   := 0 as Numeric
	Local nHp  := 0 as Numeric
	Local nTot := 0 as Numeric

	For nI := 1 To BR
		aR := {}
		For nJ := 1 To BC
			nHp := aHp[nI] + Min2(nL - 1, 2)
			If nHp > 5
				nHp := 5
			EndIf
			aAdd(aR, nHp)
			nTot++
		Next nJ
		aAdd(aB, aR)
	Next nI
	aJ[13] := aB
	aJ[14] := nTot
	aJ[15] := 2.0 + (nL - 1) * 0.15
	ServeBola(aJ)
Return

/*/{Protheus.doc} ServeBola
Status "servidor" (2): bola gruda na raquete ate SPACE/ENTER/seta.
@type function
@author Peder Munksgaard
@since 29/11/2026
@params aJ, array, estado do jogo
/*/
Static Function ServeBola(aJ)
	aJ[3] := 2
	aJ[7] := Max2(0, Min2(aJ[7], FW - PADW))
	aJ[8] := aJ[7] + PADW / 2
	aJ[9] := PADY - 0.6
	aJ[10] := 0
	aJ[11] := -aJ[15]
Return

/*/{Protheus.doc} Tick
Loop do SetTimer (100ms): avanca o estado e redesenha.
@type function
@author Peder Munksgaard
@since 29/11/2026
@params aJ, array, estado do jogo
/*/
Static Function Tick(aJ)
	aJ[16] += 1
	If aJ[3] == 1
		PassoJogo(aJ)
	ElseIf aJ[3] == 2
		PassoServe(aJ)
	EndIf
	Desenha(aJ)
Return

/*/{Protheus.doc} PassoServe
Raquete anda; bola acompanha o centro da raquete.
@type function
@author Peder Munksgaard
@since 29/11/2026
@params aJ, array, estado do jogo
/*/
Static Function PassoServe(aJ)
	MoveRaquete(aJ)
	aJ[8] := aJ[7] + PADW / 2
	aJ[9] := PADY - 0.6
Return

/*/{Protheus.doc} PassoJogo
Um tick de jogo: raquete e bola em sub-passos com colisao.
@type function
@author Peder Munksgaard
@since 29/11/2026
@params aJ, array, estado do jogo
/*/
Static Function PassoJogo(aJ)
	Local nBx  := aJ[8] as Numeric
	Local nBy  := aJ[9] as Numeric
	Local nVx  := aJ[10] as Numeric
	Local nVy  := aJ[11] as Numeric
	Local nSub := Int(Max2(Abs(nVx), Abs(nVy)) / 0.25) + 1
	Local nI   := 0 as Numeric

	MoveRaquete(aJ)
	// sub-passos de no max 0.25 celula para nao atravessar tijolos
	For nI := 1 To nSub
		If aJ[3] != 1
			Loop
		EndIf
		PassoBola(aJ, nBx, nBy, nVx / nSub, nVy / nSub)
		nBx := aJ[8] as Numeric
		nBy := aJ[9] as Numeric
		nVx := aJ[10] as Numeric
		nVy := aJ[11] as Numeric
	Next nI
Return

/*/{Protheus.doc} MoveRaquete
Desloca a raquete enquanto a janela armada pelo keydown durar.
@type function
@author Peder Munksgaard
@since 29/11/2026
@params aJ, array, estado do jogo
/*/
Static Function MoveRaquete(aJ)
	Local nTick := aJ[16] as Numeric
	Local nDir  := aJ[12] as Numeric

	If nTick > aJ[17] .Or. nDir == 0
		Return
	EndIf
	aJ[7] := Max2(0, Min2(aJ[7] + nDir * 2, FW - PADW))
Return

/*/{Protheus.doc} PassoBola
Move a bola por (dx,dy) e resolve paredes, tijolos e raquete.
@type function
@author Peder Munksgaard
@since 29/11/2026
@params aJ, array, estado do jogo
@params nBx,nBy, posicao atual; nDx,nDy, deslocamento do sub-passo
/*/
Static Function PassoBola(aJ, nBx, nBy, nDx, nDy)
	Local nX  := nBx + nDx as Numeric
	Local nY  := nBy + nDy as Numeric
	Local nVx := aJ[10] as Numeric
	Local nVy := aJ[11] as Numeric
	Local nCX := 0 as Numeric
	Local nCY := 0 as Numeric

	// paredes esquerda/direita
	If nX < 0
		nX := -nX
		nVx := Abs(nVx)
	ElseIf nX > FW - 1
		nX := 2 * (FW - 1) - nX
		nVx := -Abs(nVx)
	EndIf
	// parede do teto
	If nY < 0
		nY := -nY
		nVy := Abs(nVy)
	EndIf

	// tijolo na celula de destino? guarda a celula ANTES do rebate,
	// porque a posicao e rebobinada para a anterior no impacto
	nCX := Int(nX)
	nCY := Int(nY)
	If TijoloEm(aJ, nCX, nCY) > 0
		If nCY != Int(nBy) .And. nCX == Int(nBx)
			// entrou por cima/baixo
			nY := nBy
			nVy := -nVy
		ElseIf nCX != Int(nBx) .And. nCY == Int(nBy)
			// entrou pela lateral
			nX := nBx
			nVx := -nVx
		Else
			// quina: rebate o eixo dominante
			If Abs(nVy) >= Abs(nVx)
				nY := nBy
				nVy := -nVy
			Else
				nX := nBx
				nVx := -nVx
			EndIf
		EndIf
		DanoTijolo(aJ, nCX, nCY)
	ElseIf nVy > 0 .And. nY >= PADY - 0.3 .And. nY < PADY + 1 .And. ;
		nX >= aJ[7] - 0.4 .And. ;
		nX <= aJ[7] + PADW + 0.4
		// raquete: angulo pela posicao do impacto
		nY := PADY - 0.3
		RebateRaquete(aJ, nX)
	ElseIf nY >= PADY + 1.4
		// passou da raquete
		PerdeVida(aJ)
	EndIf

	aJ[8] := nX
	aJ[9] := nY
	aJ[10] := nVx
	aJ[11] := nVy
Return

/*/{Protheus.doc} TijoloEm
Vida do tijolo na celula (nCX,nCY); 0 = vazio/fora da grade.
Grade: 13 colunas de 5 celulas + 1 de vao (periodo 6), 4 linhas de
2 celulas comecando na linha BY0=1.
@type function
@author Peder Munksgaard
@since 29/11/2026
@return numeric, pontos de vida restantes (0 se vazio)
/*/
Static Function TijoloEm(aJ, nCX, nCY)
	Local nC   := 0 as Numeric
	Local nR   := 0 as Numeric
	Local nOff := 0 as Numeric
	Local aB   := aJ[13] as Array

	If nCX < 0 .Or. nCX >= FW .Or. nCY < BY0 .Or. nCY >= BY0 + BR * BH
		Return 0
	EndIf
	nC := Int(nCX / 6)
	nOff := nCX - nC * 6
	If nC >= BC .Or. nOff >= BW
		Return 0
	EndIf
	nR := Int((nCY - BY0) / BH)
	If nR >= BR
		Return 0
	EndIf
Return aB[nR + 1][nC + 1]

/*/{Protheus.doc} DanoTijolo
Aplica dano no tijolo da celula, pontua e confere fase limpa.
@type function
@author Peder Munksgaard
@since 29/11/2026
@params aJ, array, estado do jogo
@params nCX,nCY, numeric, celula do tijolo atingido
/*/
Static Function DanoTijolo(aJ, nCX, nCY)
	Local nC   := Int(nCX / 6) as Numeric
	Local nR   := Int((nCY - BY0) / BH) as Numeric
	Local aB   := aJ[13] as Array
	Local nPts := (BR - nR) * 10 + aJ[5] * 5
	Local nM   := 0 as Numeric

	aB[nR + 1][nC + 1] -= 1
	aJ[4] += nPts
	aJ[14] -= 1
	// velocidade +2% por tijolo, teto de 3.0 celulas/tick
	aJ[10] *= 1.02
	aJ[11] *= 1.02
	nM := Max2(Abs(aJ[10]), Abs(aJ[11]))
	If nM > 3.0
		aJ[10] := aJ[10] * 3.0 / nM
		aJ[11] := aJ[11] * 3.0 / nM
	EndIf
	If aJ[4] > aJ[19]
		aJ[19] := aJ[4]
	EndIf
	If aJ[14] <= 0
		ProximaFase(aJ)
	EndIf
Return

/*/{Protheus.doc} RebateRaquete
Bola quica na raquete; o angulo depende de onde ela pega.
@type function
@author Peder Munksgaard
@since 29/11/2026
@params aJ, array, estado do jogo
@params nX, numeric, posicao X da bola
/*/
Static Function RebateRaquete(aJ, nX)
	Local nOff := (nX - (aJ[7] + PADW / 2)) / (PADW / 2 + 0.4) as Numeric
	Local nSpd := aJ[15] as Numeric
	Local nVx  := 0 as Numeric
	Local nVy  := 0 as Numeric

	If nOff < -0.75
		nVx := -0.9 * nSpd
		nVy := -0.45 * nSpd
	ElseIf nOff < -0.25
		nVx := -0.6 * nSpd
		nVy := -0.8 * nSpd
	ElseIf nOff <= 0.25
		nVx := 0
		nVy := -nSpd
	ElseIf nOff <= 0.75
		nVx := 0.6 * nSpd
		nVy := -0.8 * nSpd
	Else
		nVx := 0.9 * nSpd
		nVy := -0.45 * nSpd
	EndIf
	aJ[10] := nVx
	aJ[11] := nVy
Return

/*/{Protheus.doc} PerdeVida
Bola caiu: perde vida ou game over.
@type function
@author Peder Munksgaard
@since 29/11/2026
@params aJ, array, estado do jogo
/*/
Static Function PerdeVida(aJ)
	aJ[6] -= 1
	If aJ[6] <= 0
		aJ[3] := 4
	Else
		ServeBola(aJ)
	EndIf
Return

/*/{Protheus.doc} ProximaFase
Fase limpa: proxima ou tela de vitoria.
@type function
@author Peder Munksgaard
@since 29/11/2026
@params aJ, array, estado do jogo
/*/
Static Function ProximaFase(aJ)
	aJ[5] += 1
	If aJ[5] > MAXFASE
		aJ[3] := 5
	Else
		NovaFase(aJ)
	EndIf
Return

/*/{Protheus.doc} Tecla
OnKeyDown: move raquete (arma janela de movimento), lanca bola,
pausa, sai, reinicia no fim de jogo.
@type function
@author Peder Munksgaard
@since 29/11/2026
@params oSelf, objeto da pagina; cTecla, string da tecla; aJ, estado
/*/
Static Function Tecla(oSelf, cTecla, aJ)
	Local oApp  := aJ[1] as Object
	Local nTick := aJ[16] as Numeric

	If cTecla == "Q" .Or. cTecla == "Escape"
		aJ[3] := 9
		If aJ[18] != 0
			oApp:KillTimer(aJ[18])
			aJ[18] := 0
		EndIf
		Desenha(aJ)
		Return
	EndIf
	If cTecla == "P"
		// pausa so em jogo (1) ou pausa (3); serve e telas finais ignoram
		If aJ[3] == 1
			aJ[3] := 3
		ElseIf aJ[3] == 3
			aJ[3] := 1
		EndIf
		If aJ[3] == 1 .Or. aJ[3] == 3
			Desenha(aJ)
		EndIf
		Return
	EndIf
	If (aJ[3] == 4 .Or. aJ[3] == 5) .And. cTecla == "Enter"
		NovoJogo(aJ)
		Desenha(aJ)
		Return
	EndIf
	If aJ[3] == 2 .And. (cTecla == "SPACE" .Or. cTecla == "Enter" .Or. ;
		cTecla == "ArrowUp")
		aJ[3] := 1
		aJ[10] := 0
		aJ[11] := -aJ[15]
		Desenha(aJ)
		Return
	EndIf
	If cTecla == "ArrowLeft" .Or. cTecla == "A"
		aJ[12] := -1
		aJ[17] := nTick + 8
	ElseIf cTecla == "ArrowRight" .Or. cTecla == "D"
		aJ[12] := 1
		aJ[17] := nTick + 8
	EndIf
Return

/*/{Protheus.doc} Desenha
Monta o <pre> 78x22: HUD, campo de 20 linhas, linha de status.
@type function
@author Peder Munksgaard
@since 29/11/2026
@params aJ, array, estado do jogo
/*/
Static Function Desenha(aJ)
	Local oHtml := aJ[2] as Object
	Local aG   := {} as Array
	Local nI   := 0 as Numeric
	Local nJ   := 0 as Numeric
	Local cRow := "" as Character
	Local cHud := "" as Character
	Local cMsg := "" as Character
	Local aR   := {} as Array

	// grade do campo: 20 linhas x 78 colunas de espaco
	// (linha montada em aR e anexada com aAdd: aG[n] := {} nao grava)
	For nI := 1 To FH
		aR := {}
		For nJ := 1 To FW
			aAdd(aR, " ")
		Next nJ
		aAdd(aG, aR)
	Next nI
	PintaTijolos(aG, aJ[13])
	PintaRaquete(aG, aJ[7])
	PintaBola(aG, aJ[8], aJ[9])

	cHud := "BRICKS  PONTOS " + PadL(cValToChar(aJ[4]), 6, "0") + ;
		"  FASE " + PadL(cValToChar(aJ[5]), 2, "0") + ;
		"  VIDAS " + cVidas(aJ[6]) + ;
		"  REC " + PadL(cValToChar(aJ[19]), 6, "0")
	cHud += Space(Max2(0, FW - Len(cHud)))
	If Len(cHud) > FW
		cHud := SubStr(cHud, 1, FW)
	EndIf

	cMsg := MsgRodape(aJ[3])

	cRow := "<pre>" + cHud + Chr(10)
	For nI := 1 To FH
		cRow += Linha(aG, nI) + Chr(10)
	Next nI
	cRow += cMsg + "</pre>"
	oHtml:SetHtml(cRow)
Return

/*/{Protheus.doc} Linha
Concatena uma linha da grade em string.
@type function
@params aG, array 2D; nI, numeric, linha (1..FH)
@return character, 78 chars
/*/
Static Function Linha(aG, nI)
	Local aR   := aG[nI] as Array
	Local cRet := "" as Character
	Local nJ   := 0 as Numeric

	For nJ := 1 To FW
		cRet += aR[nJ] as Character
	Next nJ
Return cRet

/*/{Protheus.doc} PintaTijolos
Desenha tijolos vivos nas duas celulas de altura de cada linha.
@type function
@params aG, array 2D do campo; aB, array, grade de vidas
/*/
Static Function PintaTijolos(aG, aB)
	Local nI  := 0 as Numeric
	Local nJ  := 0 as Numeric
	Local nR  := 0 as Numeric
	Local nC  := 0 as Numeric
	Local nX  := 0 as Numeric
	Local nY  := 0 as Numeric
	Local nHp := 0 as Numeric
	Local cCh := " " as Character
	Local aR  := {} as Array

	For nI := 1 To BR
		For nJ := 1 To BC
			nHp := aB[nI][nJ] as Numeric
			If nHp <= 0
				Loop
			EndIf
			cCh := CharTijolo(nHp)
			nX := (nJ - 1) * 6
			For nY := BY0 + (nI - 1) * BH TO BY0 + (nI - 1) * BH + BH - 1
				aR := aG[nY + 1] as Array
				For nC := nX TO nX + BW - 1
					aR[nC + 1] := cCh
				Next nC
			Next nY
		Next nJ
	Next nI
Return

/*/{Protheus.doc} CharTijolo
Caractere do tijolo conforme a vida restante.
@type function
@return character
/*/
Static Function CharTijolo(nHp)
	If nHp >= 4
		Return "@"
	ElseIf nHp == 3
		Return "#"
	ElseIf nHp == 2
		Return "="
	EndIf
Return "-"

/*/{Protheus.doc} PintaRaquete
Desenha a raquete ('#') na linha PADY.
@type function
@params aG, array 2D; nX, numeric, coluna inicial
/*/
Static Function PintaRaquete(aG, nX)
	Local aR := aG[PADY + 1] as Array
	Local nI := 0 as Numeric
	Local nC := Max2(0, Min2(Int(nX), FW - PADW)) as Numeric

	For nI := 0 To PADW - 1
		aR[nC + nI + 1] := "#"
	Next nI
Return

/*/{Protheus.doc} PintaBola
Desenha a bola ('o') se estiver dentro do campo.
@type function
@params aG, array 2D; nX,nY, numeric, posicao
/*/
Static Function PintaBola(aG, nX, nY)
	Local nCx := Int(nX) as Numeric
	Local nCy := Int(nY) as Numeric
	Local aR  := {} as Array

	If nCx >= 0 .And. nCx < FW .And. nCy >= 0 .And. nCy < FH
		aR := aG[nCy + 1] as Array
		aR[nCx + 1] := "o"
	EndIf
Return

/*/{Protheus.doc} cVidas
String de vidas: "x x x".
@type function
@return character
/*/
Static Function cVidas(nV)
	Local cRet := "" as Character
	Local nI   := 0 as Numeric

	For nI := 1 To nV
		If nI > 1
			cRet += " "
		EndIf
		cRet += "x"
	Next nI
Return cRet

/*/{Protheus.doc} MsgRodape
Texto da linha de status conforme o estado do jogo.
@type function
@return character
/*/
Static Function MsgRodape(nSt)
	If nSt == 1
		Return "P pausa   Q sai   A/D ou setas movem a raquete"
	ElseIf nSt == 2
		Return "ESPACE, ENTER ou SETA PARA CIMA lanca a bola"
	ElseIf nSt == 3
		Return "*** PAUSADO ***   P continua   Q sai"
	ElseIf nSt == 4
		Return "FIM DE JOGO - ENTER recomeca   Q sai"
	ElseIf nSt == 5
		Return "VOCE VENCEU O BRICKS! - ENTER volta ao inicio   Q sai"
	ElseIf nSt == 9
		Return "Tchau! Feche a janela."
	EndIf
Return ""

/*/{Protheus.doc} PadL
Alinha texto a esquerda completando com cFill ate nTam.
@type function
@return character
/*/
Static Function PadL(cTxt, nTam, cFill)
	Local cRet := AllTrim(cValToChar(cTxt)) as Character

	While Len(cRet) < nTam
		cRet := cFill + cRet
	EndDo
Return cRet

/*/{Protheus.doc} Min2/Max2
Minimo/Maximo locais (sem depender de Min/Max do runtime).
@type function
@return numeric
/*/
Static Function Min2(a, b)
	If a < b
		Return a
	EndIf
Return b

Static Function Max2(a, b)
	If a > b
		Return a
	EndIf
Return b
