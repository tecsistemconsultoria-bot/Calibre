#INCLUDE "TOTVS.CH"
#INCLUDE "TOPCONN.CH"

/*
+-------------+----------------------------------------------------------+
| Autor       | Fernando Pessoa - TecSistem                              |
| Data        | 05/10/2026                                               |
| Descricao   | Transf. Importacao MATA261 - PEs MTA261MNU, M261BCHOI,   |
|             | A261TOK (carga grid SD1/D1_CONHEC, saldo AC/end. 0)      |
+-------------+----------------------------------------------------------+
| Alteracoes  | 15/10/2026 - Fernando Pessoa - TecSistem                 |
|             | Transferencia sai da MATA261 e entra em Outras Acoes    |
|             | do enderecamento (MTA265MNU / U_MT261Proc). Processo    |
|             | DA_XHAWB. Mesmas regras de conferencia, saldo e qtd.    |
|             | 23/10/2026 - TXT com processo, qtd DA_QTDORI, motivo    |
|             | AC-0 e F3 do endereco destino pelo armazem destino.     |
|             | 26/10/2026 - DA_XTRANSF = S so quando a soma do SD3     |
|             | origem cobrir a quantidade conferida (parcial).         |
|             | 26/10/2026 - Outras Acoes: busca SBF AC-0, sem filtro   |
|             | de processo; nao conferido no log; qtd = saldo SBF.     |
|             | 27/10/2026 - F3 endereco destino: SBE do armazem 01,    |
|             | nao Consulta Padrao do AC-0.                            |
|             | 28/10/2026 - TXT Item NF e motivos; grade so conferido  |
|             | com saldo; 5005-0021 deixa de ser excluido por ja conf. |
|             | 29/10/2026 - Via conferencia, grade na ordem do Item NF.|
|             | 29/10/2026 - DA_XHAWB real; filtro com fallback SD1.    |
|             | 30/10/2026 - Item NF na 1a coluna (D3_ITEMGRD) e       |
|             |             reordenacao apos o GetDados (timer).       |
|             | 30/10/2026 - Endereco destino vazio nao bloqueia       |
|             |             a navegacao (valid + LinhaOK SALDOLOCLZ).  |
|             | 29/12/2026 - Via conferencia: grade na ordem da grid   |
|             |             da conferencia e produto + lote somados    |
|             |             numa unica linha. Coluna Processo         |
|             |             (D3_HAWB) nas duas entradas; em Outras     |
|             |             Acoes so quando o saldo e de um processo.  |
|             |             Outras Acoes: Ordenar Produto / Processo   |
|             |             (botoes no cabecalho, via MT261CAB).       |
|             | 29/12/2026 - Outras Acoes: DA_XTRANSF = S nas SDAs     |
|             |             conferidas e pendentes (rateio da qtde).   |
|             | 29/12/2026 - Outras Acoes: D3_HAWB gravado com a       |
|             |             coluna Processo (so com processo unico).   |
+-------------+----------------------------------------------------------+
*/

#DEFINE MT261_ARM_ORI  "AC"
#DEFINE MT261_END_ORI  "0"
#DEFINE MT261_ARM_DES  "01"
#DEFINE MT261_MSG_SLD  "Produto sem saldo no AC-0"
#DEFINE MT261_MSG_CSF  "Produto conferido, mas sem saldo disponivel no AC-0"

Static __cMT261HAWB    := ""
Static __lMT261Load    := .F.
Static __lMT261FromRec := .F.
Static __lMT261FromOA  := .F.
Static __lMT261Grava   := .F.
Static __lMT261Proc    := .F.
Static __aMT261Itens   := {}
Static __lMT261Ord     := .F.
Static __lMT261Lk      := .F.
Static __oMT261Tmr     := Nil
Static __oMT261Dlg     := Nil
Static __lMT261NF      := .F.

/*/{Protheus.doc} MT261IsOA
Indica se a carga veio de Outras Acoes (ordem por produto).
@author Fernando Pessoa - TecSistem
@since 30/10/2026
@return logical, .T. se Outras Acoes
/*/
User Function MT261IsOA()
Return __lMT261FromOA

/*/{Protheus.doc} MT261IsRec
Indica se a inclusao da MATA261 veio da transferencia de importacao.
@author Fernando Pessoa - TecSistem
@since 30/10/2026
@return logical, .T. se carga automatica
/*/
User Function MT261IsRec()
Return __lMT261FromRec .Or. __lMT261Load

/*/{Protheus.doc} MTA261MNU
Ponto de entrada da MATA261.
Fernando Pessoa - TecSistem - 15/10/2026
A opcao Transf. Importacao foi retirada desta rotina.
A transferencia manual fica em Outras Acoes do enderecamento.
/*/
User Function MTA261MNU()

	Local aMenu As Array

	aMenu := {}

	If ValType(ParamIXB) == "A"
		If Len(ParamIXB) >= 1 .And. ValType(ParamIXB[1]) == "A"
			aMenu := ParamIXB[1]
		Else
			aMenu := aClone(ParamIXB)
		EndIf
	ElseIf Type("aRotina") == "A"
		aMenu := aRotina
	EndIf

Return aMenu

/*/{Protheus.doc} MT261TImp
Pede o processo, abre a inclusao padrao e marca carga automatica.
@type function
@author Fernando Pessoa - TecSistem
@since 05/10/2026
/*/
User Function MT261TImp()

	Local cConhec As Character
	Local nPosInc As Numeric
	Local cFunInc As Character
	Local bFunInc As Codeblock

	cConhec := Space(MT261TamSX3("D1_CONHEC", 20))
	nPosInc := 0
	cFunInc := ""
	bFunInc := {|| .T.}

	If !MT261AskConhec(@cConhec)
		Return Nil
	EndIf

	__cMT261HAWB := AllTrim(cConhec)
	__lMT261Load := .T.

	If Type("aRotina") != "A"
		__lMT261Load := .F.
		FWAlertInfo("Menu da MATA261 nao disponivel.", "Transf. Importacao")
		Return Nil
	EndIf

	nPosInc := aScan(aRotina, {|x| ValType(x) == "A" .And. Len(x) >= 4 .And. x[4] == 3})

	If nPosInc <= 0
		__lMT261Load := .F.
		FWAlertInfo("Opcao Incluir nao encontrada na MATA261.", "Transf. Importacao")
		Return Nil
	EndIf

	// Fernando Pessoa - TecSistem - 05/10/2026
	// Chama inclusao com parametros numericos validos (evita N->U no MsGetDados)
	If ValType(aRotina[nPosInc][2]) == "B"
		bFunInc := aRotina[nPosInc][2]
		Eval(bFunInc, Alias(), 0, 3)
	Else
		cFunInc := AllTrim(cValToChar(aRotina[nPosInc][2]))
		cFunInc := StrTran(cFunInc, "()", "")
		&(cFunInc + "(Alias(), 0, 3)")
	EndIf

	__lMT261Load := .F.

Return Nil

/*/{Protheus.doc} MT261Rec
Abre a inclusao da MATA261 com os itens do recebimento (CVENDMNT).
@type function
@author Fernando Pessoa - TecSistem
@since 15/10/2026
/*/
User Function MT261Rec(aItens, cHawb)

	Local cFunInc As Character
	Local aMenu As Array
	Local nPosInc As Numeric
	Local aMemUser As Array
	Local aOk As Array
	Local aRejeit As Array
	Local aSep As Array
	Local aAreaSDA As Array

	cFunInc := ""
	aMenu := {}
	nPosInc := 0
	aOk := {}
	aRejeit := {}

	If ValType(aItens) != "A" .Or. Len(aItens) == 0
		FWAlertInfo("Nenhum item do recebimento para transferir.", "Transf. Importacao")
		Return Nil
	EndIf

	// Fernando Pessoa - TecSistem - 23/10/2026
	// Processo no TXT: precisa estar preenchido antes da classificacao.
	__cMT261HAWB := AllTrim(cHawb)

	// Fernando Pessoa - TecSistem - 26/10/2026
	// Outras Acoes ja classificou (SBF x SDA). Nao reprocessa.
	If __lMT261FromOA
		aOk := aClone(aItens)
		__lMT261NF := .F.
	Else
		__lMT261NF := .T.
		// Fernando Pessoa - TecSistem - 29/12/2026
		// Produto + lote iguais (mesmo processo) viram uma unica linha,
		// antes de validar saldo e quantidade ja transferida.
		aItens := MT261Soma(aItens)
		// Fernando Pessoa - TecSistem - 16/10/2026
		// Barra "Processando" na classificacao (saldo, conferencia, ja transferido).
		aSep := {}
		Processa({|| aSep := MT261Separa(aItens)}, "Processando")
		If ValType(aSep) == "A" .And. Len(aSep) >= 2
			aOk := aSep[1]
			aRejeit := aSep[2]
		EndIf

		If Len(aRejeit) > 0
			MT261ShowTxt(aRejeit, .T.)
		EndIf
	EndIf

	If Len(aOk) == 0
		FWAlertInfo("Nenhum item conferido e com saldo para carregar na transferencia.", "Transf. Importacao")
		Return Nil
	EndIf

	__aMT261Itens := aClone(aOk)
	__lMT261FromRec := .T.
	__lMT261Load := .T.

	// Fernando Pessoa - TecSistem - 15/10/2026
	// Mesmas Private da Function Mata261 (mata261.prx).
	// lAutoma261 .F. abre a tela. A carga da grid fica no M261BCHOI.
	// Fernando Pessoa - TecSistem - 29/12/2026
	// Copia em Private: a Static __lMT261FromOA chega desligada no MT261CAB
	// (DEV03), embora a pilha ainda esteja dentro desta funcao.
	Private l261XOA    := __lMT261FromOA
	Private cCadastro  := "Transferencia Multipla"
	Private lMA261D3   := ExistBlock("MA261D3")
	Private lMA261Cpo  := ExistBlock("MA261CPO")
	Private lMA261Exc  := ExistBlock("MA261EXC")
	Private lMA261Est  := ExistBlock("MA261EST")
	Private lM261D3O   := ExistBlock("M261D3O")
	Private lLogMov    := GetMV("MV_IMPMOV")
	Private cCusMed    := GetMV("MV_CUSMED")
	Private nTotal     := 0
	Private nHdlPrv    := 0
	Private cLoteEst   := ""
	Private cArquivo   := ""
	Private lCriaHeade := .T.
	Private aRegSD3    := {}
	Private aMemos     := {}
	Private aRegPgSD3  := {}
	Private l240 := .F.
	Private l241 := .F.
	Private l242 := .F.
	Private l250 := .F.
	Private l261 := .T.
	Private l185 := .F.
	Private lAutoma261 := .F.
	Private nFCICalc   := SuperGetMV("MV_FCICALC", .F., 0)
	Private aLogSld    := {}
	Private aCtbDia    := {}
	Private aWmsCMovCP := {}
	// MsGetDados le aRotina[nOpc]; vazio gera "NOPC" e array 0 of 0.
	Private aRotina    := MT261MenuPad()

	Pergunte("MTA260", .F.)
	If cCusMed == "O"
		Private lDigita   := (mv_par01 == 1)
		Private lAglutina := (mv_par02 == 1)
		cLoteEst := IIf(SX5->(DbSeek(xFilial("SX5") + "09EST", .F.)), AllTrim(X5Descri()), "EST")
	EndIf

	If ExistBlock("MT261MEM")
		aMemUser := ExecBlock("MT261MEM", .F., .F.)
		If ValType(aMemUser) == "A"
			AEval(aMemUser, {|x| AAdd(aMemos, x)})
		EndIf
	EndIf

	// Fernando Pessoa - TecSistem - 27/10/2026
	// U_MT261AjF3 move a SDA para o armazem destino durante a tela.
	aAreaSDA := SDA->(FWGetArea())

	If FindFunction("A261Inclui")
		DbSelectArea("SD3")
		__lMT261Grava := .T.
		// Fernando Pessoa - TecSistem - 18/10/2026
		// Barra padrao. A tela da MATA261 abre por cima dela.
		Processa({|| A261Inclui("SD3", 0, 3)}, "Processando")
	ElseIf FindFunction("FwLoadMenuDef")
		aMenu := FwLoadMenuDef("MATA261")
		nPosInc := aScan(aMenu, {|x| ValType(x) == "A" .And. Len(x) >= 4 .And. x[4] == 3})
		If nPosInc > 0 .And. ValType(aMenu[nPosInc][2]) == "C"
			cFunInc := StrTran(AllTrim(aMenu[nPosInc][2]), "()", "")
			DbSelectArea("SD3")
			&(cFunInc + '("SD3", 0, 3)')
		Else
			__lMT261Load := .F.
			__lMT261FromRec := .F.
			__lMT261FromOA := .F.
			FWAlertWarning("Nao foi possivel abrir a inclusao da MATA261.", "Transf. Importacao")
		EndIf
	Else
		__lMT261Load := .F.
		__lMT261FromRec := .F.
		__lMT261FromOA := .F.
		__lMT261Grava := .F.
		FWAlertWarning("Nao foi possivel abrir a inclusao da MATA261.", "Transf. Importacao")
	EndIf

	SDA->(FWRestArea(aAreaSDA))

	__lMT261Load := .F.
	__lMT261FromRec := .F.
	__lMT261FromOA := .F.
	__lMT261Grava := .F.
	__lMT261NF := .F.

Return Nil

/*/{Protheus.doc} MT261Proc
Transferencia manual a partir do enderecamento (Outras Acoes).
Busca saldo SBF no AC/0, sem filtro de processo.
@type function
@author Fernando Pessoa - TecSistem
@since 15/10/2026
/*/
User Function MT261Proc()

	Local aSep As Array
	Local aOk As Array
	Local aRejeit As Array

	aSep := {}
	aOk := {}
	aRejeit := {}

	// Fernando Pessoa - TecSistem - 26/10/2026
	If !FWAlertYesNo("As transferencias so irao listar produtos com saldos disponiveis no armazem AC e Endereco 0. Deseja continuar?", "Transferencia")
		Return Nil
	EndIf

	__lMT261FromOA := .T.
	Processa({|| aSep := MT261SbfOA()}, "Processando")

	If ValType(aSep) == "A" .And. Len(aSep) >= 2
		aOk := aSep[1]
		aRejeit := aSep[2]
	EndIf

	If Len(aRejeit) > 0
		MT261ShowTxt(aRejeit, .T.)
	EndIf

	If Len(aOk) == 0
		__lMT261FromOA := .F.
		FWAlertInfo("Nenhum produto conferido com saldo no AC-0 para transferir.", "Transferencia")
		Return Nil
	EndIf

	U_MT261Rec(aOk, "")
	__lMT261FromOA := .F.

Return Nil

/*=================================================================
Funcao: MT261SbfOA
Info: Cruza SBF AC-0 (saldo > 0) com SDA. Nao conferido vai ao log.
Fernando Pessoa - TecSistem - 26/10/2026
*==================================================================*/
Static Function MT261SbfOA()

	Local aOk As Array
	Local aRej As Array
	Local aSbf As Array
	Local aSda As Array
	Local nI As Numeric
	Local nJ As Numeric
	Local nSaldo As Numeric
	Local cProd As Character
	Local cLote As Character
	Local cDesc As Character
	Local cUM As Character
	Local cDoc As Character
	Local lTemSda As Logical
	Local lNaoConf As Logical
	Local lTemConf As Logical
	Local cItem As Character
	Local cProc As Character
	Local aProcs As Array
	Local aDocsP As Array

	aOk := {}
	aDocsP := {}
	aRej := {}
	aSbf := {}
	aSda := {}
	cProc := ""
	aProcs := {}
	nI := 0
	nJ := 0
	nSaldo := 0
	cProd := ""
	cLote := ""
	cDesc := ""
	cUM := ""
	cDoc := ""
	lTemSda := .F.
	lNaoConf := .F.
	lTemConf := .F.
	cItem := ""

	ProcRegua(3)
	IncProc("Consultando saldo AC-0")
	aSbf := MT261GetSbf()

	IncProc("Cruzando enderecamento")
	aSda := MT261GetSda()

	IncProc("Classificando itens")
	ProcRegua(Max(Len(aSbf), 1))

	For nI := 1 To Len(aSbf)
		IncProc("Validando " + AllTrim(cValToChar(aSbf[nI, 1])))
		cProd := aSbf[nI, 1]
		cLote := aSbf[nI, 2]
		nSaldo := aSbf[nI, 3]
		lTemSda := .F.
		lNaoConf := .F.
		lTemConf := .F.
		cDoc := ""
		cItem := ""
		cProc := ""
		aProcs := {}
		aDocsP := {}

		For nJ := 1 To Len(aSda)
			If aSda[nJ, 1] != cProd
				Loop
			EndIf
			If !Empty(aSda[nJ, 2]) .And. !Empty(cLote) .And. aSda[nJ, 2] != cLote
				Loop
			EndIf
			lTemSda := .T.
			If aSda[nJ, 4]
				lTemConf := .T.
				If Empty(cDoc)
					cDoc := aSda[nJ, 3]
				EndIf
				If Len(aSda[nJ]) >= 5 .And. Empty(cItem)
					cItem := aSda[nJ, 5]
				EndIf
				// Fernando Pessoa - TecSistem - 29/12/2026
				// Processos com saldo ainda nao transferido (DA_XTRANSF <> S).
				If Len(aSda[nJ]) >= 7 .And. !aSda[nJ, 7] .And. !Empty(aSda[nJ, 6])
					If AScan(aProcs, {|x| x == aSda[nJ, 6]}) == 0
						AAdd(aProcs, aSda[nJ, 6])
					EndIf
				EndIf
				// Fernando Pessoa - TecSistem - 29/12/2026
				// Documentos conferidos e ainda nao transferidos: sao estes que
				// recebem DA_XTRANSF = S na gravacao (rateio da quantidade).
				If Len(aSda[nJ]) >= 7 .And. !aSda[nJ, 7] .And. !Empty(aSda[nJ, 3])
					If AScan(aDocsP, {|x| x == aSda[nJ, 3]}) == 0
						AAdd(aDocsP, aSda[nJ, 3])
					EndIf
				EndIf
			Else
				lNaoConf := .T.
			EndIf
		Next nJ

		If !lTemSda
			Loop
		EndIf

		cDesc := AllTrim(Posicione("SB1", 1, xFilial("SB1") + cProd, "B1_DESC"))
		cUM := AllTrim(Posicione("SB1", 1, xFilial("SB1") + cProd, "B1_UM"))

		// Fernando Pessoa - TecSistem - 29/12/2026
		// Processo so quando o saldo for de um unico processo; varios = em branco.
		If Len(aProcs) == 1
			cProc := aProcs[1]
		EndIf

		If lTemConf
			aAdd(aOk, {cProd, cDesc, cUM, cLote, CtoD(""), nSaldo, .T., .F., cDoc, .F., cItem, cProc, aClone(aDocsP)})
		EndIf
		If lNaoConf
			aAdd(aRej, {cProd, cDesc, nSaldo, cLote, "Produto nao conferido", cItem})
		EndIf
	Next nI

Return {aOk, aRej}

/*=================================================================
Funcao: MT261GetSbf
Info: Saldos SBF no AC endereco 0, agrupados por produto e lote.
Fernando Pessoa - TecSistem - 26/10/2026
*==================================================================*/
Static Function MT261GetSbf()

	Local aRet As Array
	Local cAlias As Character
	Local cQuery As Character
	Local nSaldo As Numeric

	aRet := {}
	cAlias := GetNextAlias()
	cQuery := ""
	nSaldo := 0

	cQuery := " SELECT RTRIM(BF.BF_PRODUTO) AS BF_PRODUTO, RTRIM(BF.BF_LOTECTL) AS BF_LOTECTL, SUM(BF.BF_QUANT) AS SALDO "
	cQuery += " FROM " + RetSqlName("SBF") + " BF "
	cQuery += " WHERE BF.D_E_L_E_T_ = ' ' "
	cQuery += " AND BF.BF_FILIAL = '" + xFilial("SBF") + "' "
	cQuery += " AND RTRIM(BF.BF_LOCAL) = '" + AllTrim(MT261_ARM_ORI) + "' "
	cQuery += " AND RTRIM(BF.BF_LOCALIZ) = '" + AllTrim(MT261_END_ORI) + "' "
	cQuery += " GROUP BY RTRIM(BF.BF_PRODUTO), RTRIM(BF.BF_LOTECTL) "
	cQuery += " HAVING SUM(BF.BF_QUANT) > 0 "
	cQuery += " ORDER BY 1, 2 "

	If Select(cAlias) > 0
		(cAlias)->(DbCloseArea())
	EndIf

	MPSysOpenQuery(cQuery, cAlias)

	While !(cAlias)->(Eof())
		nSaldo := MT261NumQuery(cAlias, "SALDO")
		If nSaldo > 0
			aAdd(aRet, {AllTrim((cAlias)->BF_PRODUTO), AllTrim((cAlias)->BF_LOTECTL), nSaldo})
		EndIf
		(cAlias)->(DbSkip())
	EndDo

	(cAlias)->(DbCloseArea())

Return aRet

/*=================================================================
Funcao: MT261GetSda
Info: SDA dos produtos com saldo no AC-0 (documento e conferido).
Fernando Pessoa - TecSistem - 26/10/2026
*==================================================================*/
Static Function MT261GetSda()

	Local aRet As Array
	Local cAlias As Character
	Local cQuery As Character
	Local lTemConf As Logical
	Local uConf As Variant
	Local lTemHawb As Logical
	Local lTemTrf As Logical
	Local cHawb As Character
	Local lTransf As Logical

	aRet := {}
	cAlias := GetNextAlias()
	cQuery := ""
	lTemConf := .F.
	uConf := Nil
	lTemHawb := .F.
	lTemTrf := .F.
	cHawb := ""
	lTransf := .F.

	DbSelectArea("SDA")
	lTemConf := (SDA->(FieldPos("DA_XCONF")) > 0)
	lTemHawb := (SDA->(FieldPos("DA_XHAWB")) > 0)
	lTemTrf := (SDA->(FieldPos("DA_XTRANSF")) > 0)

	cQuery := " SELECT SDA.DA_PRODUTO, SDA.DA_LOTECTL, SDA.DA_DOC "
	If lTemConf
		cQuery += ", SDA.DA_XCONF "
	EndIf
	// Fernando Pessoa - TecSistem - 29/12/2026 - Processo para a coluna da grade
	If lTemHawb
		cQuery += ", SDA.DA_XHAWB "
	EndIf
	If lTemTrf
		cQuery += ", SDA.DA_XTRANSF "
	EndIf
	If SDA->(FieldPos("DA_NUMSEQ")) > 0
		cQuery += ", ( SELECT MIN(D1.D1_ITEM) FROM " + RetSqlName("SD1") + " D1 "
		cQuery += " WHERE D1.D_E_L_E_T_ = ' ' "
		cQuery += " AND D1.D1_FILIAL = '" + xFilial("SD1") + "' "
		cQuery += " AND RTRIM(D1.D1_DOC) = RTRIM(SDA.DA_DOC) "
		cQuery += " AND RTRIM(D1.D1_SERIE) = RTRIM(SDA.DA_SERIE) "
		cQuery += " AND RTRIM(D1.D1_COD) = RTRIM(SDA.DA_PRODUTO) "
		cQuery += " AND RTRIM(SDA.DA_NUMSEQ) <> '' "
		cQuery += " AND RTRIM(D1.D1_NUMSEQ) = RTRIM(SDA.DA_NUMSEQ) ) AS D1_ITEM "
	Else
		cQuery += ", '' AS D1_ITEM "
	EndIf
	cQuery += " FROM " + RetSqlName("SDA") + " SDA "
	cQuery += " WHERE SDA.D_E_L_E_T_ = ' ' "
	cQuery += " AND SDA.DA_FILIAL = '" + xFilial("SDA") + "' "
	cQuery += " AND EXISTS ( "
	cQuery += "   SELECT 1 FROM " + RetSqlName("SBF") + " BF "
	cQuery += "   WHERE BF.D_E_L_E_T_ = ' ' "
	cQuery += "   AND BF.BF_FILIAL = '" + xFilial("SBF") + "' "
	cQuery += "   AND RTRIM(BF.BF_PRODUTO) = RTRIM(SDA.DA_PRODUTO) "
	cQuery += "   AND RTRIM(BF.BF_LOCAL) = '" + AllTrim(MT261_ARM_ORI) + "' "
	cQuery += "   AND RTRIM(BF.BF_LOCALIZ) = '" + AllTrim(MT261_END_ORI) + "' "
	cQuery += "   AND BF.BF_QUANT > 0 "
	cQuery += " ) "

	If Select(cAlias) > 0
		(cAlias)->(DbCloseArea())
	EndIf

	MPSysOpenQuery(cQuery, cAlias)

	While !(cAlias)->(Eof())
		uConf := .F.
		If lTemConf .And. (cAlias)->(FieldPos("DA_XCONF")) > 0
			uConf := MT261EhConf((cAlias)->DA_XCONF)
		EndIf
		cHawb := ""
		If lTemHawb
			cHawb := AllTrim(cValToChar((cAlias)->DA_XHAWB))
		EndIf
		lTransf := .F.
		If lTemTrf
			lTransf := MT261EhConf((cAlias)->DA_XTRANSF)
		EndIf
		aAdd(aRet, {;
			AllTrim((cAlias)->DA_PRODUTO),;
			AllTrim((cAlias)->DA_LOTECTL),;
			AllTrim((cAlias)->DA_DOC),;
			uConf,;
			Iif((cAlias)->(FieldPos("D1_ITEM")) > 0, AllTrim(cValToChar((cAlias)->D1_ITEM)), ""),;
			cHawb,;
			lTransf;
			})
		(cAlias)->(DbSkip())
	EndDo

	(cAlias)->(DbCloseArea())

Return aRet

/*/{Protheus.doc} M261BCHOI
Adiciona botao na tela de inclusao e preenche aCols antes do MsGetDados:New.
@type function
@author Fernando Pessoa - TecSistem
@since 05/10/2026
/*/
User Function M261BCHOI()

	Local aButtons As Array

	aButtons := {}

	// Fernando Pessoa - TecSistem - 30/10/2026
	// Permite pular linhas com endereco destino vazio.
	If Type("aHeader") == "A" .And. Len(aHeader) > 0
		U_MT261LibEn()
	EndIf

	// Fernando Pessoa - TecSistem - 15/10/2026
	// Sem botao na MATA261. A carga so ocorre quando vem do enderecamento.
	If __lMT261Load .And. Type("aHeader") == "A" .And. Len(aHeader) > 0
		If __lMT261FromRec
			// Fernando Pessoa - TecSistem - 29/12/2026
			// Coluna Processo antes de montar o aCols.
			MT261AddHawb()
			MT261LoadRec()
		EndIf
		// Fernando Pessoa - TecSistem - 23/10/2026
		// F3 do endereco destino usa o armazem destino (01), nao o AC.
		U_MT261AjF3()
		__lMT261Load := .F.
		__lMT261FromRec := .F.
	EndIf

	// Fernando Pessoa - TecSistem - 29/12/2026
	// Os botoes de ordenacao (Outras Acoes do enderecamento) ficam no
	// cabecalho da tela (MT261CAB / MT261BtnOrd): o menu Outras Acoes da
	// MATA261 nao exibe os botoes retornados por este ponto de entrada.

Return aButtons

/*/{Protheus.doc} MT261LibEn
Troca o valid do endereco destino para permitir vazio na navegacao da grade.
@author Fernando Pessoa - TecSistem
@since 30/10/2026
/*/
User Function MT261LibEn()

	Local nPos As Numeric

	nPos := 0

	If Type("aHeader") != "A" .Or. Len(aHeader) == 0
		Return Nil
	EndIf

	nPos := MT261PosCampo("D3_LOCALIZ", .T.)
	If nPos <= 0
		Return Nil
	EndIf

	If Len(aHeader[nPos]) >= 6
		aHeader[nPos][6] := "U_MT261VlDz()"
	EndIf

Return Nil

/*/{Protheus.doc} MT261VlDz
Valid do endereco destino: vazio libera a linha; preenchido chama A261Locali(2).
@author Fernando Pessoa - TecSistem
@since 30/10/2026
@return logical, .T. se vazio ou se a localizacao destino for valida
/*/
User Function MT261VlDz()

	Local lRet As Logical
	Local cLoc As Character
	Local cVar As Character

	lRet := .T.
	cLoc := ""
	cVar := AllTrim(ReadVar())

	If Empty(cVar)
		Return .T.
	EndIf

	cLoc := &(cVar)
	If Empty(cLoc)
		Return .T.
	EndIf

	lRet := A261Locali(2)

Return lRet

/*/{Protheus.doc} MT261LnOk
LinhaOK da MATA261: se o endereco destino estiver vazio, nao critica
saldo enderecado (SALDOLOCLZ) nem demais regras da linha. Essa linha
nao sera gravada no A261TOK.
@author Fernando Pessoa - TecSistem
@since 30/10/2026
@param o, object, objeto do GetDados (opcional)
@param nLinha, numeric, linha do aCols (opcional; usa n)
@return logical, .T. se a linha pode ser abandonada
/*/
User Function MT261LnOk(o, nLinha)

	Local nEndDes As Numeric
	Local nLin As Numeric
	Local nDel As Numeric
	Local lRet As Logical

	Default nLinha := 0

	nEndDes := 0
	nLin := 0
	nDel := 0
	lRet := .T.

	If nLinha > 0
		nLin := nLinha
	ElseIf Type("n") == "N"
		nLin := n
	EndIf

	If Type("aHeader") == "A" .And. Type("aCols") == "A" .And. nLin > 0 .And. nLin <= Len(aCols)
		nDel := Len(aHeader) + 1
		If Len(aCols[nLin]) >= nDel .And. aCols[nLin][nDel]
			Return .T.
		EndIf
		nEndDes := MT261PosCampo("D3_LOCALIZ", .T.)
		If nEndDes > 0 .And. nEndDes <= Len(aCols[nLin])
			If Empty(aCols[nLin][nEndDes])
				Return .T.
			EndIf
		EndIf
	EndIf

	If nLin > 0
		lRet := A261LinOk(o, nLin)
	Else
		lRet := A261LinOk(o)
	EndIf

Return lRet

/*/{Protheus.doc} MT261AddIt
Coloca Item NF na primeira coluna da MATA261 (chamado pelo MA261CPO).
@author Fernando Pessoa - TecSistem
@since 30/10/2026
/*/
User Function MT261AddIt()

	If !__lMT261FromOA
		MT261AddItem()
	EndIf

Return Nil

/*/{Protheus.doc} MT261CAB
Apos o painel do cabecalho: agenda reordenacao da grade (Item NF).
@author Fernando Pessoa - TecSistem
@since 30/10/2026
/*/
User Function MT261CAB()

	Local oPanel As Object
	Local oWnd As Object
	Local lOA As Logical

	oPanel := Nil
	oWnd := Nil
	lOA := .F.

	If ValType(ParamIXB) == "A" .And. Len(ParamIXB) >= 1 .And. ValType(ParamIXB[1]) == "O"
		oPanel := ParamIXB[1]
		BEGIN SEQUENCE
			oWnd := oPanel:oWnd
		RECOVER
			oWnd := Nil
		END SEQUENCE
	EndIf

	// Fernando Pessoa - TecSistem - 29/12/2026
	// Transferir Saldos do AC-0: botoes de ordenacao no cabecalho.
	lOA := __lMT261FromOA
	If !lOA .And. Type("l261XOA") == "L"
		lOA := l261XOA
	EndIf
	If lOA .And. ValType(oPanel) == "O"
		MT261BtnOrd(oPanel)
	EndIf

	If ValType(oWnd) != "O"
		oWnd := GetWndDefault()
	EndIf

	If ValType(oWnd) != "O"
		Return Nil
	EndIf

	__oMT261Dlg := oWnd
	__lMT261Lk := .T.
	If __lMT261NF
		__lMT261Ord := .T.
	EndIf

	MT261SetTm(oWnd)
	If ValType(oPanel) == "O"
		MT261SetTm(oPanel)
	EndIf
	MT261ArmTmr(oWnd)

Return Nil

Static Function MT261AddItem()

	Local aCol As Array
	Local nPos As Numeric
	Local nX As Numeric
	Local nTam As Numeric
	Local cPic As Character

	aCol := {}
	nPos := 0
	nX := 0
	nTam := 4
	cPic := "@!"

	If Type("aHeader") != "A" .Or. Len(aHeader) == 0
		Return Nil
	EndIf

	nPos := aScan(aHeader, {|x| Upper(AllTrim(cValToChar(x[2]))) == "D3_ITEMGRD"})
	If nPos == 1
		aHeader[1][1] := "Item NF"
		Return Nil
	EndIf

	If nPos > 1
		aCol := aClone(aHeader[nPos])
		aCol[1] := "Item NF"
		ADel(aHeader, nPos)
		ASize(aHeader, Len(aHeader) - 1)
		MT261HdrIns(aCol)
		Return Nil
	EndIf

	nPos := aScan(aHeader, {|x| Upper(AllTrim(cValToChar(x[2]))) == "D1_ITEM"})
	If nPos == 1
		Return Nil
	EndIf
	If nPos > 1
		aCol := aClone(aHeader[nPos])
		aCol[1] := "Item NF"
		ADel(aHeader, nPos)
		ASize(aHeader, Len(aHeader) - 1)
		MT261HdrIns(aCol)
		Return Nil
	EndIf

	nTam := MT261TamSX3("D1_ITEM", 4)
	cPic := PesqPict("SD1", "D1_ITEM")
	If Empty(cPic)
		cPic := "@!"
	EndIf
	aCol := {"Item NF", "D1_ITEM", cPic, nTam, 0, "", Chr(0) + Chr(0) + Chr(1), "C", "SD1", ""}
	MT261HdrIns(aCol)

Return Nil

Static Function MT261HdrIns(aCol)

	Local nX As Numeric

	nX := 0

	If Type("aHeader") != "A" .Or. Len(aHeader) == 0
		AAdd(aHeader, aClone(aCol))
		Return Nil
	EndIf

	AAdd(aHeader, aClone(aHeader[Len(aHeader)]))
	nX := Len(aHeader)
	While nX > 1
		aHeader[nX] := aClone(aHeader[nX - 1])
		nX--
	End
	aHeader[1] := aClone(aCol)

Return Nil

Static Function MT261FmtItem(cItemNf, nCol)

	Local cRet As Character
	Local nTam As Numeric
	Local cItem As Character

	cRet := ""
	nTam := 4
	cItem := AllTrim(cValToChar(cItemNf))

	If Type("aHeader") == "A" .And. nCol > 0 .And. nCol <= Len(aHeader) .And. Len(aHeader[nCol]) >= 4
		nTam := aHeader[nCol, 4]
	EndIf
	If ValType(nTam) != "N" .Or. nTam <= 0
		nTam := 4
	EndIf
	If Len(cItem) > nTam
		cRet := Right(cItem, nTam)
	Else
		cRet := PadR(cItem, nTam)
	EndIf

Return cRet

Static Function MT261SetTm(oWnd)

	If ValType(oWnd) != "O"
		Return Nil
	EndIf

	If AttIsMemberOf(oWnd, "bGotFocus")
		oWnd:bGotFocus := {|| MT261Reord()}
	EndIf
	If AttIsMemberOf(oWnd, "nTimer") .And. AttIsMemberOf(oWnd, "bTimer")
		oWnd:nTimer := 500
		oWnd:bTimer := {|| MT261Reord()}
	EndIf

Return Nil

Static Function MT261ArmTmr(oWnd)

	__lMT261Lk := .T.

	If ValType(oWnd) != "O"
		If Type("oMainWnd") == "O"
			oWnd := oMainWnd
		EndIf
	EndIf
	If ValType(oWnd) != "O"
		Return Nil
	EndIf

	__oMT261Dlg := oWnd

	If ValType(__oMT261Tmr) == "O"
		__oMT261Tmr:End()
		__oMT261Tmr := Nil
	EndIf

	BEGIN SEQUENCE
		__oMT261Tmr := TTimer():New(600, {|| MT261Reord()}, oWnd)
		If ValType(__oMT261Tmr) == "O"
			__oMT261Tmr:Activate()
		EndIf
	RECOVER
		__oMT261Tmr := Nil
	END SEQUENCE

Return Nil

Static Function MT261Reord()

	Local oGrid As Object

	oGrid := Nil

	If ValType(__oMT261Tmr) == "O"
		__oMT261Tmr:End()
		__oMT261Tmr := Nil
	EndIf

	If ValType(__oMT261Dlg) == "O"
		If AttIsMemberOf(__oMT261Dlg, "nTimer")
			__oMT261Dlg:nTimer := 0
		EndIf
		If AttIsMemberOf(__oMT261Dlg, "bTimer")
			__oMT261Dlg:bTimer := {|| .T.}
		EndIf
	EndIf

	If __lMT261Lk
		__lMT261Lk := .F.
		oGrid := MT261FndGd(__oMT261Dlg)
		If ValType(oGrid) != "O"
			oGrid := MT261FndGI()
		EndIf
		MT261SetLk(oGrid)
	EndIf

	If !__lMT261Ord .Or. !__lMT261NF
		Return Nil
	EndIf
	__lMT261Ord := .F.

	If Type("aHeader") != "A" .Or. Type("aCols") != "A" .Or. Len(__aMT261Itens) == 0
		Return Nil
	EndIf

	MT261LoadRec()

	oGrid := MT261FndGd(__oMT261Dlg)
	If ValType(oGrid) != "O"
		oGrid := MT261FndGI()
	EndIf
	If ValType(oGrid) == "O"
		MT261Aplica(oGrid)
	Else
		MT261RefreshGrid()
	EndIf

Return Nil

Static Function MT261SetLk(oGrid)

	Local lOk As Logical

	lOk := .F.

	If ValType(oGrid) != "O"
		If Type("oGet") == "O"
			oGrid := oGet
		ElseIf Type("oGetDados") == "O"
			oGrid := oGetDados
		ElseIf Type("oGetDad") == "O"
			oGrid := oGetDad
		EndIf
	EndIf

	If ValType(oGrid) != "O"
		Return lOk
	EndIf

	If AttIsMemberOf(oGrid, "cLinhaOk")
		oGrid:cLinhaOk := "U_MT261LnOk"
		lOk := .T.
	EndIf
	If AttIsMemberOf(oGrid, "cLinOK")
		oGrid:cLinOK := "U_MT261LnOk"
		lOk := .T.
	EndIf
	If AttIsMemberOf(oGrid, "bLinhaOk")
		oGrid:bLinhaOk := {|| U_MT261LnOk()}
		lOk := .T.
	EndIf
	If AttIsMemberOf(oGrid, "bLinOk")
		oGrid:bLinOk := {|| U_MT261LnOk()}
		lOk := .T.
	EndIf
	If AttIsMemberOf(oGrid, "bLineOk")
		oGrid:bLineOk := {|| U_MT261LnOk()}
		lOk := .T.
	EndIf

Return lOk

Static Function MT261FndGI()

	Local oGrid As Object

	oGrid := Nil

	If Type("oGet") == "O"
		oGrid := MT261SeGrid(oGet)
	EndIf
	If ValType(oGrid) != "O" .And. Type("oGetDados") == "O"
		oGrid := MT261SeGrid(oGetDados)
	EndIf
	If ValType(oGrid) != "O" .And. Type("oGetDad") == "O"
		oGrid := MT261SeGrid(oGetDad)
	EndIf
	If ValType(oGrid) != "O" .And. Type("oMainWnd") == "O"
		oGrid := MT261FndGd(oMainWnd)
	EndIf

Return oGrid

Static Function MT261SeGrid(oObj)

	Local oRet As Object

	oRet := Nil
	If ValType(oObj) == "O" .And. AttIsMemberOf(oObj, "aCols")
		oRet := oObj
	EndIf

Return oRet

Static Function MT261FndGd(oWnd)

	Local oRet As Object
	Local oCtrl As Object
	Local nI As Numeric

	oRet := Nil
	oCtrl := Nil
	nI := 0

	If ValType(oWnd) != "O"
		Return oRet
	EndIf

	oRet := MT261SeGrid(oWnd)
	If ValType(oRet) == "O"
		Return oRet
	EndIf

	If AttIsMemberOf(oWnd, "oBrowse")
		oRet := MT261SeGrid(oWnd:oBrowse)
		If ValType(oRet) == "O"
			Return oRet
		EndIf
	EndIf

	If AttIsMemberOf(oWnd, "aControls") .And. ValType(oWnd:aControls) == "A"
		For nI := 1 To Len(oWnd:aControls)
			oCtrl := oWnd:aControls[nI]
			oRet := MT261FndGd(oCtrl)
			If ValType(oRet) == "O"
				Return oRet
			EndIf
		Next nI
	EndIf

	If AttIsMemberOf(oWnd, "oWndClient")
		oRet := MT261FndGd(oWnd:oWndClient)
	EndIf

Return oRet

Static Function MT261Aplica(oGrid)

	If ValType(oGrid) != "O"
		Return Nil
	EndIf

	If AttIsMemberOf(oGrid, "lSort")
		oGrid:lSort := .F.
	EndIf
	If AttIsMemberOf(oGrid, "oBrowse") .And. ValType(oGrid:oBrowse) == "O"
		If AttIsMemberOf(oGrid:oBrowse, "lSort")
			oGrid:oBrowse:lSort := .F.
		EndIf
	EndIf
	If AttIsMemberOf(oGrid, "aCols")
		oGrid:aCols := aCols
	EndIf
	If AttIsMemberOf(oGrid, "nAt")
		oGrid:nAt := 1
	EndIf
	If AttIsMemberOf(oGrid, "ForceRefresh")
		oGrid:ForceRefresh()
	ElseIf AttIsMemberOf(oGrid, "Refresh")
		oGrid:Refresh()
	EndIf

	If FindFunction("GetDRefresh")
		GetDRefresh()
	EndIf

	MT261SetLk(oGrid)

Return Nil

/*/{Protheus.doc} MT261Carga
Carrega itens do processo na grid (somente com aHeader/aCols/oGetDados prontos).
@type function
@author Fernando Pessoa - TecSistem
@since 05/10/2026
/*/
User Function MT261Carga()

	Local aArea As Array
	Local cConhec As Character
	Local lOk As Logical

	aArea := FWGetArea()
	cConhec := ""
	lOk := .F.

	If !MT261TelaOk()
		FWAlertInfo("Abra a tela de inclusao da MATA261 para carregar a importacao.", "Transf. Importacao")
		FWRestArea(aArea)
		Return Nil
	EndIf

	If !Empty(__cMT261HAWB)
		cConhec := __cMT261HAWB
	Else
		cConhec := Space(MT261TamSX3("D1_CONHEC", 20))
		If !MT261AskConhec(@cConhec)
			FWRestArea(aArea)
			Return Nil
		EndIf
		__cMT261HAWB := AllTrim(cConhec)
	EndIf

	FWMsgRun(, {|oSay| lOk := MT261LoadGrid(cConhec, oSay)}, "Transf. Importacao", "Carregando itens do processo...")

	If lOk
		MT261RefreshGrid()
	EndIf

	FWRestArea(aArea)

Return Nil

/*/{Protheus.doc} A261TOK
Validacao TudoOk: linhas sem Endereco Destino sao desconsideradas apos confirmacao.
@type function
@author Fernando Pessoa - TecSistem
@since 05/10/2026
/*/
User Function A261TOK()

	Local lRet As Logical
	Local nEndDes As Numeric
	Local nLin As Numeric
	Local lTemVazio As Logical

	lRet := .T.
	nEndDes := 0
	nLin := 0
	lTemVazio := .F.

	If Type("aHeader") != "A" .Or. Type("aCols") != "A"
		Return lRet
	EndIf

	nEndDes := MT261PosTitulo({"END. DEST.", "ENDERECO DEST.", "ENDERECO DESTINO", "END.DEST.", "END DEST."})

	If nEndDes <= 0
		nEndDes := MT261PosCampo("D3_LOCALIZ", .T.)
	EndIf

	If nEndDes <= 0
		Return lRet
	EndIf

	For nLin := 1 To Len(aCols)
		If Len(aCols[nLin]) >= Len(aHeader) + 1 .And. !aCols[nLin][Len(aHeader) + 1]
			If Empty(aCols[nLin][nEndDes])
				lTemVazio := .T.
				Exit
			EndIf
		EndIf
	Next nLin

	If lTemVazio
		If !FWAlertYesNo("ATENCAO: As linhas com 'Endereco Destino' vazio, nao serao salvas e o saldo continuara no 'AC'. Deseja continuar?", "Atencao")
			Return .F.
		EndIf

		For nLin := 1 To Len(aCols)
			If Len(aCols[nLin]) >= Len(aHeader) + 1 .And. !aCols[nLin][Len(aHeader) + 1]
				If Empty(aCols[nLin][nEndDes])
					aCols[nLin][Len(aHeader) + 1] := .T.
				EndIf
			EndIf
		Next nLin

		MT261RefreshGrid()
	EndIf

Return lRet

/*/{Protheus.doc} MT261GetHAWB
Retorna o conhecimento informado para gravacao no SD3.
Sem processo no cabecalho (Outras Acoes), usa a coluna Processo (D3_HAWB)
da linha em gravacao, preenchida so quando o saldo e de um unico processo.
@type function
@author Fernando Pessoa - TecSistem
@since 05/10/2026
@return character, Processo (conhecimento) para o D3_HAWB
/*/
User Function MT261GetHAWB()

	Local cRet As Character
	Local nPos As Numeric

	cRet := __cMT261HAWB
	nPos := 0

	// Fernando Pessoa - TecSistem - 29/12/2026
	// A coluna Processo so existe na grade aberta pela Transf. Importacao.
	If Empty(cRet) .And. Type("aHeader") == "A" .And. Type("aCols") == "A" .And. Type("n") == "N"
		nPos := AScan(aHeader, {|x| ValType(x) == "A" .And. AllTrim(x[2]) == "D3_HAWB"})
		If nPos > 0 .And. n > 0 .And. n <= Len(aCols)
			cRet := AllTrim(cValToChar(aCols[n, nPos]))
		EndIf
	EndIf

Return cRet

//-------------------------------------------------------------------
Static Function MT261TelaOk()

	Local lOk As Logical

	lOk := Type("aHeader") == "A" .And. Type("aCols") == "A" .And. Len(aHeader) > 0

	If lOk .And. Type("oGetDados") != "O" .And. Type("oGetDad") != "O"
		// Em algumas releases o objeto pode ter outro nome; aHeader/aCols bastam apos a tela aberta via botao
		lOk := .T.
	EndIf

Return lOk

Static Function MT261AskConhec(cConhec, cCampo)

	Local lRet As Logical
	Local oDlg As Object
	Local oGet As Object
	Local oSay As Object
	Local oBtnOk As Object
	Local oBtnCan As Object
	Local cGet As Character
	Local lOk As Logical
	Local cRotulo As Character

	Default cCampo := "DA_XHAWB"

	lRet := .F.
	lOk := .F.
	cRotulo := "Numero do processo (" + cCampo + "):"
	cGet := PadR(AllTrim(cConhec), MT261TamSX3(cCampo, 20))

	DEFINE MSDIALOG oDlg TITLE "Transferencia" FROM 000, 000 TO 145, 430 PIXEL

	@ 015, 010 SAY oSay PROMPT cRotulo SIZE 200, 10 OF oDlg PIXEL
	@ 030, 010 MSGET oGet VAR cGet SIZE 195, 10 OF oDlg PIXEL PICTURE "@!"

	@ 055, 095 BUTTON oBtnOk  PROMPT "Confirmar" SIZE 050, 013 OF oDlg PIXEL ACTION (IIf(!Empty(AllTrim(cGet)), (lOk := .T., oDlg:End()), FWAlertWarning("Informe o numero do processo.", "Atencao")))
	@ 055, 150 BUTTON oBtnCan PROMPT "Cancelar"  SIZE 050, 013 OF oDlg PIXEL ACTION (lOk := .F., oDlg:End())

	ACTIVATE MSDIALOG oDlg CENTERED

	If lOk
		cConhec := AllTrim(cGet)
		lRet := !Empty(cConhec)
	EndIf

Return lRet

/*/{Protheus.doc} MT261BuscaSDA
Itens do enderecamento pelo processo DA_XHAWB.
Fernando Pessoa - TecSistem - 15/10/2026
/*/
Static Function MT261BuscaSDA(cProc)

	Local aRet As Array
	Local cAlias As Character
	Local cQuery As Character
	Local cDesc As Character
	Local cUM As Character
	Local nQtd As Numeric
	Local uConf As Variant
	Local cProd As Character
	Local nTamHawb As Numeric

	aRet := {}
	cAlias := GetNextAlias()
	cQuery := ""
	cDesc := ""
	cUM := ""
	nQtd := 0
	uConf := Nil
	cProd := ""
	nTamHawb := 20
	cProc := AllTrim(cProc)

	If Select("SDA") == 0
		DbSelectArea("SDA")
	EndIf

	// Fernando Pessoa - TecSistem - 29/10/2026
	// DA_XHAWB real; SDA sem carga ainda usa D1_CONHEC.
	cQuery := " SELECT SDA.DA_PRODUTO, SDA.DA_LOTECTL, SDA.DA_DOC, SDA.DA_XQTDREC, SDA.DA_QTDORI, SDA.DA_XCONF, SDA.DA_XTRANSF "
	cQuery += " FROM " + RetSqlName("SDA") + " SDA "
	cQuery += " WHERE SDA.D_E_L_E_T_ = ' ' "
	cQuery += " AND SDA.DA_FILIAL = '" + xFilial("SDA") + "' "
	If SDA->(FieldPos("DA_XHAWB")) > 0
		// Fernando Pessoa - TecSistem - 30/10/2026
		nTamHawb := TamSX3("DA_XHAWB")[1]
		If nTamHawb <= 0
			nTamHawb := 20
		EndIf
		cQuery += " AND SDA.DA_XHAWB = '" + PadR(cProc, nTamHawb) + "' "
	Else
		cQuery += " AND EXISTS ( "
		cQuery += "   SELECT 1 FROM " + RetSqlName("SD1") + " D1 "
		cQuery += "   WHERE D1.D_E_L_E_T_ = ' ' "
		cQuery += "   AND D1.D1_FILIAL = '" + xFilial("SD1") + "' "
		cQuery += "   AND RTRIM(D1.D1_COD) = RTRIM(SDA.DA_PRODUTO) "
		cQuery += "   AND RTRIM(D1.D1_DOC) = RTRIM(SDA.DA_DOC) "
		cQuery += "   AND RTRIM(D1.D1_CONHEC) = '" + cProc + "' "
		cQuery += " ) "
	EndIf
	cQuery += " ORDER BY SDA.DA_PRODUTO, SDA.DA_LOTECTL "

	If Select(cAlias) > 0
		(cAlias)->(DbCloseArea())
	EndIf

	MPSysOpenQuery(cQuery, cAlias)

	While !(cAlias)->(Eof())

		cProd := (cAlias)->DA_PRODUTO
		cDesc := AllTrim(Posicione("SB1", 1, xFilial("SB1") + cProd, "B1_DESC"))
		cUM := AllTrim(Posicione("SB1", 1, xFilial("SB1") + cProd, "B1_UM"))
		nQtd := (cAlias)->DA_XQTDREC
		If ValType(nQtd) != "N"
			nQtd := Val(cValToChar(nQtd))
		EndIf
		// Fernando Pessoa - TecSistem - 23/10/2026
		// Outras Acoes: DA_XQTDREC pode estar zerado se a conferencia nao gravou.
		If nQtd <= 0
			nQtd := (cAlias)->DA_QTDORI
			If ValType(nQtd) != "N"
				nQtd := Val(cValToChar(nQtd))
			EndIf
		EndIf

		uConf := (cAlias)->DA_XCONF

		aAdd(aRet, {;
			AllTrim(cProd),;
			cDesc,;
			cUM,;
			AllTrim((cAlias)->DA_LOTECTL),;
			CtoD(""),;
			nQtd,;
			MT261EhConf(uConf),;
			.F.,;
			AllTrim((cAlias)->DA_DOC),;
			MT261EhConf((cAlias)->DA_XTRANSF);
			})

		(cAlias)->(DbSkip())

	EndDo

	(cAlias)->(DbCloseArea())

Return aRet

Static Function MT261EhConf(uVal)

	Local lRet As Logical
	Local cVal As Character

	lRet := .F.
	cVal := ""

	If ValType(uVal) == "L"
		lRet := uVal
	ElseIf ValType(uVal) == "C"
		cVal := Upper(AllTrim(uVal))
		lRet := (cVal == "S" .Or. cVal == "T" .Or. cVal == ".T." .Or. cVal == "TRUE" .Or. cVal == "SIM" .Or. cVal == "1")
	ElseIf ValType(uVal) == "N"
		lRet := (uVal == 1)
	EndIf

Return lRet

/*/{Protheus.doc} MT261LoadRec
Itens do recebimento. Grid apenas com saldo e conferido.
Quantidade = quantidade do documento.
Fernando Pessoa - TecSistem - 15/10/2026
/*/
Static Function MT261LoadRec()

	Local aOrdena As Array
	Local aRejeit As Array
	Local aLinha As Array
	Local nI As Numeric
	Local nSaldo As Numeric
	Local nQtd As Numeric
	Local lConf As Logical
	Local cProd As Character
	Local cDesc As Character
	Local cUM As Character
	Local cLote As Character
	Local dValid As Date
	Local cMotivo As Character
	Local cChave As Character
	Local cItemNf As Character
	Local cProc As Character

	aOrdena := {}
	aRejeit := {}
	aLinha := {}
	cProc := ""
	nI := 0
	nSaldo := 0
	nQtd := 0
	lConf := .F.
	cProd := ""
	cDesc := ""
	cUM := ""
	cLote := ""
	dValid := CtoD("")
	cMotivo := ""
	cChave := ""
	cItemNf := ""

	For nI := 1 To Len(__aMT261Itens)

		cProd := AllTrim(cValToChar(__aMT261Itens[nI, 1]))
		cDesc := AllTrim(cValToChar(__aMT261Itens[nI, 2]))
		cUM := AllTrim(cValToChar(__aMT261Itens[nI, 3]))
		cLote := AllTrim(cValToChar(__aMT261Itens[nI, 4]))
		dValid := __aMT261Itens[nI, 5]
		nQtd := __aMT261Itens[nI, 6]
		lConf := __aMT261Itens[nI, 7]

		If ValType(dValid) != "D"
			dValid := CtoD("")
		EndIf
		If ValType(nQtd) != "N"
			nQtd := Val(cValToChar(nQtd))
		EndIf
		If ValType(lConf) != "L"
			lConf := .F.
		EndIf

		// Fernando Pessoa - TecSistem - 28/10/2026
		// Classificacao ja foi feita (conferencia ou Outras Acoes).
		If nQtd > 0
			cItemNf := ""
			If Len(__aMT261Itens[nI]) >= 11
				cItemNf := AllTrim(cValToChar(__aMT261Itens[nI, 11]))
			EndIf
			// Fernando Pessoa - TecSistem - 29/12/2026
			// Processo da linha (Outras Acoes) ou o da conferencia.
			cProc := ""
			If Len(__aMT261Itens[nI]) >= 12 .And. ValType(__aMT261Itens[nI, 12]) == "C"
				cProc := AllTrim(__aMT261Itens[nI, 12])
			EndIf
			If Empty(cProc) .And. __lMT261NF
				cProc := AllTrim(__cMT261HAWB)
			EndIf
			aLinha := MT261BuildRow(cProd, cDesc, cUM, cLote, dValid, nQtd, cItemNf, cProc)
			If Len(aLinha) > 0
				// Fernando Pessoa - TecSistem - 29/12/2026
				// Conferencia: mesma ordem da grid da conferencia.
				If __lMT261NF
					cChave := StrZero(nI, 8)
				Else
					cChave := PadR(Upper(AllTrim(cProd)), 30) + StrZero(nI, 8)
				EndIf
				aAdd(aOrdena, {cChave, aClone(aLinha)})
			EndIf
		EndIf

	Next nI

	// Fernando Pessoa - TecSistem - 15/10/2026
	// O TXT ja foi exibido antes de abrir a inclusao.
	If Len(aOrdena) == 0
		aCols := { MT261LinhaVazia() }
		Return .F.
	EndIf

	// Fernando Pessoa - TecSistem - 30/10/2026
	// Outras Acoes: produto. Conferencia: ordem da grid da conferencia (29/12/2026).
	aOrdena := aSort(aOrdena,,, {|x, y| x[1] < y[1]})

	aCols := {}
	For nI := 1 To Len(aOrdena)
		aAdd(aCols, aClone(aOrdena[nI, 2]))
	Next nI

Return .T.

Static Function MT261LoadGrid(cConhec, oSay)

	Local aArea As Array
	Local aItens As Array
	Local aRejeit As Array
	Local aLinha As Array
	Local aOrdena As Array
	Local aSeen As Array
	Local nI As Numeric
	Local nSaldo As Numeric
	Local cProd As Character
	Local cLote As Character
	Local dValid As Date
	Local cDesc As Character
	Local cChave As Character

	Default oSay := Nil

	aArea := FWGetArea()
	aItens := {}
	aRejeit := {}
	aLinha := {}
	aOrdena := {}
	aSeen := {}
	nI := 0
	nSaldo := 0
	cProd := ""
	cLote := ""
	dValid := CtoD("")
	cDesc := ""
	cChave := ""

	cConhec := AllTrim(cConhec)

	If Empty(cConhec)
		FWAlertWarning("Informe o numero do processo.", "Transf. Importacao")
		FWRestArea(aArea)
		Return .F.
	EndIf

	If ValType(oSay) == "O"
		oSay:SetText("Consultando itens do processo " + cConhec + "...")
	EndIf

	aItens := MT261GetItensSD1(cConhec)

	If Len(aItens) == 0
		FWAlertInfo("Nenhum item encontrado para o processo informado.", "Transf. Importacao")
		FWRestArea(aArea)
		Return .F.
	EndIf

	For nI := 1 To Len(aItens)

		cProd := aItens[nI, 1]
		cLote := aItens[nI, 2]
		dValid := aItens[nI, 3]
		cDesc := aItens[nI, 4]
		cChave := Upper(AllTrim(cProd)) + "|" + Upper(AllTrim(cLote))

		If aScan(aSeen, {|x| x == cChave}) > 0
			Loop
		EndIf

		aAdd(aSeen, cChave)

		If ValType(oSay) == "O"
			oSay:SetText("Validando saldo: " + cProd)
		EndIf

		nSaldo := MT261SaldoAC(cProd, cLote)

		If nSaldo <= 0
			aAdd(aRejeit, {cProd, cDesc, aItens[nI, 5], cLote, MT261_MSG_SLD})
			Loop
		EndIf

		aLinha := MT261BuildRow(cProd, cDesc, aItens[nI, 6], cLote, dValid, nSaldo)

		If Len(aLinha) > 0
			aAdd(aOrdena, {Upper(AllTrim(cProd)), aClone(aLinha)})
		EndIf

	Next nI

	If Len(aRejeit) > 0
		MT261ShowTxt(aRejeit)
	EndIf

	If Len(aOrdena) == 0
		FWAlertInfo("Nenhum item com saldo no AC-0 para carregar na grid.", "Transf. Importacao")
		FWRestArea(aArea)
		Return .F.
	EndIf

	aOrdena := aSort(aOrdena,,, {|x, y| x[1] < y[1]})

	aCols := {}
	For nI := 1 To Len(aOrdena)
		aAdd(aCols, aClone(aOrdena[nI, 2]))
	Next nI

	__cMT261HAWB := cConhec

	FWRestArea(aArea)

Return .T.

Static Function MT261GetItensSD1(cConhec)

	Local aRet As Array
	Local cAlias As Character
	Local cQuery As Character
	Local cFilSD1 As Character
	Local nTamCon As Numeric

	aRet := {}
	cAlias := GetNextAlias()
	cQuery := ""
	cFilSD1 := xFilial("SD1")
	nTamCon := MT261TamSX3("D1_CONHEC", 20)

	cQuery := " SELECT D1.D1_COD, D1.D1_LOTECTL, D1.D1_DTVALID, D1.D1_QUANT, " + ;
		" D1.D1_UM, D1.D1_LOCAL, B1.B1_DESC " + ;
		" FROM " + RetSqlName("SD1") + " D1 " + ;
		" LEFT JOIN " + RetSqlName("SB1") + " B1 ON " + ;
		" B1.B1_COD = D1.D1_COD AND B1.D_E_L_E_T_ = ' ' " + ;
		" WHERE D1.D1_FILIAL = '" + cFilSD1 + "' " + ;
		" AND D1.D1_CONHEC = '" + PadR(cConhec, nTamCon) + "' " + ;
		" AND D1.D1_LOCAL = '" + MT261_ARM_ORI + "' " + ;
		" AND D1.D_E_L_E_T_ = ' ' " + ;
		" ORDER BY D1.D1_COD, D1.D1_LOTECTL "

	If Select(cAlias) > 0
		(cAlias)->(DbCloseArea())
	EndIf

	MPSysOpenQuery(cQuery, cAlias)

	While !(cAlias)->(Eof())

		aAdd(aRet, {;
			AllTrim((cAlias)->D1_COD),;
			AllTrim((cAlias)->D1_LOTECTL),;
			MT261ConvData((cAlias)->D1_DTVALID),;
			AllTrim((cAlias)->B1_DESC),;
			(cAlias)->D1_QUANT,;
			AllTrim((cAlias)->D1_UM),;
			AllTrim((cAlias)->D1_LOCAL);
			})

		(cAlias)->(DbSkip())

	EndDo

	(cAlias)->(DbCloseArea())

Return aRet

/*/{Protheus.doc} MT261MenuPad
Menu da MATA261 para a chamada direta da inclusao.
Fernando Pessoa - TecSistem - 16/10/2026
/*/
Static Function MT261MenuPad()

	Local aMenu As Array

	aMenu := {}

	If FindFunction("FwLoadMenuDef")
		aMenu := FwLoadMenuDef("MATA261")
	EndIf

	If ValType(aMenu) != "A" .Or. Len(aMenu) < 3
		aMenu := { ;
			{"Pesquisar",  "AxPesqui",   0, 1, 0, .F.}, ;
			{"Visualizar", "A261Visual", 0, 2, 0, Nil}, ;
			{"Incluir",    "A261Inclui", 0, 3, 0, Nil}, ;
			{"Estornar",   "A261Estorn", 0, 6, 0, Nil} }
	EndIf

Return aMenu

/*/{Protheus.doc} MT261Separa
Classifica com barra de processo.
Fernando Pessoa - TecSistem - 16/10/2026
/*/
Static Function MT261Separa(aItens)

	Local aOk As Array
	Local aRej As Array

	aOk := {}
	aRej := {}
	__lMT261Proc := .T.
	ProcRegua(Max(Len(aItens), 1))
	MT261Classifica(aItens, @aOk, @aRej)
	__lMT261Proc := .F.

Return {aOk, aRej}

/*/{Protheus.doc} MT261Classifica
Separa itens que entram na grade dos que vao para o TXT.
Fernando Pessoa - TecSistem - 15/10/2026
/*/
Static Function MT261Classifica(aItens, aOk, aRejeit)

	Local nI As Numeric
	Local nSaldo As Numeric
	Local nQtd As Numeric
	Local nJaTrans As Numeric
	Local lConf As Logical
	Local lJaConf As Logical
	Local cProd As Character
	Local cDesc As Character
	Local cLote As Character
	Local cMotivo As Character
	Local cItem As Character
	Local aItem As Array

	aOk := {}
	aRejeit := {}
	nI := 0
	nSaldo := 0
	nQtd := 0
	nJaTrans := 0
	lConf := .F.
	lJaConf := .F.
	cProd := ""
	cDesc := ""
	cLote := ""
	cMotivo := ""
	cItem := ""
	aItem := {}

	For nI := 1 To Len(aItens)

		aItem := aClone(aItens[nI])
		cProd := AllTrim(cValToChar(aItem[1]))
		cDesc := AllTrim(cValToChar(aItem[2]))
		cLote := AllTrim(cValToChar(aItem[4]))
		nQtd := aItem[6]
		lConf := aItem[7]

		If ValType(nQtd) != "N"
			nQtd := Val(cValToChar(nQtd))
		EndIf
		If ValType(lConf) != "L"
			lConf := .F.
		EndIf
		lJaConf := .F.
		If Len(aItem) >= 8 .And. ValType(aItem[8]) == "L"
			lJaConf := aItem[8]
		EndIf

		If __lMT261Proc
			IncProc("Processando")
		EndIf

		cMotivo := ""
		cItem := ""
		If Len(aItem) >= 11
			cItem := AllTrim(cValToChar(aItem[11]))
		EndIf

		// Fernando Pessoa - TecSistem - 26/10/2026
		// "Ja realizada" pela soma do SD3 origem, nao so pelo DA_XTRANSF.
		nJaTrans := MT261QtdOri(cProd, cLote)
		If nQtd > 0 .And. nJaTrans >= nQtd
			cMotivo := "Transferencia ja realizada"
		ElseIf !lConf
			cMotivo := "Produto nao conferido"
		Else
			If nJaTrans > 0
				nQtd := nQtd - nJaTrans
				aItem[6] := nQtd
			EndIf
			nSaldo := MT261SaldoAC(cProd, cLote)
			If nSaldo <= 0
				cMotivo := MT261_MSG_CSF
			ElseIf nQtd <= 0
				cMotivo := "Quantidade recebida zerada"
			EndIf
		EndIf

		If Empty(cMotivo)
			aAdd(aOk, aClone(aItem))
		Else
			aAdd(aRejeit, {cProd, cDesc, nQtd, cLote, cMotivo, cItem})
		EndIf

	Next nI

Return Nil

Static Function MT261SaldoAC(cProd, cLote)

	Local nSaldo As Numeric
	Local cAlias As Character
	Local cQuery As Character
	Local cFil As Character

	nSaldo := 0
	cAlias := GetNextAlias()
	cFil := xFilial("SBF")
	cProd := AllTrim(cProd)
	cLote := AllTrim(cLote)

	cQuery := " SELECT SUM(BF.BF_QUANT) AS SALDO " + ;
		" FROM " + RetSqlName("SBF") + " BF " + ;
		" WHERE BF.BF_FILIAL = '" + cFil + "' " + ;
		" AND RTRIM(BF.BF_PRODUTO) = '" + AllTrim(cProd) + "' " + ;
		" AND RTRIM(BF.BF_LOCAL) = '" + AllTrim(MT261_ARM_ORI) + "' " + ;
		" AND RTRIM(BF.BF_LOCALIZ) = '" + AllTrim(MT261_END_ORI) + "' " + ;
		Iif(!Empty(cLote), " AND RTRIM(BF.BF_LOTECTL) = '" + AllTrim(cLote) + "' ", "") + ;
		" AND BF.D_E_L_E_T_ = ' ' "

	MPSysOpenQuery(cQuery, cAlias)

	nSaldo := MT261NumQuery(cAlias, "SALDO")

	(cAlias)->(DbCloseArea())

	If nSaldo <= 0 .And. !Empty(cLote)
		cAlias := GetNextAlias()
		cQuery := " SELECT SUM(BF.BF_QUANT) AS SALDO " + ;
			" FROM " + RetSqlName("SBF") + " BF " + ;
			" WHERE BF.BF_FILIAL = '" + cFil + "' " + ;
			" AND RTRIM(BF.BF_PRODUTO) = '" + AllTrim(cProd) + "' " + ;
			" AND RTRIM(BF.BF_LOCAL) = '" + AllTrim(MT261_ARM_ORI) + "' " + ;
			" AND RTRIM(BF.BF_LOCALIZ) = '" + AllTrim(MT261_END_ORI) + "' " + ;
			" AND BF.D_E_L_E_T_ = ' ' "
		MPSysOpenQuery(cQuery, cAlias)
		nSaldo := MT261NumQuery(cAlias, "SALDO")
		(cAlias)->(DbCloseArea())
	EndIf

	If nSaldo <= 0

		cFil := xFilial("SB8")
		cAlias := GetNextAlias()

		// B8_LOCALIZ pode nao existir no dicionario; consulta segura sem o campo
		If MT261TamSX3("B8_LOCALIZ", 0) > 0
			cQuery := " SELECT SUM(B8.B8_SALDO) AS SALDO " + ;
				" FROM " + RetSqlName("SB8") + " B8 " + ;
				" WHERE B8.B8_FILIAL = '" + cFil + "' " + ;
				" AND RTRIM(B8.B8_PRODUTO) = '" + AllTrim(cProd) + "' " + ;
				" AND RTRIM(B8.B8_LOCAL) = '" + AllTrim(MT261_ARM_ORI) + "' " + ;
				" AND RTRIM(B8.B8_LOCALIZ) = '" + AllTrim(MT261_END_ORI) + "' " + ;
				" AND RTRIM(B8.B8_LOTECTL) = '" + AllTrim(cLote) + "' " + ;
				" AND B8.D_E_L_E_T_ = ' ' "
		Else
			cQuery := " SELECT SUM(B8.B8_SALDO) AS SALDO " + ;
				" FROM " + RetSqlName("SB8") + " B8 " + ;
				" WHERE B8.B8_FILIAL = '" + cFil + "' " + ;
				" AND RTRIM(B8.B8_PRODUTO) = '" + AllTrim(cProd) + "' " + ;
				" AND RTRIM(B8.B8_LOCAL) = '" + AllTrim(MT261_ARM_ORI) + "' " + ;
				" AND RTRIM(B8.B8_LOTECTL) = '" + AllTrim(cLote) + "' " + ;
				" AND B8.D_E_L_E_T_ = ' ' "
		EndIf

		MPSysOpenQuery(cQuery, cAlias)

		nSaldo := MT261NumQuery(cAlias, "SALDO")

		(cAlias)->(DbCloseArea())

	EndIf

Return nSaldo

Static Function MT261NumQuery(cAlias, cCampo)

	Local nRet As Numeric
	Local uVal As Variant

	nRet := 0
	uVal := Nil

	If Select(cAlias) > 0 .And. !(cAlias)->(Eof())
		uVal := (cAlias)->(FieldGet(FieldPos(cCampo)))
		If ValType(uVal) == "N"
			nRet := uVal
		ElseIf uVal != Nil
			nRet := Val(StrTran(cValToChar(uVal), ",", "."))
		EndIf
	EndIf

Return nRet

/*/{Protheus.doc} MT261LinhaVazia
Linha em branco no formato do aHeader, para o GetDados nao abrir vazio.
Fernando Pessoa - TecSistem - 15/10/2026
/*/
Static Function MT261LinhaVazia()

	Local aRow As Array
	Local nCol As Numeric
	Local cTipo As Character

	aRow := { .F. }
	nCol := 0
	cTipo := "C"

	If Type("aHeader") != "A" .Or. Len(aHeader) == 0
		Return aRow
	EndIf

	aRow := Array(Len(aHeader) + 1)

	For nCol := 1 To Len(aHeader)
		cTipo := Upper(AllTrim(cValToChar(aHeader[nCol, 8])))
		aRow[nCol] := MT261ValorPadrao(cTipo, nCol)
		If aRow[nCol] == Nil
			aRow[nCol] := Space(1)
		EndIf
	Next nCol

	aRow[Len(aHeader) + 1] := .F.

Return aRow

Static Function MT261BuildRow(cProd, cDesc, cUM, cLote, dValid, nQuant, cItemNf, cProc)

	Local aRow As Array
	Local nCol As Numeric
	Local cCampo As Character
	Local cTitulo As Character
	Local cTipo As Character
	Local cEndPad As Character
	Local nTamEnd As Numeric
	Local lOrig As Logical
	Local lDest As Logical
	Local nQtdOrig As Numeric
	Local nQtdDest As Numeric

	aRow := {}
	nCol := 0
	cCampo := ""
	cTitulo := ""
	cTipo := "C"
	cEndPad := PadR(MT261_END_ORI, MT261TamSX3("D3_LOCALIZ", 15))
	nTamEnd := MT261TamSX3("D3_LOCALIZ", 15)
	lOrig := .F.
	lDest := .F.
	nQtdOrig := 0
	nQtdDest := 0
	If ValType(cItemNf) != "C"
		cItemNf := ""
	EndIf
	If ValType(cProc) != "C"
		cProc := ""
	EndIf

	If Type("aHeader") != "A" .Or. Len(aHeader) == 0
		Return aRow
	EndIf

	// Fernando Pessoa - TecSistem - 16/10/2026
	// DA_ZDESC / DA_XUM / DA_CRDTVLL podem vir vazios da conferencia.
	MT261Completa(cProd, cLote, @cDesc, @cUM, @dValid)

	aRow := Array(Len(aHeader) + 1)

	For nCol := 1 To Len(aHeader)

		cCampo := Upper(AllTrim(cValToChar(aHeader[nCol, 2])))
		cTitulo := Upper(AllTrim(cValToChar(aHeader[nCol, 1])))
		cTipo := Upper(AllTrim(cValToChar(aHeader[nCol, 8])))
		lOrig := MT261EhOrigem(cTitulo)
		lDest := MT261EhDestino(cTitulo)

		// Contadores para campos repetidos sem titulo claro
		If cCampo == "D3_COD"
			If !lDest .And. (lOrig .Or. nQtdOrig == 0)
				nQtdOrig++
				lOrig := .T.
				lDest := .F.
			Else
				nQtdDest++
				lDest := .T.
				lOrig := .F.
			EndIf
		EndIf

		Do Case
			Case cCampo == "_XITEM" .Or. cCampo == "D1_ITEM" .Or. cCampo == "D3_ITEMGRD"
				aRow[nCol] := MT261FmtItem(cItemNf, nCol)

			// Fernando Pessoa - TecSistem - 29/12/2026 - Coluna Processo
			Case cCampo == "D3_HAWB"
				aRow[nCol] := PadR(cProc, MT261TamHeader(nCol, 1))

			Case cCampo == "D3_COD" .And. lOrig
				aRow[nCol] := PadR(cProd, MT261TamSX3("D3_COD", 15))

			Case cCampo == "D3_DESCRI" .And. (lOrig .Or. (!lDest .And. nQtdDest == 0))
				aRow[nCol] := PadR(cDesc, MT261TamHeader(nCol, 30))

			Case cCampo == "D3_UM" .And. (lOrig .Or. (!lDest .And. Empty(aRow[nCol])))
				aRow[nCol] := PadR(cUM, MT261TamSX3("D3_UM", 2))

			Case cCampo == "D3_LOCAL" .And. lOrig
				aRow[nCol] := PadR(MT261_ARM_ORI, MT261TamSX3("D3_LOCAL", 2))

			Case cCampo == "D3_LOCALIZ" .And. lOrig
				aRow[nCol] := cEndPad

			Case cCampo == "D3_COD" .And. lDest
				aRow[nCol] := PadR(cProd, MT261TamSX3("D3_COD", 15))

			Case cCampo == "D3_DESCRI" .And. lDest
				aRow[nCol] := PadR(cDesc, MT261TamHeader(nCol, 30))

			Case cCampo == "D3_UM" .And. lDest
				aRow[nCol] := PadR(cUM, MT261TamSX3("D3_UM", 2))

			Case cCampo == "D3_LOCAL" .And. lDest
				aRow[nCol] := PadR(MT261_ARM_DES, MT261TamSX3("D3_LOCAL", 2))

			Case cCampo == "D3_LOCALIZ" .And. lDest
				aRow[nCol] := Space(nTamEnd)

			Case cCampo == "D3_LOTECTL" .And. !lDest
				aRow[nCol] := PadR(cLote, MT261TamSX3("D3_LOTECTL", 10))

			Case cCampo == "D3_LOTECTL" .And. lDest
				aRow[nCol] := Space(MT261TamSX3("D3_LOTECTL", 10))

			Case cCampo == "D3_DTVALID" .And. !lDest
				aRow[nCol] := dValid

			Case cCampo == "D3_DTVALID" .And. lDest
				aRow[nCol] := dValid

			Case cCampo == "D3_QUANT"
				aRow[nCol] := nQuant

			Case cCampo == "D3_POTENCI"
				aRow[nCol] := 0

			Case cCampo == "D3_QTSEGUM"
				aRow[nCol] := ConvUm(PadR(cProd, MT261TamSX3("D3_COD", 15)), nQuant, 0, 2)

			Otherwise
				// Nao usa CriaVar: campos virtuais (ex. D3_ALI_WT) geram Help NOCPOSX3
				aRow[nCol] := MT261ValorPadrao(cTipo, nCol)

		EndCase

		If aRow[nCol] == Nil
			aRow[nCol] := MT261ValorPadrao(cTipo, nCol)
		EndIf

	Next nCol

	aRow[Len(aHeader) + 1] := .F.

Return aRow

/*/{Protheus.doc} MT261Completa
Descricao e UM pela SB1; validade pelo lote na SB8 (armazem AC).
Fernando Pessoa - TecSistem - 16/10/2026
/*/
Static Function MT261Completa(cProd, cLote, cDesc, cUM, dValid)

	Local aArea As Array
	Local cAlias As Character
	Local cQuery As Character

	aArea := FWGetArea()
	cAlias := ""
	cQuery := ""

	If Empty(cDesc) .Or. Empty(cUM)
		SB1->(DbSetOrder(1))
		If SB1->(MsSeek(xFilial("SB1") + PadR(cProd, MT261TamSX3("B1_COD", 15))))
			If Empty(cDesc)
				cDesc := AllTrim(SB1->B1_DESC)
			EndIf
			If Empty(cUM)
				cUM := AllTrim(SB1->B1_UM)
			EndIf
		EndIf
	EndIf

	If (ValType(dValid) != "D" .Or. Empty(dValid)) .And. !Empty(cLote)
		cAlias := GetNextAlias()
		cQuery := " SELECT MAX(B8.B8_DTVALID) AS DTVALID " + ;
			" FROM " + RetSqlName("SB8") + " B8 " + ;
			" WHERE B8.B8_FILIAL = '" + xFilial("SB8") + "' " + ;
			" AND RTRIM(B8.B8_PRODUTO) = '" + AllTrim(cProd) + "' " + ;
			" AND RTRIM(B8.B8_LOCAL) = '" + AllTrim(MT261_ARM_ORI) + "' " + ;
			" AND RTRIM(B8.B8_LOTECTL) = '" + AllTrim(cLote) + "' " + ;
			" AND B8.D_E_L_E_T_ = ' ' "

		MPSysOpenQuery(cQuery, cAlias)

		If !(cAlias)->(Eof())
			dValid := MT261ConvData((cAlias)->DTVALID)
		EndIf

		(cAlias)->(DbCloseArea())
	EndIf

	If ValType(dValid) != "D"
		dValid := CtoD("")
	EndIf

	FWRestArea(aArea)

Return Nil

Static Function MT261ValorPadrao(cTipo, nCol)

	Local xRet As Variant
	Local nTam As Numeric

	Default cTipo := "C"
	Default nCol := 0
	nTam := 1

	If nCol > 0 .And. Type("aHeader") == "A" .And. Len(aHeader) >= nCol
		nTam := Max(Val(cValToChar(aHeader[nCol, 4])), 1)
		If Empty(cTipo)
			cTipo := Upper(AllTrim(cValToChar(aHeader[nCol, 8])))
		EndIf
	EndIf

	Do Case
		Case cTipo == "N"
			xRet := 0
		Case cTipo == "D"
			xRet := CtoD("")
		Case cTipo == "L"
			xRet := .F.
		Otherwise
			xRet := Space(nTam)
	EndCase

Return xRet

Static Function MT261TamSX3(cCampo, nDefault)

	Local aTam As Array
	Local nTam As Numeric

	Default nDefault := 10
	nTam := nDefault
	aTam := {}

	If !Empty(cCampo)
		aTam := TamSX3(cCampo)
		If ValType(aTam) == "A" .And. Len(aTam) >= 1 .And. ValType(aTam[1]) == "N" .And. aTam[1] > 0
			nTam := aTam[1]
		EndIf
	EndIf

Return nTam

Static Function MT261TamHeader(nCol, nDefault)

	Local nTam As Numeric

	Default nDefault := 30
	nTam := nDefault

	If nCol > 0 .And. Type("aHeader") == "A" .And. Len(aHeader) >= nCol
		nTam := Max(Val(cValToChar(aHeader[nCol, 4])), nDefault)
	EndIf

Return nTam

Static Function MT261EhOrigem(cTitulo)

Return ("ORIG" $ cTitulo) .And. !("DEST" $ cTitulo)

Static Function MT261EhDestino(cTitulo)

Return ("DEST" $ cTitulo)

Static Function MT261PosTitulo(aTitulos)

	Local nRet As Numeric
	Local nI As Numeric
	Local nT As Numeric

	nRet := 0
	nI := 0
	nT := 0

	For nT := 1 To Len(aTitulos)
		nI := aScan(aHeader, {|x| Upper(AllTrim(cValToChar(x[1]))) == aTitulos[nT]})
		If nI > 0
			nRet := nI
			Exit
		EndIf
	Next nT

Return nRet

Static Function MT261PosCampo(cCampo, lDestino)

	Local nRet As Numeric
	Local nI As Numeric
	Local nAchou As Numeric
	Local cTitulo As Character

	Default lDestino := .F.

	nRet := 0
	nAchou := 0
	cCampo := Upper(AllTrim(cCampo))

	For nI := 1 To Len(aHeader)
		If Upper(AllTrim(cValToChar(aHeader[nI, 2]))) == cCampo
			nAchou++
			cTitulo := Upper(AllTrim(cValToChar(aHeader[nI, 1])))
			If lDestino
				If MT261EhDestino(cTitulo) .Or. nAchou == 2
					nRet := nI
					Exit
				EndIf
			Else
				If MT261EhOrigem(cTitulo) .Or. nAchou == 1
					nRet := nI
					Exit
				EndIf
			EndIf
		EndIf
	Next nI

Return nRet

Static Function MT261ShowTxt(aRejeit, lGravaLog)

	Local cTxt As Character
	Local cMotivo As Character
	Local cItem As Character
	Local nI As Numeric
	Local oDlg As Object
	Local oMemo As Object
	Local oBtn As Object
	Local oFont As Object
	Local cArq As Character

	Default lGravaLog := .F.

	cTxt := ""
	cMotivo := ""
	cItem := ""
	nI := 0
	cArq := ""

	// Fernando Pessoa - TecSistem - 23/10/2026
	If !Empty(__cMT261HAWB)
		cTxt := "Processo: " + AllTrim(__cMT261HAWB) + CRLF + CRLF
	EndIf
	cTxt += "Itens nao carregados na transferencia:" + CRLF + CRLF
	cTxt += PadC("Item NF", 8) + " | " + ;
		PadC("Produto", 15) + " | " + ;
		PadC("Descricao", 30) + " | " + ;
		PadC("Quantidade", 12) + " | " + ;
		PadC("Lote", 12) + " | " + ;
		PadC("Motivo", 50) + CRLF + ;
		Replicate("-", 136) + CRLF

	For nI := 1 To Len(aRejeit)
		cMotivo := ""
		cItem := ""
		If Len(aRejeit[nI]) >= 5
			cMotivo := aRejeit[nI, 5]
		EndIf
		If Len(aRejeit[nI]) >= 6
			cItem := AllTrim(cValToChar(aRejeit[nI, 6]))
		EndIf
		cTxt += PadR(cItem, 8) + " | " + ;
			PadR(aRejeit[nI, 1], 15) + " | " + ;
			PadR(aRejeit[nI, 2], 30) + " | " + ;
			PadL(Transform(aRejeit[nI, 3], PesqPict("SD1", "D1_QUANT")), 12) + " | " + ;
			PadR(aRejeit[nI, 4], 12) + " | " + ;
			cMotivo + CRLF
	Next nI

	If lGravaLog
		cArq := MT261SalvaLog(cTxt)
		If !Empty(cArq)
			cTxt := "Log gravado na estacao em " + cArq + CRLF + CRLF + cTxt
		EndIf
	EndIf

	// Fernando Pessoa - TecSistem - 15/10/2026 - mesma tela, com a coluna Motivo
	oFont := TFont():New("Courier New",, -12,, .F.,,,,, .F.)

	DEFINE MSDIALOG oDlg TITLE "Itens nao carregados" FROM 000, 000 TO 500, 980 PIXEL

	@ 008, 008 GET oMemo VAR cTxt MEMO SIZE 470, 195 OF oDlg PIXEL FONT oFont
	oMemo:lReadOnly := .T.

	@ 225, 420 BUTTON oBtn PROMPT "Fechar" SIZE 055, 015 OF oDlg PIXEL ACTION oDlg:End()

	ACTIVATE MSDIALOG oDlg CENTERED

Return Nil

/*/{Protheus.doc} MT261SalvaLog
Grava no RootPath (\temp\) e copia para C:\temp da estacao (CpyS2T / Web Agent).
Fernando Pessoa - TecSistem - 16/10/2026
/*/
Static Function MT261SalvaLog(cTxt)

	Local cNome As Character
	Local cSrv As Character
	Local cLocal As Character
	Local lCopia As Logical

	cNome := "TransfImportacao_" + DTOS(Date()) + "_" + StrTran(Time(), ":", "") + ".txt"
	cSrv := "\temp\" + cNome
	cLocal := "C:\temp\" + cNome
	lCopia := .F.

	If !ExistDir("\temp")
		MakeDir("\temp")
	EndIf

	If !MemoWrite(cSrv, cTxt)
		FWAlertWarning("Nao foi possivel gravar o log temporario no servidor.", "Transf. Importacao")
		Return ""
	EndIf

	If !IsBlind()
		WaitRun('cmd /c if not exist "C:\temp" mkdir "C:\temp"', 5)
		Begin Sequence
			lCopia := CpyS2T(cSrv, "C:\temp\", .F., .F.)
		Recover
			lCopia := .F.
		End Sequence
	EndIf

	If lCopia
		FErase(cSrv)
		Return cLocal
	EndIf

	FWAlertWarning("Nao foi possivel copiar o log para C:\temp da estacao. Verifique o Web Agent.", "Transf. Importacao")

Return ""

/*/{Protheus.doc} MT261Marc
Marca DA_XTRANSF = S na SDA quando a transferencia de origem e gravada.
Fernando Pessoa - TecSistem - 16/10/2026
/*/
User Function MT261Marc()

	Local cProd As Character
	Local cLote As Character

	If !__lMT261Grava
		Return Nil
	EndIf

	cProd := AllTrim(SD3->D3_COD)
	cLote := ""
	If SD3->(FieldPos("D3_LOTECTL")) > 0
		cLote := AllTrim(SD3->D3_LOTECTL)
	EndIf

	MT261GravaSDA(cProd, cLote)

Return Nil

/*/{Protheus.doc} MT261GravaSDA
Atualiza as linhas do enderecamento que entraram nesta transferencia.
Fernando Pessoa - TecSistem - 16/10/2026
/*/
Static Function MT261GravaSDA(cProd, cLote)

	Local nI As Numeric
	Local nD As Numeric
	Local cDoc As Character
	Local aVistos As Array
	Local aDocs As Array
	Local cChave As Character

	nI := 0
	nD := 0
	cDoc := ""
	aVistos := {}
	aDocs := {}
	cChave := ""

	For nI := 1 To Len(__aMT261Itens)
		If AllTrim(cValToChar(__aMT261Itens[nI, 1])) != cProd
			Loop
		EndIf
		If AllTrim(cValToChar(__aMT261Itens[nI, 4])) != cLote
			Loop
		EndIf
		// Fernando Pessoa - TecSistem - 29/12/2026
		// Linha somada: atualiza todas as notas que entraram na soma.
		aDocs := {}
		If Len(__aMT261Itens[nI]) >= 13 .And. ValType(__aMT261Itens[nI, 13]) == "A" .And. Len(__aMT261Itens[nI, 13]) > 0
			aDocs := __aMT261Itens[nI, 13]
		ElseIf Len(__aMT261Itens[nI]) >= 9
			aDocs := {AllTrim(cValToChar(__aMT261Itens[nI, 9]))}
		Else
			aDocs := {""}
		EndIf
		// Fernando Pessoa - TecSistem - 29/12/2026
		// Outras Acoes (sem processo): rateia a quantidade entre as SDAs
		// conferidas e pendentes, da mais antiga para a mais nova.
		If Empty(AllTrim(__cMT261HAWB))
			MT261UpdOA(cProd, cLote, aDocs)
			Loop
		EndIf
		For nD := 1 To Len(aDocs)
			cDoc := AllTrim(cValToChar(aDocs[nD]))
			cChave := cProd + "|" + cLote + "|" + cDoc
			If AScan(aVistos, {|x| x == cChave}) > 0
				Loop
			EndIf
			AAdd(aVistos, cChave)
			MT261UpdSDA(cProd, cLote, cDoc)
		Next nD
	Next nI

Return Nil

/*/{Protheus.doc} MT261UpdOA
Outras Acoes: rateia a quantidade do movimento de origem (SD3 posicionado)
entre as SDAs conferidas e pendentes do produto + lote, da mais antiga para
a mais nova. Cada SDA so recebe DA_XTRANSF = S quando a quantidade dela
estiver toda coberta.
@type function
@author Fernando Pessoa - TecSistem
@since 29/12/2026
@param cProd, character, Produto
@param cLote, character, Lote
@param aDocs, array, Documentos (DA_DOC) conferidos e pendentes
@return nil
/*/
Static Function MT261UpdOA(cProd, cLote, aDocs)

	Local cAlias As Character
	Local cQuery As Character
	Local cIn As Character
	Local aArea As Array
	Local nD As Numeric
	Local nRec As Numeric
	Local nNeed As Numeric
	Local nResto As Numeric
	Local lQtdRec As Logical

	cAlias := GetNextAlias()
	cQuery := ""
	cIn := ""
	aArea := FWGetArea()
	nD := 0
	nRec := 0
	nNeed := 0
	nResto := 0
	lQtdRec := .F.
	cProd := StrTran(AllTrim(cProd), "'", "")
	cLote := StrTran(AllTrim(cLote), "'", "")

	If Select("SD3") > 0 .And. AllTrim(SD3->D3_COD) == cProd .And. AllTrim(SD3->D3_LOTECTL) == cLote
		nResto := SD3->D3_QUANT
	EndIf

	For nD := 1 To Len(aDocs)
		If !Empty(AllTrim(cValToChar(aDocs[nD])))
			If !Empty(cIn)
				cIn += ","
			EndIf
			cIn += "'" + StrTran(AllTrim(cValToChar(aDocs[nD])), "'", "") + "'"
		EndIf
	Next nD

	If nResto <= 0 .Or. Empty(cIn)
		FWRestArea(aArea)
		Return Nil
	EndIf

	cQuery := " SELECT SDA.R_E_C_N_O_ AS RECNO "
	cQuery += " FROM " + RetSqlName("SDA") + " SDA "
	cQuery += " WHERE SDA.D_E_L_E_T_ = ' ' "
	cQuery += " AND SDA.DA_FILIAL = '" + xFilial("SDA") + "' "
	cQuery += " AND RTRIM(SDA.DA_PRODUTO) = '" + cProd + "' "
	cQuery += " AND RTRIM(SDA.DA_LOTECTL) = '" + cLote + "' "
	cQuery += " AND RTRIM(SDA.DA_DOC) IN (" + cIn + ") "
	cQuery += " AND RTRIM(SDA.DA_XTRANSF) <> 'S' "
	cQuery += " ORDER BY SDA.DA_DATA, SDA.DA_DOC, SDA.R_E_C_N_O_ "

	If Select(cAlias) > 0
		(cAlias)->(DbCloseArea())
	EndIf

	MPSysOpenQuery(cQuery, cAlias)

	DbSelectArea("SDA")
	lQtdRec := (SDA->(FieldPos("DA_XQTDREC")) > 0)
	While !(cAlias)->(Eof()) .And. nResto > 0
		nRec := (cAlias)->RECNO
		If nRec > 0
			SDA->(DbGoTo(nRec))
			If SDA->(Recno()) == nRec .And. !SDA->(Eof())
				nNeed := 0
				If lQtdRec
					nNeed := SDA->DA_XQTDREC
				EndIf
				If nNeed <= 0
					nNeed := SDA->DA_QTDORI
				EndIf
				If nNeed > 0 .And. nResto >= nNeed
					RecLock("SDA", .F.)
					SDA->DA_XTRANSF := "S"
					SDA->(MsUnlock())
					nResto -= nNeed
				Else
					// Transferencia parcial: para no primeiro que nao fecha.
					nResto := 0
				EndIf
			EndIf
		EndIf
		(cAlias)->(DbSkip())
	EndDo

	(cAlias)->(DbCloseArea())
	FWRestArea(aArea)

Return Nil

Static Function MT261UpdSDA(cProd, cLote, cDoc)

	Local cAlias As Character
	Local cQuery As Character
	Local aArea As Array
	Local nRec As Numeric
	Local nNeed As Numeric
	Local nJa As Numeric
	Local nExc As Numeric
	Local nAtu As Numeric

	cAlias := GetNextAlias()
	cQuery := ""
	aArea := FWGetArea()
	nRec := 0
	nNeed := 0
	nJa := 0
	nExc := 0
	nAtu := 0
	cProd := StrTran(AllTrim(cProd), "'", "")
	cLote := StrTran(AllTrim(cLote), "'", "")
	cDoc := StrTran(AllTrim(cDoc), "'", "")

	// Fernando Pessoa - TecSistem - 26/10/2026
	// Soma SD3 origem sem o registro corrente (pode nao estar commitado)
	// e inclui D3_QUANT atual para nao marcar S em transferencia parcial.
	If Select("SD3") > 0
		nExc := SD3->(Recno())
		If AllTrim(SD3->D3_COD) == cProd .And. AllTrim(SD3->D3_LOTECTL) == cLote
			nAtu := SD3->D3_QUANT
		EndIf
	EndIf
	nJa := MT261QtdOri(cProd, cLote, nExc) + nAtu

	cQuery := " SELECT SDA.R_E_C_N_O_ AS RECNO "
	cQuery += " FROM " + RetSqlName("SDA") + " SDA "
	cQuery += " WHERE SDA.D_E_L_E_T_ = ' ' "
	cQuery += " AND SDA.DA_FILIAL = '" + xFilial("SDA") + "' "
	cQuery += " AND RTRIM(SDA.DA_PRODUTO) = '" + cProd + "' "
	cQuery += " AND RTRIM(SDA.DA_LOTECTL) = '" + cLote + "' "
	If !Empty(cDoc)
		cQuery += " AND RTRIM(SDA.DA_DOC) = '" + cDoc + "' "
	EndIf
	cQuery += " AND RTRIM(SDA.DA_XTRANSF) <> 'S' "

	If Select(cAlias) > 0
		(cAlias)->(DbCloseArea())
	EndIf

	MPSysOpenQuery(cQuery, cAlias)

	DbSelectArea("SDA")
	While !(cAlias)->(Eof())
		nRec := (cAlias)->RECNO
		If nRec > 0
			SDA->(DbGoTo(nRec))
			If SDA->(Recno()) == nRec .And. !SDA->(Eof())
				nNeed := 0
				If SDA->(FieldPos("DA_XQTDREC")) > 0
					nNeed := SDA->DA_XQTDREC
				EndIf
				If nNeed <= 0 .And. SDA->(FieldPos("DA_QTDORI")) > 0
					nNeed := SDA->DA_QTDORI
				EndIf
				If nNeed > 0 .And. nJa >= nNeed
					RecLock("SDA", .F.)
					SDA->DA_XTRANSF := "S"
					SDA->(MsUnlock())
				EndIf
			EndIf
		EndIf
		(cAlias)->(DbSkip())
	EndDo

	(cAlias)->(DbCloseArea())
	FWRestArea(aArea)

Return Nil

/*=================================================================
Funcao: MT261QtdOri
Info: Soma D3_QUANT de origem (AC/0, CF RE*) do processo + produto + lote.
Fernando Pessoa - TecSistem - 26/10/2026
*==================================================================*/
Static Function MT261QtdOri(cProd, cLote, nExcRec)

	Local nRet As Numeric
	Local cAlias As Character
	Local cQuery As Character
	Local cHawb As Character

	Default nExcRec := 0

	nRet := 0
	cAlias := GetNextAlias()
	cHawb := AllTrim(__cMT261HAWB)
	cProd := StrTran(AllTrim(cProd), "'", "")
	cLote := StrTran(AllTrim(cLote), "'", "")
	cHawb := StrTran(cHawb, "'", "")

	If Empty(cHawb) .Or. Empty(cProd)
		Return 0
	EndIf

	cQuery := " SELECT SUM(D3.D3_QUANT) AS QTD "
	cQuery += " FROM " + RetSqlName("SD3") + " D3 "
	cQuery += " WHERE D3.D_E_L_E_T_ = ' ' "
	cQuery += " AND D3.D3_FILIAL = '" + xFilial("SD3") + "' "
	cQuery += " AND RTRIM(D3.D3_COD) = '" + cProd + "' "
	cQuery += " AND RTRIM(D3.D3_LOTECTL) = '" + cLote + "' "
	cQuery += " AND RTRIM(D3.D3_HAWB) = '" + cHawb + "' "
	cQuery += " AND RTRIM(D3.D3_LOCAL) = '" + AllTrim(MT261_ARM_ORI) + "' "
	cQuery += " AND RTRIM(D3.D3_LOCALIZ) = '" + AllTrim(MT261_END_ORI) + "' "
	cQuery += " AND D3.D3_CF LIKE 'RE%' "
	If nExcRec > 0
		cQuery += " AND D3.R_E_C_N_O_ <> " + cValToChar(nExcRec) + " "
	EndIf

	If Select(cAlias) > 0
		(cAlias)->(DbCloseArea())
	EndIf

	MPSysOpenQuery(cQuery, cAlias)
	nRet := MT261NumQuery(cAlias, "QTD")
	(cAlias)->(DbCloseArea())

Return nRet

Static Function MT261ConvData(xData)

	Local dRet As Date
	Local cData As Character

	dRet := CtoD("")
	cData := ""

	If ValType(xData) == "D"
		dRet := xData
	ElseIf ValType(xData) == "C" .And. !Empty(xData)
		cData := StrTran(xData, "-", "")
		cData := StrTran(cData, "/", "")
		dRet := SToD(Left(cData, 8))
	ElseIf ValType(xData) == "N"
		dRet := SToD(StrZero(xData, 8))
	EndIf

Return dRet

Static Function MT261RefreshGrid()

	Local lOk As Logical

	lOk := .F.

	// Fernando Pessoa - TecSistem - 26/10/2026
	// oGet da MATA261 pode nao ser o GetDados (sem aCols) e gerava
	// invalid property ACOLS ao confirmar endereco destino vazio.
	If Type("oGetDados") == "O" .And. Type("oGetDados:aCols") == "A"
		oGetDados:aCols := aCols
		oGetDados:nAt := 1
		oGetDados:ForceRefresh()
		lOk := .T.
	ElseIf Type("oGetDad") == "O" .And. Type("oGetDad:aCols") == "A"
		oGetDad:aCols := aCols
		oGetDad:ForceRefresh()
		lOk := .T.
	ElseIf Type("oGet") == "O" .And. Type("oGet:aCols") == "A"
		oGet:aCols := aCols
		oGet:ForceRefresh()
		lOk := .T.
	EndIf

	If !lOk .And. FindFunction("GetDRefresh")
		GetDRefresh()
	EndIf

	MT261SetLk()

Return Nil

/*/{Protheus.doc} MT261AjF3
A consulta SBE (F3 do D3_LOCALIZ) filtra BE_LOCAL = SDA->DA_LOCAL quando
chamada dentro da MATA265. Posiciona a SDA num registro do armazem destino
(01) para a lupa do endereco destino listar a SBE do 01.
@author Fernando Pessoa - TecSistem
@since 27/10/2026
/*/
User Function MT261AjF3()

	Local cAlias As Character
	Local cQuery As Character
	Local nRec As Numeric

	cAlias := GetNextAlias()
	cQuery := ""
	nRec := 0

	cQuery := " SELECT MIN(DA.R_E_C_N_O_) AS NREC "
	cQuery += " FROM " + RetSqlName("SDA") + " DA "
	cQuery += " WHERE DA.D_E_L_E_T_ = ' ' "
	cQuery += " AND DA.DA_FILIAL = '" + xFilial("SDA") + "' "
	cQuery += " AND RTRIM(DA.DA_LOCAL) = '" + AllTrim(MT261_ARM_DES) + "' "

	MPSysOpenQuery(cQuery, cAlias)
	If !(cAlias)->(Eof())
		nRec := MT261NumQuery(cAlias, "NREC")
	EndIf
	(cAlias)->(DbCloseArea())

	If nRec > 0
		DbSelectArea("SDA")
		SDA->(DbGoTo(nRec))
	EndIf

Return Nil

/*/{Protheus.doc} MT261Soma
Soma numa unica linha os itens da conferencia com o mesmo produto + lote
(a conferencia ja e filtrada pelo processo). Mantem a ordem da primeira
ocorrencia de cada produto + lote, o Item NF e o documento da primeira linha,
e guarda na posicao 13 todos os documentos somados (para o DA_XTRANSF).
Itens conferidos e nao conferidos nao se misturam.
@type Static Function
@author Fernando Pessoa - TecSistem
@since 29/12/2026
@param aItens, array, itens montados pelo CVENDMNT (CVRecAbreTransf)
@return array, itens somados por produto + lote
/*/
Static Function MT261Soma(aItens)

	Local aRet As Array
	Local aChaves As Array
	Local aItem As Array
	Local nI As Numeric
	Local nPos As Numeric
	Local nQtd As Numeric
	Local nQtdAtu As Numeric
	Local cChave As Character
	Local cConf As Character
	Local cDoc As Character

	aRet := {}
	aChaves := {}
	aItem := {}
	nI := 0
	nPos := 0
	nQtd := 0
	nQtdAtu := 0
	cChave := ""
	cConf := ""
	cDoc := ""

	For nI := 1 To Len(aItens)

		aItem := aClone(aItens[nI])
		If Len(aItem) < 13
			ASize(aItem, 13)
		EndIf

		nQtd := aItem[6]
		If ValType(nQtd) != "N"
			nQtd := Val(cValToChar(nQtd))
		EndIf

		cConf := "N"
		If ValType(aItem[7]) == "L" .And. aItem[7]
			cConf := "S"
		EndIf

		cDoc := ""
		If ValType(aItem[9]) == "C"
			cDoc := AllTrim(aItem[9])
		EndIf

		cChave := Upper(AllTrim(cValToChar(aItem[1]))) + "|" + Upper(AllTrim(cValToChar(aItem[4]))) + "|" + cConf
		nPos := AScan(aChaves, {|x| x == cChave})

		If nPos == 0
			aItem[6] := nQtd
			aItem[13] := {}
			If !Empty(cDoc)
				AAdd(aItem[13], cDoc)
			EndIf
			AAdd(aRet, aItem)
			AAdd(aChaves, cChave)
		Else
			nQtdAtu := aRet[nPos, 6]
			aRet[nPos, 6] := nQtdAtu + nQtd
			If !Empty(cDoc) .And. AScan(aRet[nPos, 13], {|x| x == cDoc}) == 0
				AAdd(aRet[nPos, 13], cDoc)
			EndIf
		EndIf

	Next nI

Return aRet

/*/{Protheus.doc} MT261AddHawb
Inclui a coluna Processo (D3_HAWB) na grade da transferencia, antes das
colunas de controle (ALI_WT / REC_WT). Coluna apenas informativa: a
MSGetDados da MATA261 so permite editar D3_QUANT e D3_QTSEGUM.
@type Static Function
@author Fernando Pessoa - TecSistem
@since 29/12/2026
@return Nil
/*/
Static Function MT261AddHawb()

	Local aCol As Array
	Local nIns As Numeric
	Local nTam As Numeric
	Local cUsado As Character

	aCol := {}
	nIns := 0
	nTam := 0
	cUsado := ""

	If Type("aHeader") != "A" .Or. Len(aHeader) == 0
		Return Nil
	EndIf

	DbSelectArea("SD3")
	If SD3->(FieldPos("D3_HAWB")) <= 0
		Return Nil
	EndIf

	If AScan(aHeader, {|x| Upper(AllTrim(cValToChar(x[2]))) == "D3_HAWB"}) > 0
		Return Nil
	EndIf

	nTam := MT261TamSX3("D3_HAWB", 20)
	If Len(aHeader[1]) >= 7 .And. ValType(aHeader[1][7]) == "C"
		cUsado := aHeader[1][7]
	EndIf

	aCol := {"Processo", "D3_HAWB", "@!", nTam, 0, "", cUsado, "C", "SD3", ""}
	If Len(aHeader[1]) > Len(aCol)
		ASize(aCol, Len(aHeader[1]))
	EndIf

	nIns := AScan(aHeader, {|x| "_ALI_WT" $ Upper(cValToChar(x[2])) .Or. "_REC_WT" $ Upper(cValToChar(x[2]))})

	If nIns > 0
		AAdd(aHeader, Nil)
		AIns(aHeader, nIns)
		aHeader[nIns] := aCol
	Else
		AAdd(aHeader, aCol)
	EndIf

Return Nil

/*/{Protheus.doc} MT261BtnOrd
Cria os botoes "Ordenar Produto" e "Ordenar Processo" no painel do
cabecalho da MATA261, ao lado de Numero Documento / Emissao.
@type Static Function
@author Fernando Pessoa - TecSistem
@since 29/12/2026
@param oPanel, object, painel do cabecalho recebido no MT261CAB
@return Nil
/*/
Static Function MT261BtnOrd(oPanel)

	Local oBtnProd As Object
	Local oBtnProc As Object

	oBtnProd := Nil
	oBtnProc := Nil

	If ValType(oPanel) != "O"
		Return Nil
	EndIf

	oBtnProd := TButton():New(000, 205, "Ordenar Produto", oPanel, {|| MT261OrdGrd("P")}, 060, 010,,,.F.,.T.,.F.,,.F.,,,.F.)
	oBtnProc := TButton():New(000, 270, "Ordenar Processo", oPanel, {|| MT261OrdGrd("H")}, 060, 010,,,.F.,.T.,.F.,,.F.,,,.F.)

Return Nil

/*/{Protheus.doc} MT261OrdGrd
Ordena a grade da transferencia (Outras Acoes) por produto ou por processo.
Linhas sem processo (saldo de mais de um processo) ficam no inicio na
ordenacao por processo.
@type Static Function
@author Fernando Pessoa - TecSistem
@since 29/12/2026
@param cTipo, character, "P" = produto + lote; "H" = processo + produto + lote
@return Nil
/*/
Static Function MT261OrdGrd(cTipo)

	Local aOrd As Array
	Local nI As Numeric
	Local nPosProd As Numeric
	Local nPosLote As Numeric
	Local nPosHawb As Numeric
	Local cChave As Character
	Local cLote As Character
	Local oGrid As Object

	aOrd := {}
	oGrid := Nil
	nI := 0
	nPosProd := 0
	nPosLote := 0
	nPosHawb := 0
	cChave := ""
	cLote := ""

	If Type("aHeader") != "A" .Or. Type("aCols") != "A" .Or. Len(aCols) <= 1
		Return Nil
	EndIf

	nPosProd := MT261PosCampo("D3_COD", .F.)
	nPosLote := MT261PosCampo("D3_LOTECTL", .F.)
	nPosHawb := AScan(aHeader, {|x| Upper(AllTrim(cValToChar(x[2]))) == "D3_HAWB"})

	If nPosProd <= 0
		Return Nil
	EndIf
	If cTipo == "H" .And. nPosHawb <= 0
		FWAlertInfo("Coluna Processo nao disponivel na grade.", "Transferencia")
		Return Nil
	EndIf

	For nI := 1 To Len(aCols)
		cLote := ""
		If nPosLote > 0
			cLote := Upper(AllTrim(cValToChar(aCols[nI, nPosLote])))
		EndIf
		cChave := PadR(Upper(AllTrim(cValToChar(aCols[nI, nPosProd]))), 30) + PadR(cLote, 30)
		If cTipo == "H"
			cChave := PadR(Upper(AllTrim(cValToChar(aCols[nI, nPosHawb]))), 30) + cChave
		EndIf
		AAdd(aOrd, {cChave + StrZero(nI, 8), aCols[nI]})
	Next nI

	ASort(aOrd,,, {|x, y| x[1] < y[1]})

	For nI := 1 To Len(aOrd)
		aCols[nI] := aOrd[nI, 2]
	Next nI

	If Type("n") == "N"
		n := 1
	EndIf

	// Mesmo redesenho da reordenacao automatica (MT261Reord).
	oGrid := MT261FndGd(__oMT261Dlg)
	If ValType(oGrid) != "O"
		oGrid := MT261FndGI()
	EndIf
	If ValType(oGrid) == "O"
		MT261Aplica(oGrid)
	Else
		MT261RefreshGrid()
	EndIf

Return Nil
