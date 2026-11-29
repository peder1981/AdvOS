/*/{Protheus.doc} jogos.prw
Menu de jogos do AdvOS (app de `advplc serve --apps`): cartoes com os
jogos classicos; cada botao abre o jogo numa janela propria via
`swaymsg exec advos-abrir <url>` (mesmo mecanismo do Abre() do painel).
@type file
@author Peder Munksgaard
@since 29/11/2026
/*/

User Function Main()
	Local oApp   := PoApp():New("Jogos")
	Local oPg    := PoPage():New(oApp, "Jogos")
	Local aJogos := Jogos() as Array
	Local oW     := Nil
	Local oB     := Nil
	Local nI     := 0 as Numeric

	For nI := 1 To Len(aJogos)
		oW := PoWidget():New(oPg, aJogos[nI][1])
		oW:SetCols(3)
		PoInfo():New(oW, "", aJogos[nI][2])
		oB := PoButton():New(oW, "Jogar", {|| Abre(aJogos[nI][3])})
		oB:Set("icon", aJogos[nI][4])
		oB:Set("kind", "primary")
	Next nI
	oApp:Activate()
Return

/*/{Protheus.doc} Jogos
Lista dos jogos: {titulo, descricao, url, icone}. As rotas sao servidas
pelo mesmo `advplc serve --apps` em /app/jogo_<nome>.
@type function
@author Peder Munksgaard
@since 29/11/2026
@return array, linhas {titulo, descricao, url, icone}
/*/
Static Function Jogos()
	Local aRet := {} as Array

	aAdd(aRet, {"Tetris", "Empilha pecas e completa linhas", "http://localhost:8688/app/jogo_tetris", "an an-squares-four"})
	aAdd(aRet, {"Bricks", "Quebra-tijolos com a bolinha", "http://localhost:8688/app/jogo_bricks", "an an-bricks"})
	aAdd(aRet, {"Gorila", "Atire nos bananas do gorila", "http://localhost:8688/app/jogo_gorila", "an an-paw-print"})
	aAdd(aRet, {"Nibbles", "Cobra que cresce ao comer", "http://localhost:8688/app/jogo_nibbles", "an an-worm"})
	aAdd(aRet, {"Poker", "Video poker de 5 cartas", "http://localhost:8688/app/jogo_poker", "an an-spade"})
Return aRet

/*/{Protheus.doc} Abre
Abre uma tela X-Polio noutra janela, sem bloquear o menu.
@type function
@author Peder Munksgaard
@since 29/11/2026
@param cUrl, character, URL da tela
/*/
Static Function Abre(cUrl)
	ProcRun("swaymsg", {"exec", "advos-abrir " + cUrl}, {|c| .T.}, {|c| .T.})
Return
