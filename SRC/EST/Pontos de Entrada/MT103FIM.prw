#Include 'Protheus.ch'
#Include 'Parmtype.ch'

/***********************************************************************
Autor: Desconhecido
Data: 31/03/2025
Uso: Calibre
Tipo: Ponto de Entrada
Rotina: Compras
Fun??o: MT103FIM
Info: Opera??o ap?s grava??o da NFE de Entrada
************************************************************************/
User Function MT103FIM()

	Local nOpcao    := PARAMIXB[1]   // Op??o Escolhida pelo usuario no aRotina -  3- incluir/ 2- visualizar
	Local nConfirma := PARAMIXB[2]   // Se o usuario confirmou a opera??o de grava??o da NFECODIGO DE APLICA??O DO USUARIO.....   -   0 - cancelar /1- ok    
	Local nPosCol   := 0 
	Local nX        := 0
	Local cProduto  := ""
	Local cLote     := ""
	Local cDtValid  := ""
	Local cLocal    := ""
	Local cDocumen  := ""
	Local cSerie    := ""
	Local cFornec   := ""
	Local cLojaFor  := ""
	Local cItem     := ""
	Local aArea     := GetArea()
	Local diBloq    := GetMV("MV_BLCLOTE")                     

	// Ponto de chamada Importador de XML sempre como primeira instru??o.
	U_GTPE002()
	
	If diBloq > 0                                                                                                                                                                                                                                                                                        

		nPosCol := aScan(aHeader,{|x| Upper(AllTrim(x[2]))=="D1_COD"}) //pega o produto
		cProduto := aCols[1][nPosCol]
		
		nPosCol := aScan(aHeader,{|x| Upper(AllTrim(x[2]))=="D1_LOTECTL"})  //pega o lote
		cLote := aCols[1][nPosCol]  
		
		nPosCol := aScan(aHeader,{|x| Upper(AllTrim(x[2]))=="D1_DTVALID"})  //pega a data de validade
		CDtValid := aCols[1][nPosCol]
		
		nPosCol := aScan(aHeader,{|x| Upper(AllTrim(x[2]))=="D1_LOCAL"})  //pega o local
		cLocal := aCols[1][nPosCol]
		
		DbSelectArea("SB8")
		SB8->(dbSetOrder(3))//B8_FILIAL+B8_PRODUTO+B8_LOCAL+B8_LOTECTL+B8_NUMLOTE+DTOS(B8_DTVALID) 
		SB8->(dbSeek(xFilial("SB8")+cProduto+cLocal+cLote))
			
		Do While !(SB8->(Eof())) .And. SB8->B8_PRODUTO == cProduto .And. SB8->B8_LOCAL == cLocal .And. SB8->B8_LOTECTL == cLote
			
			RecLock("SB8",.F.)
			SB8->B8_DTABLQL := CDtValid - diBloq
			MsUnlock()
			DbCommitAll()
			
			SB8->(DbSkip())
		
		EndDo           
		
		DbSelectArea("SD5")
		SD5->(dbSetOrder(2))//D5_FILIAL+D5_PRODUTO+D5_LOCAL+D5_LOTECTL+D5_NUMLOTE+D5_NUMSEQ
		SD5->(dbSeek(xFilial("SD5")+cProduto+cLocal+cLote))
			
		Do While !(SD5->(Eof())) .And. SD5->D5_PRODUTO == cProduto .And. SD5->D5_LOCAL == cLocal .And. SB8->B8_LOTECTL == cLote
		
			RecLock("SD5",.F.)
			SD5->D5_DTABLQL := CDtValid - diBloq
			MsUnlock()
			DbCommitAll()
			
			SD5->(DbSkip())
		
		EndDo

	EndIf

	//Tratativa para endere?ar os produtos - Vinicius N. de Oliveira - 31/03/2025
	If AllTrim(cFilAnt) == "01"

		For nX := 1 To Len(aCols)

			nPosCol := aScan(aHeader,{|x| Upper(AllTrim(x[2])) == "D1_COD"}) 
			cProduto := aCols[nX][nPosCol]

			nPosCol := aScan(aHeader,{|x| Upper(AllTrim(x[2])) == "D1_ITEM"}) 
			cItem   := aCols[nX][nPosCol]

			nPosCol  := aScan(aHeader,{|x| Upper(AllTrim(x[2])) == "D1_DOC"}) 
			cDocumen := aCols[nX][nPosCol]

			nPosCol  := aScan(aHeader,{|x| Upper(AllTrim(x[2])) == "D1_SERIE"})
			cSerie   := aCols[nX][nPosCol]

			nPosCol  := aScan(aHeader,{|x| Upper(AllTrim(x[2])) == "D1_FORNECE"})
			cFornec  := aCols[nX][nPosCol]

			nPosCol  := aScan(aHeader,{|x| Upper(AllTrim(x[2])) == "D1_LOJA"})
			cLojaFor := aCols[nX][nPosCol]

			DbSelectArea("SD1")
			SD1->(DbSetOrder(1))

			If SD1->(DbSeek(xFilial("SD1")+cDocumen+cSerie+cFornec+cLojaFor+cProduto+cItem))

				lRet := xEndereca()
					
				//Se o execauto de endere?amento estiver correto ent?o realizo a atauliza??o do endere?o do produto
				If lRet

					DbSelectArea("SD1")
					SD1->(DbSetOrder(1))

					If SD1->(DbSeek(xFilial("SD1")+cDocumen+cSerie+cFornec+cLojaFor+cProduto+cItem))

						SD1->(RecLock("SD1",.F.))
						SD1->D1_ENDER := "0"
						SD1->(MsUnlock())

					Endif 

				Endif 
				// ---
					
			Endif 	

		Next nX 

	Endif 

	// Fernando Pessoa - TecSistem - 29/10/2026
	// DA_XHAWB real: grava D1_CONHEC na SDA apos incluir/alterar a NF.
	If nConfirma == 1 .And. (nOpcao == 3 .Or. nOpcao == 4)
		MT103Hawb()
	EndIf

	RestArea(aArea)

Return

/*=================================================================
Autor: Vinicius N. de Oliveira
Data: 03/03/2025
Consultoria: Proativa
Uso: Calibre
Info: Endere?amento autom?tico [execauto]
*==================================================================*/
Static Function xEndereca()

	Local aCab    := {}
	Local aItem   := {}
	Local aSDB    := {}
	Local cQuery  := ""
	Local cTemp   := GetNextAlias()
	Local nRecno  := 0
	Local lRet    := .T.

	Private lMsErroAuto := .F.

	cQuery += " SELECT * FROM "+RetSQLName("SDA")+" SDA"
	cQuery += " WHERE DA_FILIAL = '"+SD1->D1_FILIAL+"'"
	cQuery += " 	AND DA_PRODUTO = '"+SD1->D1_COD+"'"
	cQuery += " 	AND DA_LOCAL = '"+SD1->D1_LOCAL+"'"
	cQuery += "		AND DA_DOC = '"+SD1->D1_DOC+"'"
	cQuery += "		AND DA_SERIE = '"+SD1->D1_SERIE+"'"
	cQuery += "		AND DA_CLIFOR = '"+SD1->D1_FORNECE+"'"
	cQuery += "		AND DA_LOJA = '"+SD1->D1_LOJA+"'"
	cQuery += "		AND DA_SALDO > 0"
	cQuery += "		AND D_E_L_E_T_<> '*'"

	//Prote??o para verificar se h? dados j? na tabela tempor?ria
	If Select(cTemp) > 0
		(cTemp)->(DbCloseArea())
    	cTemp := GetNextAlias()	
	Endif 
	
	//Convers?o da query para a sintaxe do banco de dados do cliente
	cQuery := ChangeQuery(cQuery)

	//Execu??o da query no banco de dados
	DbUseArea(.T.,"TOPCONN",TcGenQry(,,cQuery),cTemp,.F.,.T.)
	
	DbSelectArea(cTemp)
	(cTemp)->(DbGoTop())
	
	While !((cTemp)->(Eof()))

		nRecno := (cTemp)->R_E_C_N_O_

		(cTemp)->(DbSkip())

	EndDo

	(cTemp)->(DbCloseArea())

	If nRecno > 0

		DbSelectArea("SDA")
		SDA->(DbGoTo(nRecno))

		aAdd(aCab,{"DA_PRODUTO",SDA->DA_PRODUTO ,Nil})
		aAdd(aCab,{"DA_NUMSEQ" ,SDA->DA_NUMSEQ  ,Nil})

		aAdd(aSDB,{"DB_ITEM"   ,"0001"        ,Nil})
		aAdd(aSDB,{"DB_ESTORNO"," "           ,Nil})
		aAdd(aSDB,{"DB_LOCALIZ","0"           ,Nil})
		aAdd(aSDB,{"DB_DATA"   ,dDataBase     ,Nil})
		aAdd(aSDB,{"DB_QUANT"  ,SDA->DA_SALDO ,Nil})

		aAdd(aItem,aSDB)

		Mata265(aCab,aItem,3)

		If lMsErroAuto
			lRet := .F.
		Endif

	Else 

		lRet := .F.

	Endif 

Return(lRet)

/*=================================================================
Funcao: MT103Hawb
Info: Percorre os itens da NF e grava DA_XHAWB = D1_CONHEC na SDA
      amarrando DA_NUMSEQ = D1_NUMSEQ.
Fernando Pessoa - TecSistem - 29/10/2026
*==================================================================*/
Static Function MT103Hawb()

	Local aArea    := GetArea()
	Local cDocumen := ""
	Local cSerie   := ""
	Local cFornec  := ""
	Local cLojaFor := ""
	Local cHawb    := ""
	Local cHawbCab := ""
	Local cNumSeq  := ""
	Local cProduto := ""
	Local cChave   := ""
	Local cChaveNf := ""
	Local nRecSda  := 0
	Local nTamHaw  := 0
	Local cAlias   := ""
	Local cQuery   := ""
	Local cFilSD1  := ""

	cFilSD1 := xFilial("SD1")
	nTamHaw := TamSX3("D1_CONHEC")[1]
	If nTamHaw <= 0
		nTamHaw := 20
	EndIf

	MT103NfCab(@cDocumen, @cSerie, @cFornec, @cLojaFor)
	If Empty(AllTrim(cDocumen))
		RestArea(aArea)
		Return
	EndIf

	If Select("SDA") == 0
		DbSelectArea("SDA")
	EndIf
	If FindFunction("U_SDAReab")
		U_SDAReab()
	EndIf
	If SDA->(FieldPos("DA_XHAWB")) <= 0
		RestArea(aArea)
		Return
	EndIf

	If Select("SF1") > 0
		If SF1->(FieldPos("F1_HAWB")) > 0
			cHawbCab := AllTrim(SF1->F1_HAWB)
		EndIf
		If Empty(cHawbCab) .And. SF1->(FieldPos("F1_CONHEC")) > 0
			cHawbCab := AllTrim(SF1->F1_CONHEC)
		EndIf
	EndIf

	cChaveNf := cFilSD1 + cDocumen + cSerie + cFornec + cLojaFor

	DbSelectArea("SD1")
	SD1->(DbSetOrder(1))
	If !SD1->(DbSeek(cChaveNf))
		RestArea(aArea)
		Return
	EndIf

	While !SD1->(Eof())
		cChave := SD1->D1_FILIAL + SD1->D1_DOC + SD1->D1_SERIE + SD1->D1_FORNECE + SD1->D1_LOJA
		If cChave != cChaveNf
			Exit
		EndIf

		cHawb := ""
		If SD1->(FieldPos("D1_CONHEC")) > 0
			cHawb := AllTrim(SD1->D1_CONHEC)
		EndIf
		If Empty(cHawb)
			cHawb := cHawbCab
		EndIf
		If Empty(cHawb)
			SD1->(DbSkip())
			Loop
		EndIf

		If SD1->(FieldPos("D1_CONHEC")) > 0 .And. Empty(AllTrim(SD1->D1_CONHEC))
			SD1->(RecLock("SD1", .F.))
			SD1->D1_CONHEC := PadR(cHawb, nTamHaw)
			SD1->(MsUnlock())
		EndIf

		cProduto := AllTrim(SD1->D1_COD)
		cNumSeq := AllTrim(SD1->D1_NUMSEQ)

		cAlias := GetNextAlias()
		cQuery := "SELECT SDA.R_E_C_N_O_ AS MYRECNO FROM " + RetSqlName("SDA") + " SDA "
		cQuery += " WHERE SDA.D_E_L_E_T_ = ' ' "
		cQuery += " AND SDA.DA_FILIAL = '" + xFilial("SDA") + "' "
		cQuery += " AND RTRIM(SDA.DA_DOC) = '" + StrTran(AllTrim(cDocumen), "'", "") + "' "
		cQuery += " AND RTRIM(SDA.DA_SERIE) = '" + StrTran(AllTrim(cSerie), "'", "") + "' "
		cQuery += " AND RTRIM(SDA.DA_CLIFOR) = '" + StrTran(AllTrim(cFornec), "'", "") + "' "
		cQuery += " AND RTRIM(SDA.DA_LOJA) = '" + StrTran(AllTrim(cLojaFor), "'", "") + "' "
		cQuery += " AND RTRIM(SDA.DA_PRODUTO) = '" + StrTran(cProduto, "'", "") + "' "
		If !Empty(cNumSeq)
			cQuery += " AND RTRIM(SDA.DA_NUMSEQ) = '" + StrTran(cNumSeq, "'", "") + "' "
		EndIf

		cQuery := ChangeQuery(cQuery)
		If Select(cAlias) > 0
			(cAlias)->(DbCloseArea())
		EndIf
		DbUseArea(.T., "TOPCONN", TcGenQry(,, cQuery), cAlias, .F., .T.)

		While !(cAlias)->(Eof())
			nRecSda := (cAlias)->MYRECNO
			U_GrvXHAWB(nRecSda, .F., cHawb)
			(cAlias)->(DbSkip())
		EndDo
		(cAlias)->(DbCloseArea())

		SD1->(DbSkip())
	EndDo

	RestArea(aArea)

Return

/*=================================================================
Funcao: MT103NfCab
Info: Documento/serie/fornecedor da SF1 (cabecalho da MATA103).
Fernando Pessoa - TecSistem - 30/10/2026
*==================================================================*/
Static Function MT103NfCab(cDocNf, cSerNf, cForNf, cLojNf)

	Local nTamDoc := TamSX3("D1_DOC")[1]
	Local nTamSer := TamSX3("D1_SERIE")[1]
	Local nTamFor := TamSX3("D1_FORNECE")[1]
	Local nTamLoj := TamSX3("D1_LOJA")[1]

	cDocNf := ""
	cSerNf := ""
	cForNf := ""
	cLojNf := ""

	If Select("SF1") > 0 .And. !Empty(AllTrim(SF1->F1_DOC))
		cDocNf := SF1->F1_DOC
		cSerNf := SF1->F1_SERIE
		cForNf := SF1->F1_FORNECE
		cLojNf := SF1->F1_LOJA
	EndIf

	If Empty(AllTrim(cDocNf)) .And. Type("cNFiscal") == "C"
		cDocNf := cNFiscal
	EndIf
	If Empty(AllTrim(cSerNf)) .And. Type("cSerie") == "C"
		cSerNf := cSerie
	EndIf
	If Empty(AllTrim(cForNf)) .And. Type("cA100For") == "C"
		cForNf := cA100For
	EndIf
	If Empty(AllTrim(cForNf)) .And. Type("cFornece") == "C"
		cForNf := cFornece
	EndIf
	If Empty(AllTrim(cLojNf)) .And. Type("cLoja") == "C"
		cLojNf := cLoja
	EndIf

	If nTamDoc <= 0
		nTamDoc := 9
	EndIf
	If nTamSer <= 0
		nTamSer := 3
	EndIf
	If nTamFor <= 0
		nTamFor := 6
	EndIf
	If nTamLoj <= 0
		nTamLoj := 2
	EndIf

	cDocNf := PadR(cDocNf, nTamDoc)
	cSerNf := PadR(cSerNf, nTamSer)
	cForNf := PadR(cForNf, nTamFor)
	cLojNf := PadR(cLojNf, nTamLoj)

Return

/*/{Protheus.doc} GrvXHAWB
Grava DA_XHAWB na SDA com o processo (D1_CONHEC).
@type function
@author Fernando Pessoa - TecSistem
@since 29/10/2026
@param nRecSda, numeric, Recno da SDA (0 = posicionada)
@param lSoVazio, logical, .T. grava so se DA_XHAWB estiver vazio
@param cHawb, character, Processo; se vazio busca na SD1
@return logical, .T. se gravou
/*/
User Function GrvXHAWB(nRecSda, lSoVazio, cHawb)

	Local aArea   := GetArea()
	Local lOk     := .F.
	Local nTam    := 0
	Local cAlias  := ""
	Local cQuery  := ""
	Local cProd   := ""
	Local cDoc    := ""
	Local cSerie  := ""
	Local cFornec := ""
	Local cLoja   := ""
	Local cNumSeq := ""

	Default nRecSda := 0
	Default lSoVazio := .T.
	Default cHawb := ""

	If !U_SDAReab()
		RestArea(aArea)
		Return lOk
	EndIf

	If nRecSda > 0
		SDA->(DbGoTo(nRecSda))
	EndIf
	If SDA->(Eof()) .Or. SDA->(Recno()) == 0
		RestArea(aArea)
		Return lOk
	EndIf

	If lSoVazio .And. !Empty(AllTrim(SDA->DA_XHAWB))
		RestArea(aArea)
		Return lOk
	EndIf

	If Empty(AllTrim(cHawb))
		cProd   := StrTran(AllTrim(SDA->DA_PRODUTO), "'", "")
		cDoc    := StrTran(AllTrim(SDA->DA_DOC), "'", "")
		cSerie  := StrTran(AllTrim(SDA->DA_SERIE), "'", "")
		cFornec := StrTran(AllTrim(SDA->DA_CLIFOR), "'", "")
		cLoja   := StrTran(AllTrim(SDA->DA_LOJA), "'", "")
		cNumSeq := StrTran(AllTrim(SDA->DA_NUMSEQ), "'", "")

		cAlias := GetNextAlias()
		cQuery := "SELECT MIN(D1.D1_CONHEC) AS CONHEC FROM " + RetSqlName("SD1") + " D1 "
		cQuery += " WHERE D1.D_E_L_E_T_ = ' ' "
		cQuery += " AND D1.D1_FILIAL = '" + xFilial("SD1") + "' "
		cQuery += " AND RTRIM(D1.D1_COD) = '" + cProd + "' "
		cQuery += " AND RTRIM(D1.D1_DOC) = '" + cDoc + "' "
		cQuery += " AND RTRIM(D1.D1_SERIE) = '" + cSerie + "' "
		If !Empty(cFornec)
			cQuery += " AND RTRIM(D1.D1_FORNECE) = '" + cFornec + "' "
		EndIf
		If !Empty(cLoja)
			cQuery += " AND RTRIM(D1.D1_LOJA) = '" + cLoja + "' "
		EndIf
		If !Empty(cNumSeq)
			cQuery += " AND RTRIM(D1.D1_NUMSEQ) = '" + cNumSeq + "' "
		EndIf

		cQuery := ChangeQuery(cQuery)
		If Select(cAlias) > 0
			(cAlias)->(DbCloseArea())
		EndIf
		DbUseArea(.T., "TOPCONN", TcGenQry(,, cQuery), cAlias, .F., .T.)
		If !(cAlias)->(Eof())
			cHawb := AllTrim(cValToChar((cAlias)->CONHEC))
		EndIf
		(cAlias)->(DbCloseArea())
	EndIf

	If Empty(AllTrim(cHawb))
		RestArea(aArea)
		Return lOk
	EndIf

	nTam := Len(SDA->DA_XHAWB)
	If nTam <= 0
		nTam := TamSX3("DA_XHAWB")[1]
	EndIf
	If nTam <= 0
		nTam := 20
	EndIf

	SDA->(RecLock("SDA", .F.))
	SDA->DA_XHAWB := PadR(AllTrim(cHawb), nTam)
	SDA->(MsUnlock())
	lOk := .T.

	RestArea(aArea)

Return lOk

/*/{Protheus.doc} SDAHAWB
Carga historica: preenche DA_XHAWB vazio com D1_CONHEC (DA_NUMSEQ = D1_NUMSEQ).
Pede o ano (DA_DATA) antes de processar. Ex.: 2026.
@type function
@author Fernando Pessoa - TecSistem
@since 29/10/2026
@return numeric, quantidade de SDA gravadas
/*/
User Function SDAHAWB()

	Local aArea  := GetArea()
	Local cAlias := GetNextAlias()
	Local cQuery := ""
	Local nCnt   := 0
	Local nRec   := 0
	Local nAno   := Year(dDataBase)
	Local dIni   := CtoD("")
	Local dFim   := CtoD("")
	Local oDlg
	Local oGet
	Local oBtnOk
	Local oBtnCan
	Local lOk    := .F.

	If !U_SDAReab()
		MsgAlert("Campo DA_XHAWB nao existe na tabela fisica SDA." + CRLF + ;
			"O APSDU altera o SX3, mas a estrutura da tabela precisa ser atualizada (dicionario/UPDDISTR)." + CRLF + ;
			"Confira no SQL: SELECT TOP 1 DA_XHAWB FROM " + RetSqlName("SDA"), "Atencao")
		RestArea(aArea)
		Return nCnt
	EndIf

	// Fernando Pessoa - TecSistem - 30/10/2026
	DEFINE MSDIALOG oDlg TITLE "Carga DA_XHAWB" FROM 000, 000 TO 140, 340 PIXEL
	@ 012, 010 SAY "Informe o ano (campo DA_DATA da SDA):" SIZE 180, 010 OF oDlg PIXEL
	@ 030, 010 GET oGet VAR nAno PICTURE "9999" SIZE 040, 010 OF oDlg PIXEL
	@ 055, 085 BUTTON oBtnOk  PROMPT "Confirmar" SIZE 050, 014 OF oDlg PIXEL ACTION (lOk := .T., oDlg:End())
	@ 055, 140 BUTTON oBtnCan PROMPT "Cancelar"  SIZE 050, 014 OF oDlg PIXEL ACTION (lOk := .F., oDlg:End())
	ACTIVATE MSDIALOG oDlg CENTERED

	If !lOk
		RestArea(aArea)
		Return nCnt
	EndIf
	If nAno < 1990 .Or. nAno > 2100
		MsgAlert("Ano invalido.", "Atencao")
		RestArea(aArea)
		Return nCnt
	EndIf

	dIni := StoD(StrZero(nAno, 4) + "0101")
	dFim := StoD(StrZero(nAno, 4) + "1231")

	cQuery := "SELECT SDA.R_E_C_N_O_ AS MYRECNO FROM " + RetSqlName("SDA") + " SDA "
	cQuery += " WHERE SDA.D_E_L_E_T_ = ' ' "
	cQuery += " AND SDA.DA_FILIAL = '" + xFilial("SDA") + "' "
	cQuery += " AND RTRIM(SDA.DA_XHAWB) = '' "
	cQuery += " AND SDA.DA_DATA >= '" + DtoS(dIni) + "' "
	cQuery += " AND SDA.DA_DATA <= '" + DtoS(dFim) + "' "

	cQuery := ChangeQuery(cQuery)
	If Select(cAlias) > 0
		(cAlias)->(DbCloseArea())
	EndIf
	DbUseArea(.T., "TOPCONN", TcGenQry(,, cQuery), cAlias, .F., .T.)

	While !(cAlias)->(Eof())
		nRec := (cAlias)->MYRECNO
		If U_GrvXHAWB(nRec, .T.)
			nCnt += 1
		EndIf
		(cAlias)->(DbSkip())
	EndDo
	(cAlias)->(DbCloseArea())

	MsgInfo("SDA atualizadas com DA_XHAWB (ano " + cValToChar(nAno) + "): " + cValToChar(nCnt), "Carga DA_XHAWB")
	RestArea(aArea)

Return nCnt

/*/{Protheus.doc} SDAReab
Fecha e reabre a SDA (ChkFile) para o FieldPos enxergar DA_XHAWB apos o campo virar real no APSDU.
@type function
@author Fernando Pessoa - TecSistem
@since 29/10/2026
@return logical, .T. se DA_XHAWB existe na area
/*/
User Function SDAReab()

	Local nRec := 0
	Local nOrd := 1
	Local lOk  := .F.

	If Select("SDA") > 0 .And. SDA->(FieldPos("DA_XHAWB")) > 0
		DbSelectArea("SDA")
		Return .T.
	EndIf

	If Select("SDA") > 0
		nRec := SDA->(Recno())
		nOrd := SDA->(IndexOrd())
		If nOrd <= 0
			nOrd := 1
		EndIf
		SDA->(DbCloseArea())
	EndIf

	ChkFile("SDA")
	DbSelectArea("SDA")
	SDA->(DbSetOrder(nOrd))
	If nRec > 0
		SDA->(DbGoTo(nRec))
	EndIf

	lOk := SDA->(FieldPos("DA_XHAWB")) > 0

Return lOk
