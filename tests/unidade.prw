#include "../src/comum.prw"

/*/{Protheus.doc} Main
Testes de unidade das rotinas puras de comum.prw. Saída "UNIDADE-OK" = tudo passou.
@type function
@author Peder Munksgaard
@since 20/11/2026
/*/
User Function Main()
	Local nFalhas := 0 as Numeric
	Local aCps    := SplitNm("*:Rede\:Casa:80:WPA2") as Array

	nFalhas += Confere("SplitNm qtd", Len(aCps), 4)
	nFalhas += Confere("SplitNm escape", aCps[2], "Rede:Casa")
	nFalhas += Confere("SplitNm vazio", SplitNm(" :x:")[3], "")
	nFalhas += Confere("Campo NAME", Campo('NAME="/dev/sda" SIZE="32" MODEL="QEMU HARDDISK"', "NAME"), "/dev/sda")
	nFalhas += Confere("Campo MODEL", Campo('NAME="/dev/sda" SIZE="32" MODEL="QEMU HARDDISK"', "MODEL"), "QEMU HARDDISK")
	nFalhas += Confere("Campo SIZE nao casa em NAME", Campo('NAME="/dev/xSIZE" SIZE="7"', "SIZE"), "7")
	nFalhas += Confere("Campo ausente", Campo('NAME="a"', "TRAN"), "")
	nFalhas += Confere("GiB", GiB(32212254720), "32,2 GB")
	nFalhas += Confere("Login ok", LoginValido("maria_s-1"), .T.)
	nFalhas += Confere("Login maiusculo", LoginValido("Maria"), .F.)
	nFalhas += Confere("Login reservado", LoginValido("root"), .F.)
	nFalhas += Confere("Login comeca digito", LoginValido("1abc"), .F.)
	nFalhas += Confere("Login espaco", LoginValido("a b"), .F.)
	nFalhas += Confere("Login vazio", LoginValido(""), .F.)
	nFalhas += Confere("Sugere acento", SugereLogin("João da Silva"), "joao")
	nFalhas += Confere("Sugere fallback", SugereLogin("123"), "usuario")
	nFalhas += Confere("Limpa", Limpa("a" + Chr(13) + Chr(10) + "b"), "ab")
	nFalhas += Confere("Junta", Junta({"a", 1, "b"}, ","), "a,1,b")
	nFalhas += Confere("Exec rc", Exec("sh", {"-c", "echo x; exit 4"})[1], 4)
	nFalhas += Confere("Saida", Saida("echo", {"ola mundo"}), "ola mundo")

	If nFalhas == 0
		ConOut("UNIDADE-OK")
	Else
		ConOut("UNIDADE-FALHOU: " + cValToChar(nFalhas))
	EndIf
Return

Static Function Confere(cNome, xObtido, xEsperado)
	If ValType(xObtido) == ValType(xEsperado) .And. xObtido == xEsperado
		Return 0
	EndIf
	ConOut("FALHA " + cNome + ": obtido [" + cValToChar(xObtido) + "] esperado [" + cValToChar(xEsperado) + "]")
Return 1
