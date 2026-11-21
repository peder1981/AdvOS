#include "comum.prw"

/*/{Protheus.doc} instalador.prw
Assistente de instalação do AdvOS em componentes X-Polio. Roda como root no
sistema live, servido por `advplc serve instalador.prw --port 8687`.
A instalação em si roda num processo filho (`advplc run instalador.prw` com
ADVOS_CONF), para a tela mostrar o progresso sem congelar.

Instalação 100% offline: o sistema de destino já vem pronto dentro da ISO
(/etc/advos/sistema-alvo) e é só copiado com `nixos-install --system`, sem
avaliar nem compilar nada no Chromebook (evita o travamento de horas do
nixos-install em eMMC visto no tuiOS-Prime).

Modo automático (teste em QEMU): variáveis ADVOS_DISCO, ADVOS_LOGIN,
ADVOS_SENHA [, ADVOS_NOME, ADVOS_TECLADO, ADVOS_FUSO].
Modo filho (chamado pela tela): ADVOS_CONF=<arquivo 0600 chave=valor>; o
resultado vai para <arquivo>.rc ("OK" ou a descrição do erro).
@type file
@author Peder Munksgaard
@since 20/11/2026
/*/

/*/{Protheus.doc} Main
Ponto de entrada do instalador.
@type function
@author Peder Munksgaard
@since 20/11/2026
/*/
User Function Main()
	If !Empty(GetEnv("ADVOS_DISCO"))
		InstAuto()
		Return
	EndIf
	If !Empty(GetEnv("ADVOS_CONF"))
		InstConf(GetEnv("ADVOS_CONF"))
		Return
	EndIf
	Assistente()
Return

/*/{Protheus.doc} InstAuto
Instalação sem interação, para o teste automatizado.
@type function
@author Peder Munksgaard
@since 20/11/2026
/*/
Static Function InstAuto()
	Local cNome := GetEnv("ADVOS_NOME")    as Character
	Local cTec  := GetEnv("ADVOS_TECLADO") as Character
	Local cFuso := GetEnv("ADVOS_FUSO")    as Character
	Local cErro := ""                      as Character

	If Empty(cNome)
		cNome := "Usuario Teste"
	EndIf
	If Empty(cTec)
		cTec := "br"
	EndIf
	If Empty(cFuso)
		cFuso := "America/Sao_Paulo"
	EndIf

	cErro := Instalar(GetEnv("ADVOS_DISCO"), cNome, GetEnv("ADVOS_LOGIN"), GetEnv("ADVOS_SENHA"), cTec, cFuso)
	If Empty(cErro)
		MemoWrite("/run/advos-autoinstall.rc", "OK")
	Else
		MemoWrite("/run/advos-autoinstall.rc", cErro)
	EndIf
Return

/*/{Protheus.doc} Assistente
Tela única do assistente: disco, usuário, região e o botão Instalar; depois
da confirmação, o progresso da instalação.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function Assistente()
	Local aFusos  := {"America/Sao_Paulo", "America/Bahia", "America/Fortaleza", "America/Recife", "America/Belem", "America/Manaus", "America/Cuiaba", "America/Porto_Velho", "America/Rio_Branco", "America/Noronha", "Europe/Lisbon", "UTC"} as Array
	Local aDiscos := ListaDiscos() as Array
	Local aOpDisc := {} as Array
	Local oApp    := PoApp():New("Instalar o AdvOS")
	Local oPg     := PoPage():New(oApp, "Instalar o AdvOS")
	Local oSt     := PoTag():New(oPg, "Preencha os passos e clique em Instalar. Nada é alterado antes da confirmação final.", "info")
	Local oWDis   := PoWidget():New(oPg, "1. Onde instalar (o disco escolhido será APAGADO)")
	Local oDisco  := Nil
	Local oWUsu   := PoWidget():New(oPg, "2. Você")
	Local oNome   := PoInput():New(oWUsu, "Seu nome (ex.: Maria Silva)")
	Local oLogin  := PoInput():New(oWUsu, "Nome de usuário (letras minúsculas, números, - e _)")
	Local oSenha  := PoPassword():New(oWUsu, "Senha (pelo menos 4 caracteres)")
	Local oSenha2 := PoPassword():New(oWUsu, "Repita a senha")
	Local oWReg   := PoWidget():New(oPg, "3. Região")
	Local oTec    := PoSelect():New(oWReg, "Teclado", {{"Português (Brasil) — ABNT2", "br"}, {"Inglês (EUA)", "us"}}, "br")
	Local oFuso   := PoSelect():New(oWReg, "Fuso horário", aFusos, "America/Sao_Paulo")
	Local oWPro   := PoWidget():New(oPg, "Instalando")
	Local oProg   := PoProgress():New(oWPro, "Preparando...")
	Local oLog    := PoList():New(oWPro)
	Local oBtn    := Nil
	Local nI      := 0 as Numeric

	For nI := 1 To Len(aDiscos)
		aAdd(aOpDisc, {aDiscos[nI][3], aDiscos[nI][1]})
	Next nI
	oDisco := PoSelect():New(oWDis, "Disco", aOpDisc, "")
	If Len(aDiscos) == 0
		oSt:SetValue("Não encontrei nenhum disco com pelo menos 16 GB. O pendrive de onde o AdvOS iniciou não aparece, de propósito.")
		oSt:Set("type", "danger")
	EndIf
	oWDis:SetCols(12)
	oWUsu:SetCols(6)
	oWReg:SetCols(6)
	oWPro:SetVisible(.F.)
	oNome:OnChange({|o, cV| oLogin:SetValue(SugereLogin(AllTrim(Limpa(cV))))})
	oBtn := PoButton():New(oPg, "Instalar", {|| Confere(oApp, oSt, aDiscos, oDisco:GetValue(), oNome:GetValue(), ;
		oLogin:GetValue(), oSenha:GetValue(), oSenha2:GetValue(), oTec:GetValue(), oFuso:GetValue(), oWPro, oProg, oLog, oBtn)})
	oApp:Activate()
Return

/*/{Protheus.doc} Confere
Valida os dados e pede a confirmação final com o resumo.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function Confere(oApp, oSt, aDiscos, cDisco, cNome, cLogin, cSenha, cSenha2, cTec, cFuso, oWPro, oProg, oLog, oBtn)
	Local nDisco := aScan(aDiscos, {|x| x[1] == cDisco}) as Numeric
	Local cErro  := "" as Character
	Local aDados := {} as Array

	cNome  := AllTrim(Limpa(cNome))
	cLogin := Lower(AllTrim(cLogin))
	cSenha := Limpa(cSenha)
	If Empty(cNome)
		cNome := "Usuário"
	EndIf
	If nDisco == 0
		cErro := "Escolha o disco onde instalar."
	ElseIf !LoginValido(cLogin)
		cErro := "Nome de usuário inválido: use de 1 a 32 caracteres (letras minúsculas sem acento, números, - ou _), começando por letra, e não use nomes do sistema (root, advos, nixos...)."
	ElseIf Len(cSenha) < 4
		cErro := "A senha precisa ter pelo menos 4 caracteres."
	ElseIf Limpa(cSenha2) != cSenha
		cErro := "As duas senhas não são iguais."
	EndIf
	If !Empty(cErro)
		oSt:SetValue(cErro)
		oSt:Set("type", "danger")
		oApp:Notify(cErro, "error")
		Return
	EndIf
	aDados := {cDisco, cNome, cLogin, cSenha, cTec, cFuso}
	oApp:Confirm("Disco: " + aDiscos[nDisco][3] + Chr(10) + ;
		"Nome: " + cNome + Chr(10) + "Usuário: " + cLogin + Chr(10) + ;
		"Teclado: " + cTec + "   Fuso: " + cFuso + Chr(10) + Chr(10) + ;
		"ATENÇÃO: TUDO o que existe em " + cDisco + " será APAGADO para sempre. Instalar agora?", ;
		{|| Inicia(oApp, oSt, aDados, oWPro, oProg, oLog, oBtn)}, Nil, "Confirmar instalação")
Return

/*/{Protheus.doc} Inicia
Grava os dados num arquivo 0600 e roda a instalação num processo filho,
acompanhando o progresso pelas linhas "[n/total] passo...".
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function Inicia(oApp, oSt, aDados, oWPro, oProg, oLog, oBtn)
	Local cConf  := GetEnv("RUNTIME_DIRECTORY") as Character
	Local cFonte := GetEnv("ADVOS_INSTALADOR") as Character
	Local aLinha := {} as Array

	If Empty(cConf)
		cConf := "/run"
	EndIf
	cConf += "/instalacao.conf"
	If Empty(cFonte)
		cFonte := "/run/current-system/sw/share/advos/instalador.prw"
	EndIf
	// Cria vazio já com 0600 antes de gravar a senha
	Exec("install", {"-m", "600", "/dev/null", cConf})
	MemoWrite(cConf, "disco=" + aDados[1] + Chr(10) + "nome=" + aDados[2] + Chr(10) + ;
		"login=" + aDados[3] + Chr(10) + "senha=" + aDados[4] + Chr(10) + ;
		"teclado=" + aDados[5] + Chr(10) + "fuso=" + aDados[6] + Chr(10))
	FErase(cConf + ".rc")
	oBtn:SetDisabled(.T.)
	oWPro:SetVisible(.T.)
	oSt:SetValue("Instalando em " + aDados[1] + ". Leva de 5 a 15 minutos; não desligue o computador.")
	oSt:Set("type", "warning")
	oApp:Spawn("env", {"ADVOS_CONF=" + cConf, "advplc", "run", cFonte}, ;
		{|c| Progresso(oProg, oLog, aLinha, c)}, ;
		{|n| Terminou(oApp, oSt, cConf, aDados[3], oProg, oBtn)})
Return

/*/{Protheus.doc} Progresso
Mostra a linha no registro e avança a barra nos marcadores "[n/total]".
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function Progresso(oProg, oLog, aLinha, cLinha)
	Local nBarra := At("/", cLinha) as Numeric
	Local nFecha := At("]", cLinha) as Numeric

	aAdd(aLinha, {cLinha})
	If Len(aLinha) > 200
		aDel(aLinha, 1)
		aSize(aLinha, 200)
	EndIf
	oLog:SetItems(aLinha)
	If Left(cLinha, 1) == "[" .And. nBarra > 0 .And. nFecha > nBarra
		oProg:SetValue(Round(Val(SubStr(cLinha, 2, nBarra - 2)) * 100 / Val(SubStr(cLinha, nBarra + 1, nFecha - nBarra - 1)), 0))
		oProg:Set("text", AllTrim(SubStr(cLinha, nFecha + 1)))
	EndIf
Return

/*/{Protheus.doc} Terminou
Fim do processo filho: apaga o arquivo com a senha e mostra o resultado.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function Terminou(oApp, oSt, cConf, cLogin, oProg, oBtn)
	Local cRc := AllTrim(MemoRead(cConf + ".rc")) as Character

	FErase(cConf)
	FErase(cConf + ".rc")
	If cRc == "OK"
		oProg:SetValue(100)
		oSt:SetValue("Pronto! Remova o pendrive e reinicie. Entre com o usuário '" + cLogin + "' e a senha que você criou.")
		oSt:Set("type", "success")
		oApp:Confirm("O AdvOS foi instalado. Remova o pendrive e reinicie para entrar com o usuário '" + cLogin + "'.", ;
			{|| Exec("systemctl", {"reboot"})}, Nil, "Reiniciar agora?")
		Return
	EndIf
	If Empty(cRc)
		cRc := "o processo de instalação terminou sem resultado"
	EndIf
	oSt:SetValue("A instalação falhou: " + cRc + ". Os detalhes estão no registro abaixo.")
	oSt:Set("type", "danger")
	oApp:Notify("A instalação falhou: " + cRc, "error")
	oBtn:SetDisabled(.F.)
Return

/*/{Protheus.doc} InstConf
Modo filho: lê o arquivo de dados, instala e grava o resultado em <arq>.rc.
@type function
@author Peder Munksgaard
@since 21/11/2026
/*/
Static Function InstConf(cConf)
	Local aLin  := StrTokArr(MemoRead(cConf), Chr(10)) as Array
	Local aVal  := {"", "", "", "", "", ""} as Array
	Local aChv  := {"disco", "nome", "login", "senha", "teclado", "fuso"} as Array
	Local cErro := "" as Character
	Local nPos  := 0 as Numeric
	Local nI    := 0 as Numeric

	For nI := 1 To Len(aLin)
		nPos := aScan(aChv, {|x| Left(aLin[nI], Len(x) + 1) == x + "="})
		If nPos > 0
			aVal[nPos] := SubStr(aLin[nI], Len(aChv[nPos]) + 2)
		EndIf
	Next nI
	cErro := Instalar(aVal[1], aVal[2], aVal[3], aVal[4], aVal[5], aVal[6])
	If Empty(cErro)
		cErro := "OK"
	EndIf
	MemoWrite(cConf + ".rc", cErro)
Return

/*/{Protheus.doc} ListaDiscos
Discos graváveis com 16 GB ou mais, excluindo o pendrive/CD do live.
@type function
@author Peder Munksgaard
@since 20/11/2026
@return array, {{cDev, nBytes, cDescricao}, ...}
/*/
Static Function ListaDiscos()
	Local aRet    := {} as Array
	Local aRes    := {} as Array
	Local cLive   := "" as Character
	Local cOrigem := "" as Character
	Local cLinha  := "" as Character
	Local cDev    := "" as Character
	Local cModelo := "" as Character
	Local cTipo   := "" as Character
	Local nBytes  := 0  as Numeric
	Local nI      := 0  as Numeric

	// Disco de onde o live iniciou: nunca oferecer
	cOrigem := Saida("findmnt", {"-no", "SOURCE", "/iso"})
	If !Empty(cOrigem)
		cLive := Saida("lsblk", {"-npo", "PKNAME", cOrigem})
		If Empty(cLive)
			cLive := cOrigem
		EndIf
	EndIf

	aRes := Exec("lsblk", {"-dnbpPo", "NAME,SIZE,TYPE,RO,TRAN,MODEL"})
	For nI := 1 To Len(aRes[2])
		cLinha := aRes[2][nI]
		cDev   := Campo(cLinha, "NAME")
		nBytes := Val(Campo(cLinha, "SIZE"))
		If Campo(cLinha, "TYPE") != "disk" .Or. Campo(cLinha, "RO") != "0" .Or. cDev == cLive
			Loop
		EndIf
		If "/dev/zram" $ cDev .Or. "/dev/loop" $ cDev .Or. "boot" $ cDev .Or. nBytes < 16000000000
			Loop
		EndIf
		cModelo := AllTrim(Campo(cLinha, "MODEL"))
		If "mmcblk" $ cDev
			cTipo := "Armazenamento interno (eMMC)"
		ElseIf "nvme" $ cDev
			cTipo := "SSD NVMe"
		ElseIf Campo(cLinha, "TRAN") == "usb"
			cTipo := "Disco USB"
		Else
			cTipo := "Disco"
		EndIf
		aAdd(aRet, {cDev, nBytes, cTipo + " — " + cDev + " — " + GiB(nBytes) + " " + cModelo})
	Next nI
Return aRet

/*/{Protheus.doc} Instalar
Particiona, formata e copia o sistema pronto para o disco.
@type function
@author Peder Munksgaard
@since 20/11/2026
@param cDisco, character, ex.: /dev/mmcblk0
@param cNome, character, nome completo
@param cLogin, character, login
@param cSenha, character, senha em claro (gravada só no disco de destino, 0600, apagada no 1º boot)
@param cTec, character, br | us
@param cFuso, character, fuso IANA
@return character, "" em sucesso ou a descrição do erro
/*/
Static Function Instalar(cDisco, cNome, cLogin, cSenha, cTec, cFuso)
	Local cAlvo  := LeArq("/etc/advos/sistema-alvo") as Character
	Local cSep   := "" as Character
	Local cEsp   := "" as Character
	Local cRaiz  := "" as Character
	Local cConf  := "" as Character
	Local aPassos := {} as Array
	Local aRes   := {} as Array
	Local nI     := 0  as Numeric

	If Empty(cAlvo) .Or. !File(cAlvo + "/init")
		Return "Sistema de destino não encontrado na mídia (/etc/advos/sistema-alvo)."
	EndIf
	If !LoginValido(cLogin) .Or. Len(cSenha) < 4 .Or. Left(cDisco, 5) != "/dev/"
		Return "Dados de instalação inválidos."
	EndIf

	// mmcblk0 / nvme0n1 -> mmcblk0p1 ; sda -> sda1
	If IsDigit(Right(cDisco, 1))
		cSep := "p"
	EndIf
	cEsp  := cDisco + cSep + "1"
	cRaiz := cDisco + cSep + "2"

	// Solta qualquer montagem anterior (re-tentativa após erro)
	Exec("umount", {"-R", "/mnt"})
	aRes := Exec("lsblk", {"-lnpo", "NAME", cDisco})
	For nI := 1 To Len(aRes[2])
		Exec("umount", {AllTrim(aRes[2][nI])})
	Next nI

	aPassos := { ;
		{"Apagando assinaturas antigas", "wipefs", {"-a", cDisco}}, ;
		{"Criando tabela de partições", "sgdisk", {"--zap-all", cDisco}}, ;
		{"Criando partições", "sgdisk", {"-n1:0:+512M", "-t1:ef00", "-c1:ADVOS-ESP", "-n2:0:0", "-t2:8300", "-c2:advos-root", cDisco}}, ;
		{"Avisando o kernel", "partprobe", {cDisco}}, ;
		{"Esperando os dispositivos", "udevadm", {"settle", "--timeout=30"}}, ;
		{"Formatando a partição de boot", "mkfs.fat", {"-F", "32", "-n", "ADVOS-ESP", cEsp}}, ;
		{"Formatando o sistema", "mkfs.ext4", {"-F", "-q", "-L", "advos-root", cRaiz}}, ;
		{"Montando o sistema", "mount", {cRaiz, "/mnt"}}, ;
		{"Criando /boot", "mkdir", {"-p", "/mnt/boot"}}, ;
		{"Montando o boot", "mount", {"-o", "umask=0077", cEsp, "/mnt/boot"}}, ;
		{"Copiando o AdvOS (passo mais demorado)", "nixos-install", {"--system", cAlvo, "--root", "/mnt", "--no-root-passwd", "--no-channel-copy"}}, ;
		{"Preparando a configuração do usuário", "install", {"-d", "-m", "0700", "/mnt/var/lib/advos"}} ;
	}

	For nI := 1 To Len(aPassos)
		ConOut("[" + cValToChar(nI) + "/" + cValToChar(Len(aPassos) + 1) + "] " + aPassos[nI][1] + "...")
		If ExecVer(aPassos[nI][2], aPassos[nI][3]) != 0
			Exec("umount", {"-R", "/mnt"})
			Return "Falhou no passo: " + aPassos[nI][1]
		EndIf
	Next nI

	// Lido e apagado pelo serviço advos-primeiro-boot do sistema instalado
	cConf := "nome=" + Limpa(cNome) + Chr(10) + ;
		"login=" + cLogin + Chr(10) + ;
		"senha=" + Limpa(cSenha) + Chr(10) + ;
		"teclado=" + cTec + Chr(10) + ;
		"fuso=" + cFuso + Chr(10)
	ConOut("[" + cValToChar(Len(aPassos) + 1) + "/" + cValToChar(Len(aPassos) + 1) + "] Gravando usuário e finalizando...")
	If !MemoWrite("/mnt/var/lib/advos/usuario.conf", cConf) .Or. ExecVer("chmod", {"600", "/mnt/var/lib/advos/usuario.conf"}) != 0
		Exec("umount", {"-R", "/mnt"})
		Return "Não consegui gravar a configuração do usuário."
	EndIf

	ExecVer("sync", {})
	If ExecVer("umount", {"-R", "/mnt"}) != 0
		Return "Não consegui desmontar o disco de destino."
	EndIf
	ConOut("Instalação concluída.")
Return ""
