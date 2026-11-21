/*/{Protheus.doc} monitor.prw
Monitor do sistema do AdvOS (app de `advplc serve --apps`): memória,
carga e bateria, atualizados a cada 2 segundos.
@type file
@author Peder Munksgaard
@since 21/11/2026
/*/

User Function Main()
	Local oApp  := PoApp():New("Monitor do sistema")
	Local oPg   := PoPage():New(oApp, "Monitor do sistema")
	Local oWMem := PoWidget():New(oPg, "Memória")
	Local oMem  := PoGauge():New(oWMem, "Em uso")
	Local oWBat := PoWidget():New(oPg, "Bateria")
	Local oBat  := PoProgress():New(oWBat, "Carga")
	Local oWCpu := PoWidget():New(oPg, "Carga do sistema")
	Local oCh   := PoChart():New(oWCpu, "Load average (1 min)", "line")

	oWMem:SetCols(6)
	oWBat:SetCols(6)
	oCh:SetSeries({{"carga", {}}})
	oCh:SetMaxPoints(60)
	Atualiza(oMem, oBat, oCh)
	oApp:SetTimer(2000, {|| Atualiza(oMem, oBat, oCh)})
	oApp:Activate()
Return

/*/{Protheus.doc} Atualiza
Lê /proc e /sys e atualiza os indicadores.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function Atualiza(oMem, oBat, oCh)
	Local cMem  := MemoRead("/proc/meminfo") as Character
	Local nTot  := Kb(cMem, "MemTotal:") as Numeric
	Local nLivr := Kb(cMem, "MemAvailable:") as Numeric
	Local cCap  := AllTrim(MemoRead("/sys/class/power_supply/BAT0/capacity")) as Character

	If nTot > 0
		oMem:SetValue(Round((nTot - nLivr) * 100 / nTot, 0))
	EndIf
	If !Empty(cCap)
		oBat:SetValue(Val(cCap))
	EndIf
	oCh:AddPoint(Time(), {Val(MemoRead("/proc/loadavg"))})
Return

/*/{Protheus.doc} Kb
Valor em kB de uma chave do /proc/meminfo.
@type function
@author Peder Munksgaard
@since 21/11/2026
@return numeric, valor
/*/
Static Function Kb(cMem, cChave)
	Local nPos := At(cChave, cMem) as Numeric

	If nPos == 0
		Return 0
	EndIf
Return Val(AllTrim(SubStr(cMem, nPos + Len(cChave), 20)))
