/*/{Protheus.doc} jogo_gorila.prw
Gorila (app de `advplc serve --apps`): o classico de QBasic - dois
gorilas em predios nas pontas opostas de um ceu com vento. O jogador
da vez escolhe ANGULO (setas esq/dir) e FORCA (setas cima/baixo);
Enter ou Espaco lanca a banana. Ela sobe em parabola, sofre o vento
do turno e quica em predios e no chao; acertar o gorila inimigo (ou
cair a ate 4 colunas dele) tira HP. Primeiro a zerar o HP vence;
Enter comeca a proxima rodada.

Controles: Left/Right = angulo, Up/Down = forca, Enter/Espaco =
arremessar, P = pausa, Q/Esc = sair. Dois jogadores no mesmo teclado.

Tabuleiro ASCII 76x22 em PoHtml (<pre>) com a trajetoria prevista
(pontos '.') durante a mira. Fisica em celulas: y para baixo,
gravidade 0.02 cel/tick^2, tick de 50 ms.
@type file
@author Peder Munksgaard
@since 29/11/2026
/*/

User Function Main()
	Local oApp  := PoApp():New("Gorila")
	Local oPg   := PoPage():New(oApp, "Gorila")
	Local oHtml := PoHtml():New(oPg, "<pre>carregando...</pre>")
	Local aJ    := NovoJogo() as Array
	Randomize()
	oPg:OnKeyDown({|oSelf, cTecla| Tecla(oApp, oHtml, aJ, cTecla)})
	oApp:SetTimer(100, {|| Tick(oApp, oHtml, aJ)})
	Desenha(oHtml, aJ)
	oApp:Activate()
Return

/*/{Protheus.doc} NovoJogo - estado inicial; indices de aJ:
1 estado(1 mira,2 voo,3 fim) 2 pausa 3 vez 4 angP1 5 forP1 6 angP2
7 forP2 8 hpP1 9 hpP2 10 scP1 11 scP2 12 rodada 13 predios 14 gorP1
15 gorP2 16 banana{x,y,vx,vy,gor,colisao,slow} 17 vento 18 msg
19 lances 20 vencedor 21..23 flags de dano do lance
/*/
Static Function NovoJogo()
	Local aB := Predios() as Array
	// {estado,pausa,vez,angP1,forP1,angP2,forP2,hpP1,hpP2,scP1,scP2,
	//  rodada,predios,gorP1,gorP2,banana,vento,msg,lances,vencedor,dano flags,
	//  ticks de voo (timeout)
	Local aJ := {1, .F., 1, 45, 55, 45, 55, 100, 100, 0, 0, 1, aB,;
		Gorila(aB, 1), Gorila(aB, 2), {0, 0, 0, 0, 0, .F., 0, 0}, Vento(),;
		"", 0, 0, .F., .F., .F., 0}
Return aJ

/*/{Protheus.doc} Predios - um fixo em cada ponta (base dos gorilas)
e fileira irregular no meio, com vaos de 1 a 3 colunas
/*/
Static Function Predios()
	Local aB := {} as Array
	Local nX := 6 as Numeric, nW := 0 as Numeric, nH := 0 as Numeric
	aAdd(aB, {1, 4, 6, 14})              // predio P1
	aAdd(aB, {71, 74, 6, 14})            // predio P2
	While nX < 68
		nW := 3 + Int(Random() / 20)     // 3..7 colunas
		nH := 2 + Int(Random() / 11)     // 2..10 de altura
		aAdd(aB, {nX, nX + nW - 1, nH, 20 - nH})
		nX += nW + 1 + Int(Random() / 34) // vao de 1..3
	EndDo
Return aB

/*/{Protheus.doc} Gorila - caixa do gorila {gx,pe}: coluna inicial e
linha do solo (topo do predio); contato cobre gx..gx+4 e pe-3..pe
/*/
Static Function Gorila(aB, nQuem)
	If nQuem == 1
		Return {3, aB[1][4]}
	EndIf
Return {71, aB[2][4]}

/*/{Protheus.doc} Vento - sorteia -0.12..+0.12 cel/tick (neg.=esquerda)
/*/
Static Function Vento()
Return (Int(Random() / 4) - 12) / 100

/*/{Protheus.doc} Tecla - keydown: mira, lancamento, pausa, fim, saida
/*/
Static Function Tecla(oApp, oHtml, aJ, cTecla)
	Local nAng := 0 as Numeric, nPow := 0 as Numeric, nB := 0 as Numeric
	If aJ[1] == 3
		If cTecla == "Enter" .or. cTecla == "Escape" .or. cTecla == "Space"
			ProximaRodada(aJ)
		EndIf
		Desenha(oHtml, aJ)
		Return
	EndIf
	If aJ[2]
		If cTecla == "P"
			aJ[2] := .F.
		EndIf
		Desenha(oHtml, aJ)
		Return
	EndIf
	If cTecla == "Q" .or. cTecla == "Escape"
		oApp:Close()
		Return
	EndIf
	If cTecla == "P"
		aJ[2] := .T.
		Desenha(oHtml, aJ)
		Return
	EndIf
	If aJ[1] != 1
		Return
	EndIf
	// mira: P1 usa campos 4/5, P2 usa 6/7
	nB := 3 + aJ[3]
	nAng := aJ[nB]
	nPow := aJ[nB + 1]
	If cTecla == "ArrowLeft" .or. cTecla == "ArrowRight"
		nAng += IIf(cTecla == "ArrowLeft", -2, 2)
	ElseIf cTecla == "ArrowUp" .or. cTecla == "ArrowDown"
		nPow += IIf(cTecla == "ArrowDown", -2, 2)
	ElseIf cTecla == "Enter" .or. cTecla == "Space"
		Lanca(aJ)
		Desenha(oHtml, aJ)
		Return
	Else
		Return
	EndIf
	nAng := Min(Max(nAng, 0), 90)
	nPow := Min(Max(nPow, 5), 100)
	aJ[nB] := nAng
	aJ[nB + 1] := nPow
	Desenha(oHtml, aJ)
Return

/*/{Protheus.doc} Arremesso - estado inicial da banana para o jogador
da vez: {x, y, vx, vy, ...}; P1 atira para a direita
/*/
Static Function Arremesso(aJ)
	Local aG := Nil as Variant
	Local nDir := 1 as Numeric, nSpd := 0 as Numeric, nRad := 0 as Numeric
	If aJ[3] == 2
		nDir := -1
		aG := aJ[15]
		nSpd := (aJ[7] / 100) * 1.4
		nRad := aJ[6] * 0.0174533
	Else
		aG := aJ[14]
		nSpd := (aJ[5] / 100) * 1.4
		nRad := aJ[4] * 0.0174533
	EndIf
Return {aG[1] + 2, aG[2] - 4,;
	nDir * Cos(nRad) * nSpd, -Sin(nRad) * nSpd, 0, .F., 0, 0}

/*/{Protheus.doc} Lanca - dispara a banana do jogador da vez
/*/
Static Function Lanca(aJ)
	aJ[16] := Arremesso(aJ)
	aJ[19] += 1
	aJ[24] := 0
	aJ[21] := .F.
	aJ[22] := .F.
	aJ[23] := .F.
	aJ[1] := 2
	aJ[18] := "BANANA NO AR!"
Return

/*/{Protheus.doc} Tick - loop do jogo (timer 100 ms): SetTimer tem
minimo de 100 ms, entao cada tick roda dois passos de fisica de 50 ms
e so age no voo
/*/
Static Function Tick(oApp, oHtml, aJ)
	Local nI := 0 as Numeric, lVoo := .T. as Logical
	If aJ[1] != 2 .or. aJ[2]
		Return
	EndIf
	aJ[24] += 1
	If aJ[24] > 500
		lVoo := .F.
	Else
		For nI := 1 To 2
			lVoo := PassoFis(aJ[16], aJ[17], aJ[13], aJ[14], aJ[15])
			If !lVoo
				Exit
			EndIf
		Next nI
	EndIf
	If !lVoo
		FimDoLance(aJ)
	EndIf
	DanoNoVoo(aJ)
	Desenha(oHtml, aJ)
Return

/*/{Protheus.doc} PassoFis - um tick de fisica. aB = {x,y,vx,vy,gor,
colisao,slow}: x anda com vx+vento, y com vy; gravidade 0.02. Quica
no chao (linha 20) e nos predios; acertar gorila marca aB[5] e
rebate. Retorna .F. quando a banana para (lenta 3 ticks no chao ou
em telhado) ou sai da tela
/*/
Static Function PassoFis(aB, nWind, aBldgs, aG1, aG2)
	Local nPx := 0 as Numeric, nPy := 0 as Numeric
	Local nC := 0 as Numeric, nR := 0 as Numeric, nI := 0 as Numeric
	Local nWall := 0 as Numeric
	Local aBld := Nil as Variant
	nPx := aB[1]
	nPy := aB[2]
	aB[4] += 0.02
	aB[1] += aB[3] + nWind
	aB[2] += aB[4]
	aB[5] := 0
	aB[6] := .F.
	If aB[1] < 0 .or. aB[1] > 75 .or. aB[2] < -80
		Return .F.
	EndIf
	If TocaGorila(aB, aG1)
		aB[5] := 1
	ElseIf TocaGorila(aB, aG2)
		aB[5] := 2
	EndIf
	If aB[5] > 0
		aB[3] := -aB[3] * 0.5
		aB[4] := -aB[4] * 0.45
		Return .T.
	EndIf
	If aB[2] >= 20                                     // chao
		aB[2] := 20
		aB[4] := IIf(aB[4] > 0, -aB[4] * 0.5, 0)
		aB[3] *= 0.7
		aB[6] := .T.
	EndIf
	nC := Min(Max(Int(aB[1]), 0), 75)                 // predio?
	nR := Int(aB[2])
	If nR >= 1 .and. nR <= 19
		For nI := 1 To Len(aBldgs)
			aBld := aBldgs[nI]
			If nC >= aBld[1] .and. nC <= aBld[2] .and. nR >= aBld[4]
				If nPy > aBld[4]
					// ja estava dentro do predio (passou do telhado
					// na direcao horizontal): ejeta pela lateral mais
					// proxima — sem isto a banana oscilava para sempre
					// dentro do predio (lateral reverte p/ posicao que
					// tambem ja estava dentro)
					If nC - aBld[1] <= aBld[2] - nC
						aB[1] := aBld[1] - 0.1
						aB[3] := -Abs(aB[3]) * 0.6
					Else
						aB[1] := aBld[2] + 0.1
						aB[3] := Abs(aB[3]) * 0.6
					EndIf
					aB[2] := nPy
					aB[4] *= 0.8
					nWall := 1
				ElseIf aB[4] > 0                                // telhado
					aB[2] := aBld[4]
					aB[4] := -aB[4] * 0.5
					aB[3] *= 0.75
				Else                                              // lateral
					aB[1] := nPx
					aB[2] := nPy
					aB[3] := -aB[3] * 0.6
					aB[4] *= 0.8
					nWall := 1
				EndIf
				aB[6] := .T.
				Exit
			EndIf
		Next nI
	EndIf
	If nWall == 1
		aB[8] += 1
	EndIf
	If Abs(aB[3]) + Abs(aB[4]) < 0.09                 // parada?
		aB[7] += 1
	Else
		aB[7] := 0
	EndIf
	If aB[7] >= 3 .and. (aB[2] >= 19.5 .or. EmTelhado(aB, aBldgs) .or. aB[8] >= 3)
		Return .F.
	EndIf
Return .T.

/*/{Protheus.doc} TocaGorila - centro da banana na caixa do gorila?
/*/
Static Function TocaGorila(aB, aG)
	Local nC := Int(aB[1]) as Numeric, nR := Int(aB[2]) as Numeric
Return nC >= aG[1] .and. nC <= aG[1] + 4 .and. nR >= aG[2] - 3 .and. nR <= aG[2]

/*/{Protheus.doc} EmTelhado - banana em cima do telhado de um predio
/*/
Static Function EmTelhado(aB, aBldgs)
	Local nC := Int(aB[1]) as Numeric, nR := Int(aB[2]) as Numeric
	Local nI := 0 as Numeric
	For nI := 1 To Len(aBldgs)
		If nC >= aBldgs[nI][1] .and. nC <= aBldgs[nI][2] .and. nR == aBldgs[nI][4]
			Return .T.
		EndIf
	Next nI
Return .F.

/*/{Protheus.doc} DanoNoVoo - danos do lance, uma vez por gorila:
hit direto 8..15; primeiro impacto a ate 4 colunas de um gorila =
colateral de 5. HP zerado -> fim de partida
/*/
Static Function DanoNoVoo(aJ)
	Local aB := aJ[16] as Array
	Local nQuem := aB[5] as Numeric, nDano := 0 as Numeric
	Local nDist := 0 as Numeric, nMelhor := 99 as Numeric
	Local nAlvo := 0 as Numeric
	If nQuem > 0 .and. ((nQuem == 1 .and. !aJ[21]) .or. (nQuem == 2 .and. !aJ[22]))
		nDano := 8 + Int(Random() / 13)
		If nQuem == 1
			aJ[21] := .T.
			aJ[8] -= nDano
			aJ[18] := "P2 ACERTOU P1! -" + cStr(nDano) + " HP"
		Else
			aJ[22] := .T.
			aJ[9] -= nDano
			aJ[18] := "P1 ACERTOU P2! -" + cStr(nDano) + " HP"
		EndIf
	EndIf
	If aB[6] .and. !aJ[23]                              // colateral
		nDist := Abs(Int(aB[1]) - aJ[14][1])
		If nDist <= 4
			nMelhor := nDist
			nAlvo := 1
		EndIf
		nDist := Abs(Int(aB[1]) - aJ[15][1])
		If nDist <= 4 .and. nDist < nMelhor
			nAlvo := 2
		EndIf
		If nAlvo > 0
			aJ[23] := .T.
			If nAlvo == 1
				aJ[8] -= 5
				aJ[18] := "DANO COLATERAL EM P1! -5 HP"
			Else
				aJ[9] -= 5
				aJ[18] := "DANO COLATERAL EM P2! -5 HP"
			EndIf
		EndIf
	EndIf
	If aJ[8] <= 0 .or. aJ[9] <= 0
		If aJ[8] <= 0
			aJ[20] := 2
			aJ[11] += 1
		Else
			aJ[20] := 1
			aJ[10] += 1
		EndIf
		aJ[8] := Max(aJ[8], 0)
		aJ[9] := Max(aJ[9], 0)
		aJ[1] := 3
		aJ[18] := "FIM DE JOGO!"
	EndIf
Return

/*/{Protheus.doc} FimDoLance - alterna a vez e sorteia o proximo vento
/*/
Static Function FimDoLance(aJ)
	If aJ[18] == "" .Or. aJ[18] == "BANANA NO AR!"
		aJ[18] := "BANANA PAROU."
	EndIf
	aJ[1] := 1
	aJ[3] := 3 - aJ[3]
	aJ[17] := Vento()
Return

/*/{Protheus.doc} ProximaRodada - reinicia HP/cenario, mantem placar
/*/
Static Function ProximaRodada(aJ)
	Local aN := NovoJogo() as Array
	Local nI := 0 as Numeric
	aN[10] := aJ[10]
	aN[11] := aJ[11]
	aN[12] := aJ[12] + 1
	For nI := 1 To Len(aN)
		aJ[nI] := aN[nI]
	Next nI
	aJ[18] := "NOVA RODADA!"
Return

/*/{Protheus.doc} cStr - numero em texto sem espacos a esquerda
/*/
Static Function cStr(n)
Return AllTrim(Str(n))

/*/{Protheus.doc} Barra - barra de HP de 20 caracteres
/*/
Static Function Barra(nHp)
	Local nF := Int(Max(nHp, 0) / 5) as Numeric
Return "[" + Replicate("#", nF) + Replicate("-", 20 - nF) + "] " + cStr(nHp)

/*/{Protheus.doc} VentoTxt - vento como setas (&lt; esq, &gt; dir)
/*/
Static Function VentoTxt(nW)
	Local nN := Int(Abs(nW) * 250) as Numeric
	If nW > 0.01
		Return Replicate("&gt;", nN) + " dir"
	ElseIf nW < -0.01
		Return "esq " + Replicate("&lt;", nN)
	EndIf
Return "calmo"

/*/{Protheus.doc} Pinta - desenha um caractere numa celula do tabuleiro
/*/
Static Function Pinta(aG, nL, nC, cCh)
	Local cL := aG[nL + 1] as Character
	If nL < 0 .or. nL > 21 .or. nC < 0 .or. nC > 75
		Return
	EndIf
	aG[nL + 1] := SubStr(cL, 1, nC) + cCh + SubStr(cL, nC + 2)
Return

/*/{Protheus.doc} PintaRet - preenche um retangulo do tabuleiro
/*/
Static Function PintaRet(aG, nL1, nL2, nC1, nC2, cCh)
	Local nL := 0 as Numeric, nC := 0 as Numeric
	For nL := nL1 To nL2
		For nC := nC1 To nC2
			Pinta(aG, nL, nC, cCh)
		Next nC
	Next nL
Return

/*/{Protheus.doc} PintaSeq - desenha uma string a partir de uma coluna
/*/
Static Function PintaSeq(aG, nL, nC, cTxt)
	Local nI := 0 as Numeric
	If nL < 1 .or. nL > 19
		Return
	EndIf
	For nI := 1 To Len(cTxt)
		Pinta(aG, nL, nC + nI - 1, SubStr(cTxt, nI, 1))
	Next nI
Return

/*/{Protheus.doc} GorilaTxt - cabeca do gorila em 3 linhas de 5 colunas
/*/
Static Function GorilaTxt(aG, nL, nC)
	PintaSeq(aG, nL - 3, nC, " .--. ")
	PintaSeq(aG, nL - 2, nC, "(o_o)")
	PintaSeq(aG, nL - 1, nC, " | | ")
Return

/*/{Protheus.doc} Preve - simula a trajetoria da mira e marca pontos
'.' nas celulas de ceu livre do tabuleiro
/*/
Static Function Preve(aJ, aG)
	Local aB := {} as Array
	Local nI := 0 as Numeric
	aB := Arremesso(aJ)
	For nI := 1 To 260
		If !PassoFis(aB, aJ[17], aJ[13], aJ[14], aJ[15]) .or. aB[5] > 0
			Exit
		EndIf
		If Int(aB[2]) >= 1 .and. Int(aB[2]) <= 19 .and. ;
			SubStr(aG[Int(aB[2]) + 1], Int(aB[1]) + 1, 1) == " "
			Pinta(aG, Int(aB[2]), Int(aB[1]), ".")
		EndIf
	Next nI
Return

/*/{Protheus.doc} Desenha - monta o tabuleiro 76x22 e publica no PoHtml
/*/
Static Function Desenha(oHtml, aJ)
	Local aG := {} as Array
	Local cL := "" as Character, cHtml := "<pre>" as Character
	Local nL := 0 as Numeric, nC := 0 as Numeric, nI := 0 as Numeric
	Local aBld := Nil as Variant
	Local nBx := -1 as Numeric, nBy := -1 as Numeric
	For nL := 0 To 21
		aAdd(aG, Replicate(" ", 76))
	Next nL
	PintaRet(aG, 20, 20, 1, 74, "=")                     // chao
	For nI := 1 To Len(aJ[13])                            // predios
		aBld := aJ[13][nI]
		PintaRet(aG, aBld[4], 19, aBld[1], aBld[2], "#")
	Next nI
	If aJ[1] == 1
		Preve(aJ, aG)                                      // trajetoria
	EndIf
	GorilaTxt(aG, aJ[14][2], aJ[14][1])
	GorilaTxt(aG, aJ[15][2], aJ[15][1])
	If aJ[1] == 2                                         // banana
		nBx := Int(aJ[16][1])
		nBy := Int(aJ[16][2])
		If nBy >= 1 .and. nBy <= 20 .and. nBx >= 0 .and. nBx <= 75
			Pinta(aG, nBy, nBx, "o")
		EndIf
	EndIf
	// linha 0: status
	If aJ[1] == 3
		cL := "GORILA - FIM! Vencedor P" + cStr(aJ[20]) + "  Placar P1 " +;
			cStr(aJ[10]) + " x P" + cStr(aJ[11]) + "  ENTER = proxima rodada"
	Else
		cL := "GORILA  R" + cStr(aJ[12]) + "  Lance " + cStr(aJ[19]) +;
			"  P1 " + Barra(aJ[8]) + "  P2 " + Barra(aJ[9]) +;
			"  VENTO " + VentoTxt(aJ[17]) + IIf(aJ[2], "  [PAUSADO]", "")
		If aJ[18] != ""
			cL += "  >> " + aJ[18]
		EndIf
	EndIf
	cHtml += cL + Chr(10)
	// linhas 1..20: tabuleiro (banana amarela via span)
	For nL := 1 To 20
		cL := SubStr(aG[nL + 1], 1, 76)
		If aJ[1] == 2 .and. nL == nBy .and. nBx >= 0
			cL := SubStr(cL, 1, nBx) + "<span style=color:#ffcc00>o</span>" +;
				SubStr(cL, nBx + 2)
		EndIf
		cHtml += cL + Chr(10)
	Next nL
	// linha 21: ajuda / mira
	If aJ[1] == 1
		If aJ[3] == 1
			cL := "Vez P1  ANG:" + cStr(aJ[4]) + "  FOR:" + cStr(aJ[5])
		Else
			cL := "Vez P2  ANG:" + cStr(aJ[6]) + "  FOR:" + cStr(aJ[7])
		EndIf
		cL += "   [< >] angulo  [^ v] forca  ENTER/Espaco lanca  P pausa  Q sai"
	ElseIf aJ[1] == 2
		cL := "banana voando..."
	Else
		cL := "ENTER/Espaco proxima rodada   Q/Esc sair"
	EndIf
	cHtml += cL + "</pre>"
	oHtml:SetHtml(cHtml)
Return
